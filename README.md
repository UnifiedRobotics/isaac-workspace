# isaac-workspace

One Docker image for all Isaac Lab projects. Each project is its own git repo, included here as a submodule.

```
/isaac-sim                        Isaac Sim 6.0.1      (nvcr.io/nvidia/isaac-sim)
/workspace/isaaclab               Isaac Lab            (isaac-lab-base image)
/workspace/isaac_projects/
    URDE_biped/                   github.com/UnifiedRobotics/URDE-biped
    Twip/                         github.com/UnifiedRobotics/twip_rl
```

## One-time host setup

1. Install [Docker Engine](https://docs.docker.com/engine/install/ubuntu/) and the
   [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html), then:
   ```bash
   sudo nvidia-ctk runtime configure --runtime=docker && sudo systemctl restart docker
   docker run --rm --gpus all ubuntu nvidia-smi        # should list your GPU
   ```
2. Log in to NGC to pull Isaac Sim (username `$oauthtoken`, password = NGC API key):
   ```bash
   docker login nvcr.io
   ```
3. Build Isaac Lab's base image (Isaac Sim + Isaac Lab):
   ```bash
   cd ~/IsaacLab && ./docker/container.py build base     # produces image `isaac-lab-base`
   ```

## Use

```bash
git clone --recursive https://github.com/<you>/isaac-workspace.git
cd isaac-workspace
docker compose -f docker/docker-compose.yaml build

# interactive shell (starts in /workspace/isaac_projects)
docker compose -f docker/docker-compose.yaml run --rm isaac

# one-off headless training
docker compose -f docker/docker-compose.yaml run --rm isaac \
    bash -c "cd URDE_biped && python scripts/skrl/train.py --task=<TASK> --headless"
```

On startup the entrypoint `pip install -e`s every `isaac_projects/*/source/*/` package.
`isaac_projects/` is bind-mounted, so edits on the host apply immediately and `logs/` land on the host.

GUI (e.g. `play.py` without `--headless`): run `xhost +local:` on the host first.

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

## Notes

- Robot assets (`*.usd`) must be committed in each project (Git LFS recommended), or a fresh clone
  won't contain them. URDE_biped currently gitignores `**/*.usd`.
- Container installs of projects aren't persisted (`--rm`); reinstall takes a few seconds per start
  thanks to the pip cache volume.
