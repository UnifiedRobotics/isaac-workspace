#!/bin/bash
# Installs every Isaac Lab project found in $ISAAC_PROJECTS_PATH into the Isaac Lab venv
# (editable, no deps re-resolution on later runs), then runs the given command.
#
# A project is any directory matching <projects>/<name>/source/<pkg>/setup.py
# (the Isaac Lab extension template layout).
set -e

PROJECTS="${ISAAC_PROJECTS_PATH:-/workspace/isaac_projects}"
STAMP_DIR="${HOME}/.cache/isaac_projects_installed"
mkdir -p "${STAMP_DIR}"

shopt -s nullglob
for setup in "${PROJECTS}"/*/source/*/setup.py; do
    pkg_dir="$(dirname "${setup}")"
    name="$(basename "$(dirname "$(dirname "${pkg_dir}")")")/$(basename "${pkg_dir}")"
    stamp="${STAMP_DIR}/${name//\//__}"
    # Full install (with deps) the first time or when setup.py changes; otherwise skip.
    if [ ! -f "${stamp}" ] || [ "${setup}" -nt "${stamp}" ]; then
        echo "[isaac-workspace] installing ${name}"
        # `uv pip` targets the Isaac Lab venv via UV_PYTHON, set by the isaac-lab-base image.
        uv pip install --quiet -e "${pkg_dir}"
        touch "${stamp}"
    fi
done

if [ "${ISAAC_INSTALL_ONLY:-0}" = "1" ]; then
    exit 0
fi

exec "$@"
