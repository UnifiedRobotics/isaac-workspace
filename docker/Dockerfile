# Isaac workspace image: Isaac Sim + Isaac Lab + all projects in /workspace/isaac_projects.
#
# Layout inside the container:
#   /isaac-sim                       Isaac Sim (from nvcr.io/nvidia/isaac-sim)
#   /workspace/isaaclab              Isaac Lab (from the isaac-lab-base image)
#   /workspace/isaac_projects/<name> your projects (bind-mounted in dev, copied in release)
#
# Build the base first:  cd ~/IsaacLab && ./docker/container.py build base

ARG BASE_IMAGE=isaac-lab-base

###
# dev: projects are bind-mounted from the host and installed by the entrypoint at startup.
###
FROM ${BASE_IMAGE} AS dev

ENV ISAAC_PROJECTS_PATH=/workspace/isaac_projects

# Real `python` / `pip` commands (Isaac Lab only defines interactive bash aliases),
# so `docker compose run isaac python ...` works without `bash -i`.
RUN printf '#!/bin/bash\nexec %s/_isaac_sim/python.sh "$@"\n' "${ISAACLAB_PATH}" > /usr/local/bin/python \
    && printf '#!/bin/bash\nexec %s/_isaac_sim/python.sh -m pip "$@"\n' "${ISAACLAB_PATH}" > /usr/local/bin/pip \
    && chmod +x /usr/local/bin/python /usr/local/bin/pip \
    && mkdir -p ${ISAAC_PROJECTS_PATH}

COPY docker/entrypoint.sh /usr/local/bin/isaac-entrypoint.sh
RUN chmod +x /usr/local/bin/isaac-entrypoint.sh

WORKDIR ${ISAAC_PROJECTS_PATH}
ENTRYPOINT ["/usr/local/bin/isaac-entrypoint.sh"]
CMD ["bash"]

###
# release: projects baked into the image (for remote / cluster training, no mounts needed).
###
FROM dev AS release

COPY isaac_projects ${ISAAC_PROJECTS_PATH}
RUN ISAAC_INSTALL_ONLY=1 /usr/local/bin/isaac-entrypoint.sh
