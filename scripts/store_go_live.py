#!/usr/bin/env python3
"""Make a held release live on both stores at once.

`store-promote.yml` with `hold` stages a version on both stores without
releasing it: the App Store version is submitted with a manual release (once
Apple approves it, it waits in PENDING_DEVELOPER_RELEASE) and Google Play's
production release is written as a draft (served to nobody). This script is
the cutover: once Apple has approved, it sends Play's draft live and releases
the App Store version, in that order, so both go out together.

    scripts/store_go_live.py \
        --bundle-id com.brensch.schlift \
        --package-name com.brensch.schlift \
        --play-track production --play-track "wear:production"

Without `--version` it releases whichever version the App Store holds
approved, if any. Until Apple approves, it says so and changes nothing (exit
0), so it can run on a schedule. `--dry-run` looks everything up and writes
nothing.

Google reviews a production release once it is no longer a draft; that is
usually hours, against Apple's days. The backend serves apps on either
version meanwhile (`src/server/sync.rs`: an app folding by other rules gets
events), so the gap only decides who sees the new features first.
"""

from __future__ import annotations

import argparse
import sys

import httplib2
from google.oauth2 import service_account
from googleapiclient.discovery import build

# Sibling scripts: their API clients and helpers.
from promote_app_store import AppStoreConnect, find_app, load_credentials, version_state
from upload_google_play import (
    ANDROID_PUBLISHER_SCOPE,
    commit_edit,
    google_auth_httplib2_request,
    load_service_account_info,
)

APPROVED = "PENDING_DEVELOPER_RELEASE"
LIVE = {"READY_FOR_SALE", "READY_FOR_DISTRIBUTION", "PROCESSING_FOR_DISTRIBUTION"}
WAITING = {"WAITING_FOR_REVIEW", "IN_REVIEW", "PREPARE_FOR_SUBMISSION"}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--package-name", required=True)
    parser.add_argument(
        "--version", default="", help="The version to release; default: the one Apple approved"
    )
    parser.add_argument(
        "--play-track",
        action="append",
        required=True,
        help="A Play track whose draft for the version goes live. Repeatable.",
    )
    parser.add_argument(
        "--user-fraction",
        type=float,
        default=1.0,
        help="Play's staged rollout fraction in (0, 1]; 1 = everyone",
    )
    parser.add_argument(
        "--android-only",
        action="store_true",
        help="Send Play's draft live without the App Store (iOS not part of this release)",
    )
    parser.add_argument("--service-account-json", default=None)
    parser.add_argument("--service-account-json-file", default=None)
    parser.add_argument("--dry-run", action="store_true")
    return parser.parse_args()


def held_versions(asc: AppStoreConnect, app_id: str) -> list[dict]:
    return asc.get(
        f"/apps/{app_id}/appStoreVersions", {"filter[platform]": "IOS", "limit": 20}
    ).get("data", [])


def pick_version(records: list[dict], version: str) -> dict | None:
    """The App Store version record to release: the one named, or the
    approved one waiting for release."""
    if version:
        named = [r for r in records if r["attributes"].get("versionString") == version]
        return named[0] if named else None
    approved = [r for r in records if version_state(r) == APPROVED]
    return approved[0] if approved else None


def play_status(user_fraction: float) -> dict:
    if not 0 < user_fraction <= 1:
        raise SystemExit(f"--user-fraction must be in (0, 1], got {user_fraction}")
    if user_fraction == 1:
        return {"status": "completed"}
    return {"status": "inProgress", "userFraction": user_fraction}


def play_publisher(args: argparse.Namespace):
    credentials = service_account.Credentials.from_service_account_info(
        load_service_account_info(args), scopes=[ANDROID_PUBLISHER_SCOPE]
    )
    http = google_auth_httplib2_request(credentials, httplib2.Http(timeout=120))
    return build("androidpublisher", "v3", http=http, cache_discovery=False)


def print_play_state(args: argparse.Namespace) -> None:
    """Where Google has each named track's releases: in review, approved and
    waiting for Publish in the console (managed publishing), or out."""
    releases = play_publisher(args).applications().tracks().releases()
    for track in args.play_track:
        parent = f"applications/{args.package_name}/tracks/{track}"
        for release in releases.list(parent=parent).execute().get("releases", []):
            state = release.get("releaseLifecycleState", "")
            print(
                f"Play {track!r}: {release.get('releaseName')} is "
                f"{state.removeprefix('RELEASE_LIFECYCLE_STATE_')}"
            )


def send_play_live(args: argparse.Namespace, version: str) -> None:
    """Every named track's draft `v<version>` release, live. A track whose
    release is live already is left as it is."""
    publisher = play_publisher(args)
    edits = publisher.edits()
    edit_id = edits.insert(packageName=args.package_name, body={}).execute()["id"]
    status = play_status(args.user_fraction)
    changed = False
    try:
        for track in args.play_track:
            current = (
                edits.tracks()
                .get(packageName=args.package_name, editId=edit_id, track=track)
                .execute()
            )
            releases = current.get("releases", [])
            ours = [r for r in releases if r.get("name") == f"v{version}"]
            if not ours:
                raise SystemExit(
                    f"No release v{version} on Play track {track!r}; was it promoted with hold?"
                )
            release = ours[0]
            if release.get("status") != "draft":
                print(f"Play {track!r}: v{version} is {release.get('status')} already")
                continue
            print(f"Play {track!r}: v{version} draft -> {status['status']}")
            release.pop("userFraction", None)
            release.update(status)
            # The draft goes live and replaces what was out: a track holds
            # one completed release, so a full rollout is the track's only
            # live one; a staged rollout keeps the last completed release
            # serving everyone it hasn't reached. Other drafts stay.
            keep_completed = status["status"] == "inProgress"
            others = [
                r
                for r in releases
                if r is not release
                and (
                    r.get("status") == "draft"
                    or (keep_completed and r.get("status") == "completed")
                )
            ]
            edits.tracks().update(
                packageName=args.package_name,
                editId=edit_id,
                track=track,
                body={"track": track, "releases": [release, *others]},
            ).execute()
            changed = True
        if args.dry_run or not changed:
            print("Play: nothing committed" + (" (dry run)" if args.dry_run else ""))
            edits.delete(packageName=args.package_name, editId=edit_id).execute()
            return
        commit_edit(publisher, args.package_name, edit_id)
        print(f"Play: v{version} committed; it goes out once Google has reviewed it")
    except BaseException:
        try:
            edits.delete(packageName=args.package_name, editId=edit_id).execute()
        except Exception as delete_error:
            print(f"Failed to delete Play edit {edit_id}: {delete_error}", file=sys.stderr)
        raise


def release_app_store(asc: AppStoreConnect, record: dict) -> None:
    print(f"App Store: releasing {record['attributes'].get('versionString')} ({record['id']})")
    asc.post(
        "/appStoreVersionReleaseRequests",
        {
            "data": {
                "type": "appStoreVersionReleaseRequests",
                "relationships": {
                    "appStoreVersion": {"data": {"type": "appStoreVersions", "id": record["id"]}}
                },
            }
        },
    )


def main() -> int:
    args = parse_args()
    if args.dry_run:
        print_play_state(args)
    if args.android_only:
        if not args.version:
            raise SystemExit("--android-only needs --version")
        send_play_live(args, args.version)
        return 0

    asc = AppStoreConnect(load_credentials(), dry_run=args.dry_run)
    app_id = find_app(asc, args.bundle_id)
    record = pick_version(held_versions(asc, app_id), args.version)
    if record is None:
        print(
            f"App Store: no version {args.version} found"
            if args.version
            else "App Store: no approved version waiting for release; nothing to do"
        )
        return 0 if not args.version else 1
    version = record["attributes"]["versionString"]
    state = version_state(record)
    if state in WAITING:
        print(f"App Store: {version} is {state}; waiting for Apple. Nothing changed.")
        return 0
    if state not in LIVE and state != APPROVED:
        raise SystemExit(f"App Store: {version} is {state}; it can't be released from here")

    # Play first: its review follows the commit, and the App Store release
    # is the moment both are out.
    send_play_live(args, version)
    if state == APPROVED:
        release_app_store(asc, record)
    else:
        print(f"App Store: {version} is {state} already")
    print("Dry run: nothing was written" if args.dry_run else f"{version} is going live")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        sys.exit(130)
