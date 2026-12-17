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

# The server runs migrations before it listens, so poll rather than probe once.
healthcheck_ok=0
for _ in $(seq 1 60); do
	if curl -fsS "${HEALTHCHECK_URL}" >/dev/null 2>&1; then
		healthcheck_ok=1
		break
	fi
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
