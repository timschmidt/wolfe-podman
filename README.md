# wolfe-podman

This directory adds a Podman-based container for the `wolfe` CLI built from `https://github.com/timschmidt/wolfe`.

The builder stage uses Rust 1.91 because the current `timschmidt/wolfe` dependency stack requires at least that compiler version.

## Host prerequisites

1. Install Podman.
2. Install the Nvidia Container Toolkit on the host. On Fedora, NVIDIA's current docs use `dnf`:

```bash
curl -s -L https://nvidia.github.io/libnvidia-container/stable/rpm/nvidia-container-toolkit.repo | \
  sudo tee /etc/yum.repos.d/nvidia-container-toolkit.repo
sudo dnf install -y nvidia-container-toolkit
```

3. Generate the Nvidia CDI spec once on the host:

```bash
sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml
```

4. Confirm Podman can see the GPU device name:

```bash
podman run --rm --device nvidia.com/gpu=all ubuntu:24.04 nvidia-smi
```

If you prefer, you can install `nvidia-container-toolkit-base` instead when you only need CDI generation support.

## Build

```bash
./wolfe-podman build
```

The build clones Wolfe from `https://github.com/timschmidt/wolfe.git` at the `main` branch by default. Override that with `WOLFE_REPO_URL` and `WOLFE_REPO_REF` if you want to test a fork, tag, or commit-ish that Git can resolve with `--branch`.

## Pre-download model caches

This uses network access inside the container and stores the resulting Hugging Face, Torch, TensorFlow Hub, and related caches in the Podman volume `wolfe-cache` by default.

GPU access is not required for this step.

```bash
./wolfe-podman download-models
```

## Run

Ingest a host path read-only:

```bash
./wolfe-podman run --path /usr/share/doc
```

Use an explicit writable index location:

```bash
./wolfe-podman run --path /usr/share/doc --db ./index/wolfe.lance
```

Use the default persisted index volume instead of a host path:

```bash
./wolfe-podman run --path /usr/share/doc
```

Search an existing index:

```bash
./wolfe-podman run --search "error handling in rust" --db ./index/wolfe.lance
```

Force CUDA explicitly:

```bash
./wolfe-podman run --path /usr/share/doc --device cuda
```

## What the wrapper does

- Builds the runtime from `Containerfile`.
- Clones Wolfe from `https://github.com/timschmidt/wolfe.git` during the image build instead of using a local checkout.
- Mounts `--path` inputs read-only at the same absolute path inside the container.
- Uses the Podman named volume `wolfe-cache` for `/cache` by default so models are downloaded once and reused across runs.
- Uses the Podman named volume `wolfe-db` for `/data` by default and stores the default Lance index at `/data/wolfe.lance`.
- If `--db` is passed explicitly, mounts that host path's parent directory read-write so the Lance database persists at the requested host location.
- Passes `--device nvidia.com/gpu=all` to Podman so CUDA is exposed through the Nvidia Container Toolkit CDI device.
- Leaves Podman CPU limits unset and exports thread-count environment variables from the detected container CPU count so Wolfe can use all available cores.
- Installs Python dependencies into an internal virtualenv instead of modifying distro-managed Python packages in the runtime image.

## Notes

- Network access is left enabled, which is Podman's default, so model downloads work.
- Image builds also need network access so the builder stage can clone the Wolfe repository from GitHub.
- The wrapper uses `--security-opt=label=disable` to avoid SELinux relabel conflicts on arbitrary host paths and GPU device injection.
- If you need extra host files such as an ignore file, pass them with Wolfe's normal CLI flags and the wrapper will mount those paths read-only as well.
- Override the default volume names with `WOLFE_CACHE_VOLUME` and `WOLFE_DB_VOLUME` if you want separate persistent stores for different users or datasets.
- Override `WOLFE_REPO_URL` and `WOLFE_REPO_REF` if you want the image to build from a different Wolfe remote or ref.
