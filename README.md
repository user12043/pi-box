# pi-box

A lightweight, sandboxed environment for running [pi](https://pi.dev) inside a
Podman container.

Each directory you run `pi-box.sh` from gets its own persistent container, so
your working state survives between sessions while staying isolated from the
host.

## What it does

- Builds an Alpine-based image (`pi-box`) with Node.js, bash, curl, fd, and ripgrep
- Installs Node 24 via nvm and the pi agent CLI
- Mounts your host `~/.pi/agent` assets (bin, git, install, models.json, settings.json) read-only into the container
- Mounts the current directory as `/workspace`
- Uses `--userns=keep-id` so container files are owned by your host user

## Requirements

- Podman
- A host `~/.pi/agent` directory with the pi agent installed

## Usage

```bash
./pi-box.sh
```

That's it. On first run in a directory, a container named `pi-box-<slug>` is
created from the image and started. On subsequent runs, the existing container
is restarted and attached.

## Container naming

Containers are named after the directory you run the script from. Long paths
are truncated and suffixed with a short hash to stay unique:

```
/home/user12043/apps/ai/pi-container  ->  pi-box-home-user12043-apps-ai-pi-container
```

## Image

The Dockerfile is minimal by design: Alpine 3.25, Node 24, and the tools pi
relies on. To rebuild after changes:

```bash
podman build -t pi-box .
```