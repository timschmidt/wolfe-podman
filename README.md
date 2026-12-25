# wolfe-podman

[Wolfe](https://github.com/timschmidt/wolfe), multimodal semantic file search, in a Podman container with everything it
can use: LibreOffice, ffmpeg, libheif, F3D, archive tools and the CUDA libraries.

## Quick start

```bash
./wolfe-podman build
./wolfe-podman download-models                          # about 4 GB, once
./wolfe-podman run --path ~/Documents
./wolfe-podman run --search "error handling in rust"
```

`run` takes [the same options as Wolfe](https://github.com/timschmidt/wolfe#options). Files are mounted read-only at the
same path as on the host, so results show real paths.

The index is kept in a Podman volume. To keep it in a directory of yours instead, always pass `--db`:

```bash
./wolfe-podman run --path ~/Documents --db ~/index/wolfe.lance
./wolfe-podman run --search "error handling in rust" --db ~/index/wolfe.lance
```

## For AI agents (MCP)

`wolfe-podman mcp` serves an agent on stdin and stdout. Agents can only read the directories named with
`--allow-root`; nothing else of yours is visible in the container. For Claude Code:

```bash
claude mcp add wolfe -- /path/to/wolfe-podman mcp --allow-root ~/Documents
```

For clients with a configuration file:

```json
{
  "mcpServers": {
    "wolfe": {
      "command": "/path/to/wolfe-podman",
      "args": ["mcp", "--allow-root", "/home/me/Documents"]
    }
  }
}
```

To serve several agents from one container, use HTTP. It listens on 127.0.0.1 only:

```bash
export WOLFE_MCP_TOKEN=$(openssl rand -hex 32)
./wolfe-podman mcp-http 8000 --allow-root ~/Documents
claude mcp add --transport http wolfe http://127.0.0.1:8000/mcp --header "Authorization: Bearer $WOLFE_MCP_TOKEN"
```

## CUDA 12 and CUDA 13

The image contains the CUDA 12 libraries by default, which work with the widest range of drivers. To use CUDA 13, which
needs driver 580 or newer, set `WOLFE_CUDA=13` for every command. The two images can exist side by side:

```bash
WOLFE_CUDA=13 ./wolfe-podman build
WOLFE_CUDA=13 ./wolfe-podman run --path ~/Documents
```

## GPU access

Without a GPU, Wolfe runs on the CPU. To use an NVIDIA GPU, install the
[NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html).
Recent versions describe the GPU to Podman by themselves; with older ones, run this once, and again after every driver
update:

```bash
sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml
```

## Settings

| Variable | Default | |
|---|---|---|
| `WOLFE_CUDA` | `12` | CUDA version of the image, `12` or `13` |
| `WOLFE_GPU` | `auto` | `off` for the CPU, `on` to fail without a GPU |
| `WOLFE_OFFLINE` | `0` | `1` to run without any network, once the models are downloaded |
| `WOLFE_MCP_TOKEN` | | Token for `mcp-http` |
| `WOLFE_IMAGE_TAG` | `localhost/wolfe-podman:cuda12` | Image to build and run |
| `WOLFE_REPO_URL`, `WOLFE_REPO_REF` | this project, `rust` | What to build: a branch, tag or full commit id |
| `WOLFE_CDI_DEVICE` | `nvidia.com/gpu=all` | GPU to use |
| `WOLFE_MODEL_VOLUME`, `WOLFE_INDEX_VOLUME` | `wolfe-models`, `wolfe-index` | Podman volumes |

## Notes

- The container runs as you, so indexes and files belong to you, and it can read what you can read.
- SELinux separation is turned off for the container (`--security-opt=label=disable`): the alternative is relabelling
  your files.
- The first speech recognition on your GPU tunes it in the background for some minutes, while the CPU does the work. The
  result is kept in the model volume. It is saved when tuning finishes, so a short run does not get there; `--watch` or an
  MCP server does.
- `build` looks up the newest commit of the branch, so building again is enough to update.
- Earlier versions used the volumes `wolfe-cache` and `wolfe-db`. Their contents are of no use to this version. Look at
  what they hold, then remove them with `podman volume rm wolfe-cache wolfe-db`.
