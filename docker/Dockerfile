# Isaac workspace image: Isaac Sim + Isaac Lab + all projects in /workspace/isaac_projects.
#
# Pinned versions (see README.md, "Versions"):
#   Isaac Lab  v3.0.0   built into `isaac-lab-base` by docker/build-base.sh
#   Isaac Sim  6.2.0    the base image Isaac Lab v3.0.0 builds on
#
# Layout inside the container:
#   /isaac-sim                       Isaac Sim (from nvcr.io/nvidia/isaac-sim)
#   /workspace/isaaclab              Isaac Lab sources (from the isaac-lab-base image)
#   /opt/isaaclab-venv               Python venv holding Isaac Lab and its dependencies (uv-managed)
#   /workspace/isaac_projects/<name> your projects (bind-mounted in dev, copied in release)
#
# The container runs as the non-root user `isaaclab` (uid 1000), as set by the Isaac Lab base image.
#
# Build the base first:  ./docker/build-base.sh

ARG BASE_IMAGE=isaac-lab-base

###
# dev: projects are bind-mounted from the host and installed by the entrypoint at startup.
###
FROM ${BASE_IMAGE} AS dev

# Must match the Isaac Sim version of the Isaac Lab release pinned in docker/build-base.sh.
ARG ISAACSIM_VERSION_EXPECTED=6.2.0

LABEL org.opencontainers.image.title="isaac-workspace" \
      isaac-workspace.isaaclab-version="v3.0.0" \
      isaac-workspace.isaacsim-version="${ISAACSIM_VERSION_EXPECTED}"

# Fail fast if `isaac-lab-base` was built from a different Isaac Lab release
# (e.g. the old 3.0.0-beta2 base on Isaac Sim 6.0.1). Rebuild it with docker/build-base.sh.
RUN if [ "${ISAACSIM_VERSION:-unset}" != "${ISAACSIM_VERSION_EXPECTED}" ]; then \
        echo "ERROR: isaac-lab-base is on Isaac Sim ${ISAACSIM_VERSION:-unknown}, expected ${ISAACSIM_VERSION_EXPECTED}." >&2; \
        echo "       Rebuild it with ./docker/build-base.sh" >&2; \
        exit 1; \
    fi \
 && test -x "${VIRTUAL_ENV}/bin/python" \
 || { echo "ERROR: isaac-lab-base has no Isaac Lab venv; rebuild it with ./docker/build-base.sh" >&2; exit 1; }

ENV ISAAC_PROJECTS_PATH=/workspace/isaac_projects
# The uv cache lives on a named volume, not the venv's filesystem, so hardlinking can't work.
ENV UV_LINK_MODE=copy

# The base image ends as `isaaclab`; system-level setup needs root.
USER root

# Real `python` / `pip` commands (Isaac Lab only defines interactive bash aliases),
# so `docker compose run isaac python ...` works without `bash -i`.
#   python -> isaaclab.sh -p  (venv Python with Isaac Sim's environment set up)
#   pip    -> uv pip          (installs into the Isaac Lab venv)
RUN printf '#!/bin/bash\nexec %s/isaaclab.sh -p "$@"\n' "${ISAACLAB_PATH}" > /usr/local/bin/python \
    && printf '#!/bin/bash\nexec uv pip "$@"\n' > /usr/local/bin/pip \
    && chmod 755 /usr/local/bin/python /usr/local/bin/pip \
    && mkdir -p ${ISAAC_PROJECTS_PATH} ${DOCKER_USER_HOME}/.cache/uv \
    && chown isaaclab:isaaclab ${ISAAC_PROJECTS_PATH} ${DOCKER_USER_HOME}/.cache/uv

COPY docker/entrypoint.sh /usr/local/bin/isaac-entrypoint.sh
RUN chmod 755 /usr/local/bin/isaac-entrypoint.sh

USER isaaclab
WORKDIR ${ISAAC_PROJECTS_PATH}
ENTRYPOINT ["/usr/local/bin/isaac-entrypoint.sh"]
CMD ["bash"]

###
# release: projects baked into the image (for remote / cluster training, no mounts needed).
###
FROM dev AS release

COPY --chown=isaaclab:isaaclab isaac_projects ${ISAAC_PROJECTS_PATH}
RUN ISAAC_INSTALL_ONLY=1 /usr/local/bin/isaac-entrypoint.sh
