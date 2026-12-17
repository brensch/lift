#!/usr/bin/env bash
# The signature without which production takes no build (deploy/README.md,
# "Who can deploy"). A commit is signed with a tag, signed/<commit>, made
# with a key that is only on the owner's computer: GitHub never has it, so
# the GitHub account alone can't put anything on the server.
#
#   scripts/release_signing.sh land <pr>       merge a green pull request whose
#                                              branch is checked out here, and sign
#   scripts/release_signing.sh sign <commit>   sign one already there, after
#                                              looking at what is new in it
#   scripts/release_signing.sh again <commit>  sign one again, now: the server
#                                              takes nothing signed before what it
#                                              runs, so this is how to go back
#   scripts/release_signing.sh check <commit>  is it signed?
set -euo pipefail

KEY=${SCHLIFT_RELEASE_KEY:-$HOME/.ssh/schlift_release}
signers=$(mktemp)
trap 'rm -f "$signers"' EXIT
# This computer's own key, not the repo's copy, which a merge can change.
printf 'owner %s\n' "$(cat "$KEY.pub")" >"$signers"

die() {
	echo "$*" >&2
	exit 1
}

is_signed() { # commit
	[ "$(git rev-parse -q --verify "refs/tags/signed/$1^{commit}")" = "$1" ] &&
		git -c gpg.format=ssh -c gpg.ssh.allowedSignersFile="$signers" \
			verify-tag "signed/$1" >/dev/null 2>&1
}

# The commits up to $1 that came after the last signed one.
unsigned_up_to() { # commit
	local commit
	while read -r commit; do
		is_signed "$commit" && return
		echo "$commit"
	done < <(git rev-list --first-parent "$1")
}

sign() { # commit
	git -c gpg.format=ssh -c user.signingkey="$KEY" tag -f -s "signed/$1" -m "Deploy this commit" "$1" >/dev/null
	git push -q --force origin "refs/tags/signed/$1"
	echo "signed $1"
}

git fetch -q origin main 'refs/tags/signed/*:refs/tags/signed/*'
case "${1:-}" in
check)
	commit=$(git rev-parse --verify "${2:?which commit?}^{commit}")
	is_signed "$commit" || die "$commit is not signed: make sign-deploy"
	echo "signed: $commit"
	;;
sign)
	commit=$(git rev-parse --verify "${2:?which commit?}^{commit}")
	mapfile -t new < <(unsigned_up_to "$commit")
	[ ${#new[@]} -gt 0 ] || {
		echo "already signed: $commit"
		exit
	}
	echo "Not signed yet:"
	git log --no-walk --format='  %h %an, %ar: %s' "${new[@]}"
	git diff --stat "${new[-1]}^" "$commit" | tail -20
	if [ "${YES:-}" != 1 ]; then
		read -rp "Sign these, so that they can be deployed? [y/N] " answer
		[ "$answer" = y ] || die "not signed"
	fi
	sign "$commit"
	;;
again)
	commit=$(git rev-parse --verify "${2:?which commit?}^{commit}")
	is_signed "$commit" || die "$commit was never signed: 'sign' shows what is in it"
	sign "$commit"
	;;
land)
	pr=${2:?which pull request?}
	head=$(git rev-parse HEAD)
	[ -z "$(git status --porcelain)" ] || die "there are changes here that aren't committed"
	[ "$(gh pr view "$pr" --json headRefOid -q .headRefOid)" = "$head" ] ||
		die "what is checked out here isn't what pull request $pr would merge"
	gh pr checks "$pr" >/dev/null || die "pull request $pr isn't green"
	before=$(git rev-parse origin/main)
	mapfile -t new < <(unsigned_up_to "$before")
	[ ${#new[@]} -eq 0 ] ||
		die "main has ${#new[@]} commits nobody signed: look at them with 'make sign-deploy' first"
	tree=$(git merge-tree --write-tree "$before" "$head") || die "it conflicts with main: rebase it"
	gh pr merge "$pr" --squash --match-head-commit "$head"
	git fetch -q origin main
	commit=$(gh pr view "$pr" --json mergeCommit -q .mergeCommit.oid)
	# What GitHub made is what was here, on top of what was signed.
	[ "$(git rev-parse "$commit^")" = "$before" ] || die "main moved meanwhile: look, then 'make sign-deploy'"
	[ "$(git rev-parse "$commit^{tree}")" = "$tree" ] || die "$commit is not what was merged here: NOT signed. Find out why."
	sign "$commit"
	;;
*)
	sed -n '2,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
	exit 2
	;;
esac
