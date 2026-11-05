# isaac-workspace

One Docker image for all Isaac Lab projects. Each project is its own git repo, included here as a submodule.

```
/isaac-sim                        Isaac Sim 6.2.0      (nvcr.io/nvidia/isaac-sim:6.2.0)
/workspace/isaaclab               Isaac Lab v3.0.0     (isaac-lab-base image)
/opt/isaaclab-venv                Python venv with Isaac Lab + deps (managed by uv)
/workspace/isaac_projects/
    URDE_biped/                   github.com/UnifiedRobotics/URDE-biped
    Twip/                         github.com/UnifiedRobotics/twip_rl
```

## Versions

| Component | Version | Pinned in |
|---|---|---|
| Isaac Lab | **v3.0.0** (stable release, 2026-10-19) | `ISAACLAB_TAG` in [docker/build-base.sh](docker/build-base.sh) |
| Isaac Sim | **6.2.0** (Kit 110.4.0) | Decided by the Isaac Lab tag; checked by `ISAACSIM_VERSION_EXPECTED` in [docker/Dockerfile](docker/Dockerfile) |
| Python env | uv venv at `/opt/isaaclab-venv`, locked by Isaac Lab's `uv.lock` | Isaac Lab tag |

Each Isaac Lab release is built for exactly one Isaac Sim version, so the two always move together.
Don't change one without the other. Isaac Lab v3.0.0 requires `isaacsim==6.2.0.0`, and it is not
supported on Isaac Sim 6.0.1 (the 6.0.1 match is `v3.0.0-beta2.patch1`).

The workspace build checks this pairing. If `isaac-lab-base` was built from a different Isaac Lab
release, `docker compose build` stops with an error telling you to run `./docker/build-base.sh`.

### Upgrading to a new Isaac Lab release

1. Find the Isaac Sim version the new tag uses:
   `git -C ~/IsaacLab show <tag>:docker/.env.base | grep ISAACSIM_VERSION`
2. Set `ISAACLAB_TAG` in `docker/build-base.sh` and `ISAACSIM_VERSION_EXPECTED` (plus the
   `isaac-workspace.isaaclab-version` label) in `docker/Dockerfile`.
3. Update the table above and the layout block at the top of this file.
4. Rebuild (see "Build" below), retrain or re-validate each project, and commit with a message that
   names both versions.

### History

| Date | Isaac Lab | Isaac Sim | Notes |
|---|---|---|---|
| 2026-11-05 | v3.0.0 | 6.2.0 | Moved to the stable release. Base image now uses a uv venv and runs as non-root `isaaclab`. |
| before | `release/3.0.0-beta2` (`v3.0.0-beta2.patch1` + 13 commits) | 6.0.1 | Twip's real-to-sim tuning was done on this version. |

## Host requirements

Isaac Sim 6.2.0 requirements, from NVIDIA's [requirements page](https://docs.isaacsim.omniverse.nvidia.com/6.2.0/installation/requirements.html):

| | Minimum | Recommended / tested |
|---|---|---|
| OS | Ubuntu 22.04 (deprecated) | **Ubuntu 24.04** |
| GPU | RTX 4080, 16 GB VRAM (needs RT cores, so no A100/H100) | RTX 5080 or better |
| Driver | NVIDIA tests 6.2.0 on **595.58.03** | 595.58.03 or newer |
| RAM | 32 GB | 64 GB+ |
| Disk | 50 GB SSD | more. The Isaac Sim image alone is tens of GB |

## One-time host setup

1. Install the NVIDIA driver (595.58+), [Docker Engine](https://docs.docker.com/engine/install/ubuntu/)
   and the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html), then:
   ```bash
   sudo nvidia-ctk runtime configure --runtime=docker && sudo systemctl restart docker
   docker run --rm --gpus all ubuntu nvidia-smi        # should list your GPU
   ```
2. Log in to NGC to pull Isaac Sim (username `$oauthtoken`, password = NGC API key):
   ```bash
   docker login nvcr.io
   ```

## Build

```bash
git clone --recursive https://github.com/<you>/isaac-workspace.git
cd isaac-workspace

# 1. Isaac Lab's base image (Isaac Sim 6.2.0 + Isaac Lab v3.0.0) -> image `isaac-lab-base`
./docker/build-base.sh

# 2. This workspace's image on top of it -> image `isaac-workspace:dev`
docker compose -f docker/docker-compose.yaml build
```

`build-base.sh` clones Isaac Lab to `~/IsaacLab` if it isn't there (override with `ISAACLAB_DIR=...`).
It checks out the pinned tag, checks that it is exactly that tag, and runs Isaac Lab's
`./docker/container.py build base`. It refuses to run if the Isaac Lab checkout has uncommitted changes.

To confirm what an image contains:
```bash
docker inspect isaac-workspace:dev --format '{{json .Config.Labels}}'
docker compose -f docker/docker-compose.yaml run --rm isaac bash -c 'echo $ISAACSIM_VERSION'   # 6.2.0
```

## Use

```bash
# interactive shell (starts in /workspace/isaac_projects)
docker compose -f docker/docker-compose.yaml run --rm isaac

# one-off headless training
docker compose -f docker/docker-compose.yaml run --rm isaac \
    bash -c "cd URDE_biped && python scripts/skrl/train.py --task=<TASK> --headless"
```

On startup the entrypoint installs every `isaac_projects/*/source/*/` package into the Isaac Lab venv
(`uv pip install -e`). `isaac_projects/` is bind-mounted, so edits on the host apply immediately and
`logs/` land on the host.

Inside the container:
- `python` runs `isaaclab.sh -p`, the venv Python with Isaac Sim's environment set up. Isaac Lab
  v3.0.0 prints a deprecation warning for `isaaclab.sh` on every call. This is harmless; the
  replacement (`uv run isaaclab`) arrives in 3.1.
- `pip` runs `uv pip`, which installs into the Isaac Lab venv. `pip install <pkg>` works as usual, but
  installs are lost when the container exits (`--rm`). Add permanent dependencies to the project's
  `setup.py` instead.

GUI (e.g. `play.py` without `--headless`): run `xhost +local:` on the host first.

### Non-root container user

Starting with Isaac Lab v3.0.0 the container runs as **`isaaclab` (uid 1000)**, not root.
- Your host user should also be uid 1000 (`id -u`; it is on a single-user Ubuntu install). The
  container writes `logs/` and `*.egg-info/` into the bind-mounted `isaac_projects/`, and with any
  other uid it gets permission errors.
- `apt-get` and other root commands fail in a running container. Put system packages in
  `docker/Dockerfile` (between the `USER root` / `USER isaaclab` lines) and rebuild.

## Adding a project

```bash
git submodule add https://github.com/<org>/<repo>.git isaac_projects/<name>
git commit -m "add <name>"
```
Restart the container. Anything with the Isaac Lab template layout (`source/<pkg>/setup.py`) is picked up.

Updating projects: `git submodule update --remote` (or `git pull` inside a project), then commit the
new pointers so the workspace records which versions work together.

## Remote / cluster training

```bash
docker compose -f docker/docker-compose.yaml --profile release build isaac-release
# then push isaac-workspace:release to a registry and run it on the GPU box
```
The release image has the projects copied in and installed, so it needs no mounts.

## Migrating an existing machine from the beta (Isaac Sim 6.0.1)

Fresh machines can ignore this section.

1. Rebuild both images: `./docker/build-base.sh`, then `docker compose -f docker/docker-compose.yaml build`.
2. Cache volumes: the compose project is now named `isaac-workspace`, so new, empty volumes
   (`isaac-workspace_*`) are created automatically. The old root-owned `docker_isaac-*` volumes are
   no longer used. Once everything works, delete them with `docker volume ls` and
   `docker volume rm <name>...`.
3. The first launch recompiles shaders for Isaac Sim 6.2.0, so expect a slow first start.
4. Files the old root container wrote into `isaac_projects/*/logs` are owned by root. If the new
   container can't write there: `sudo chown -R $(id -u):$(id -g) isaac_projects/*/logs`.
5. Re-validate trained policies. The Newton update in Isaac Sim 6.2.0 (1.6.1, MuJoCo 3.12, Warp 1.17)
   and the Isaac Lab changes can shift training results. Twip especially: compare against the beta
   baseline before trusting real-to-sim numbers.

## Notes

- Robot assets (`*.usd`) must be committed in each project (Git LFS recommended), or a fresh clone
  won't contain them. URDE_biped currently gitignores `**/*.usd`.
- Container installs of projects aren't persisted (`--rm`). Reinstalling takes a few seconds per start
  thanks to the uv cache volume.
