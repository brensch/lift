#!/usr/bin/env bash
# Swap one backend to a new build, for schlift-puller.sh: put it in place,
# restart, check that it answers, and put the last one back if it doesn't.
# The same for production and dev; their units and settings are Ansible's
# (deploy/servers).
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
	echo "run as root" >&2
	exit 1
fi

ARTIFACT_DIR="${ARTIFACT_DIR:-}"
RELEASE_ID="${RELEASE_ID:-}"
INSTALL_ROOT="${INSTALL_ROOT:-/opt/schlift}"
LIFT_USER="${LIFT_USER:-opc}"
LIFT_GROUP="${LIFT_GROUP:-${LIFT_USER}}"
SERVICE_NAME="${SERVICE_NAME:-schlift.service}"
HEALTHCHECK_URL="${HEALTHCHECK_URL:-http://127.0.0.1:50051/api/health}"

if [[ -z "${ARTIFACT_DIR}" || -z "${RELEASE_ID}" ]]; then
	echo "ARTIFACT_DIR and RELEASE_ID are required" >&2
	exit 1
fi

BINARY_SRC="${ARTIFACT_DIR}/schlift"
WEB_SRC="${WEB_DIR:-}"

if [[ ! -f "${BINARY_SRC}" ]]; then
	echo "binary not found at ${BINARY_SRC}" >&2
	exit 1
fi

RELEASE_DIR="${INSTALL_ROOT}/releases/${RELEASE_ID}"
PREVIOUS_TARGET=""
if [[ -L "${INSTALL_ROOT}/current" ]]; then
	PREVIOUS_TARGET="$(readlink -f "${INSTALL_ROOT}/current")"
fi

mkdir -p "${RELEASE_DIR}" "${INSTALL_ROOT}/shared/data" "${INSTALL_ROOT}/web"
install -m 0755 "${BINARY_SRC}" "${RELEASE_DIR}/schlift"

# Which moves of stored events (`ledger_rewrites`) each release knows, kept
# beside it: a release never goes back to one that can't read what a move
# since has written. Asked only of a build that has the command (one before
# it would start a server instead); a release without the file knows the
# moves made before this check was.
BEFORE_THE_CHECK="2.0 muscle-names lift-answers"
# Asked for long ago, of every database from before it; its code is gone, and
# every build since reads what it wrote.
EVERY_BUILD_READS="1.0"
ledger_cli() { # ledger_cli BINARY: whether it answers `schlift ledger`
	grep -qaF 'schlift ledger rewrites-known' "$1"
}
# A build runs as the service's user, never as root: dev's could be anything.
as_service() { runuser -u "${LIFT_USER}" -- "$@"; }
if ledger_cli "${RELEASE_DIR}/schlift"; then
	as_service "${RELEASE_DIR}/schlift" ledger rewrites-known >"${RELEASE_DIR}/rewrites-known"
fi

# Whether RELEASE can read the data as it is now: it knows every move asked
# for, done or still waiting (it would mark one it doesn't know done, having
# moved nothing). Asked of ASKED, a build with the command, without opening the
# database to write; one it can't answer for is no.
reads_the_data() { # reads_the_data RELEASE ASKED
	local moves_asked known move
	moves_asked="$(cd "${INSTALL_ROOT}/shared" && DATA_DIR="${INSTALL_ROOT}/shared/data" as_service "$2/schlift" ledger rewrites-asked)" || return 1
	if [[ -f "$1/rewrites-known" ]]; then
		known="$(cat "$1/rewrites-known")"
	else
		known="$(tr ' ' '\n' <<<"${BEFORE_THE_CHECK}")"
	fi
	for move in ${moves_asked}; do
		if [[ " ${EVERY_BUILD_READS} " != *" ${move} "* ]] && ! grep -qxF "${move}" <<<"${known}"; then
			echo "$(basename "$1") doesn't know the move '${move}' asked for since: it can't read the data" >&2
			return 1
		fi
	done
}

# Nor is one put in by hand: an old build passes its try on a copy, and then
# fails every account it has to read. Asked of the build going in, or, for one
# from before the command, of the one in place.
ASKED=""
if ledger_cli "${RELEASE_DIR}/schlift"; then
	ASKED="${RELEASE_DIR}"
elif [[ -n "${PREVIOUS_TARGET}" ]] && ledger_cli "${PREVIOUS_TARGET}/schlift"; then
	ASKED="${PREVIOUS_TARGET}"
fi
if [[ -n "${ASKED}" ]] && ! reads_the_data "${RELEASE_DIR}" "${ASKED}"; then
	echo "not deploying ${RELEASE_ID}; the service was not touched" >&2
	exit 1
fi

# Deploy web frontend if provided
if [[ -n "${WEB_SRC}" && -d "${WEB_SRC}" ]]; then
	# The dev APK lives in the web root too (installed by
	# .github/workflows/android-dev-release.yml); --delete must not remove it.
	# The page goes last, once the files it names are there, and the old
	# build's files after it. By content: two builds' pages can be the same
	# size, and of the same second.
	rsync -a --checksum --exclude '/index.html*' "${WEB_SRC}/" "${INSTALL_ROOT}/web/"
	rsync -a --checksum --delete-after --exclude /schlift-dev.apk "${WEB_SRC}/" "${INSTALL_ROOT}/web/"
	echo "deployed web frontend to ${INSTALL_ROOT}/web"
fi

chown -R "${LIFT_USER}:${LIFT_GROUP}" "${RELEASE_DIR}" "${INSTALL_ROOT}/shared" "${INSTALL_ROOT}/web"

ln -sfn "${RELEASE_DIR}" "${INSTALL_ROOT}/current"

rollback() {
	if [[ -n "${PREVIOUS_TARGET}" && -d "${PREVIOUS_TARGET}" ]]; then
		if ledger_cli "${RELEASE_DIR}/schlift" && ! reads_the_data "${PREVIOUS_TARGET}" "${RELEASE_DIR}"; then
			# Stopped, or systemd would start it again for ever.
			systemctl stop "${SERVICE_NAME}" || true
			echo "left on ${RELEASE_ID}, stopped: fix it forward" >&2
			return
		fi
		ln -sfn "${PREVIOUS_TARGET}" "${INSTALL_ROOT}/current"
		systemctl restart "${SERVICE_NAME}" || true
	fi
}

if ! systemctl restart "${SERVICE_NAME}"; then
	echo "restart failed; rolling back" >&2
	rollback
	exit 1
fi

sleep 2
if ! systemctl is-active --quiet "${SERVICE_NAME}"; then
	echo "service failed to become active; rolling back" >&2
	rollback
	exit 1
fi

# The server runs migrations and moves stored events before it listens, so
# poll rather than probe once: well past the minute the puller's try on a
# copy is given, as the disk is busier now.
healthcheck_ok=0
for _ in $(seq 1 300); do
	if curl -fsS "${HEALTHCHECK_URL}" >/dev/null 2>&1; then
		healthcheck_ok=1
		break
	fi
	systemctl is-failed --quiet "${SERVICE_NAME}" && break
	sleep 1
done

if [[ "${healthcheck_ok}" -ne 1 ]]; then
	echo "health check failed; rolling back" >&2
	rollback
	exit 1
fi

# The last few are kept to go back to by hand.
find "${INSTALL_ROOT}/releases" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' | sort -rn | cut -d' ' -f2- |
	tail -n +6 | while IFS= read -r old; do
	[[ "${old}" == "${RELEASE_DIR}" || "${old}" == "${PREVIOUS_TARGET}" ]] || rm -rf "${old}"
done

echo "deployed ${RELEASE_ID}"
