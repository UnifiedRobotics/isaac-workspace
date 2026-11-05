#!/usr/bin/env bash
# Builds the `isaac-lab-base` image (Isaac Sim + Isaac Lab) from Isaac Lab at the pinned release.
#
# Isaac Lab's tag decides the Isaac Sim version: v3.0.0 builds on nvcr.io/nvidia/isaac-sim:6.2.0.
# To move to another release, change ISAACLAB_TAG below *and* ISAACSIM_VERSION in docker/Dockerfile,
# then update the version table in README.md.
#
# Usage:  ./docker/build-base.sh
# Env:    ISAACLAB_DIR  Isaac Lab checkout to use (default: ~/IsaacLab, cloned if missing)
set -euo pipefail

ISAACLAB_TAG="v3.0.0"
ISAACLAB_REPO="https://github.com/isaac-sim/IsaacLab.git"
ISAACLAB_DIR="${ISAACLAB_DIR:-${HOME}/IsaacLab}"

if [ ! -d "${ISAACLAB_DIR}/.git" ]; then
    echo "[build-base] cloning Isaac Lab into ${ISAACLAB_DIR}"
    git clone "${ISAACLAB_REPO}" "${ISAACLAB_DIR}"
fi

cd "${ISAACLAB_DIR}"

# Refuse to switch versions over uncommitted edits to Isaac Lab itself.
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    echo "[build-base] ERROR: ${ISAACLAB_DIR} has uncommitted changes; commit or stash them first." >&2
    exit 1
fi

echo "[build-base] checking out Isaac Lab ${ISAACLAB_TAG}"
git fetch --tags --quiet origin
git -c advice.detachedHead=false checkout --quiet "${ISAACLAB_TAG}"

actual="$(git describe --tags --exact-match 2>/dev/null || true)"
if [ "${actual}" != "${ISAACLAB_TAG}" ]; then
    echo "[build-base] ERROR: expected ${ISAACLAB_TAG}, but HEAD is $(git describe --tags --always)." >&2
    exit 1
fi

echo "[build-base] building isaac-lab-base from Isaac Lab ${actual} ($(git rev-parse --short HEAD))"
./docker/container.py build base

echo "[build-base] done. Next: docker compose -f docker/docker-compose.yaml build"
