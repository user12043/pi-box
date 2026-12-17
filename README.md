# pi-box

A lightweight, sandboxed environment for running [pi](https://pi.dev) inside a
Podman container.

Each directory you run `pi-box.sh` from gets its own persistent container, so
your working state survives between sessions while staying isolated from the
host.

## What it does

- Builds an Alpine-based image (`pi-box`) with bash, curl, git, fd, and ripgrep
- Installs Node 24 through nvm, so the Node version comes from the image rather than the distro package
- Mounts your host `~/.pi/agent` assets (bin, git, install, models.json, settings.json) read-only into the container, so pi itself is installed and updated on the host and never inside the box
- Mounts the current directory at the same path it has on the host, and mounts the host session history (`~/.pi/agent/sessions`) into the box, so pi inside and outside the box share one directory and one history
- Uses `--userns=keep-id` so container files are owned by your host user, and `--init` so stray child processes are reaped
- Starts the container, drops you into a bash shell inside it (so you choose how to start pi), and stops the container again when the shell exits; installed packages live in the container's writable layer, so they survive between sessions

## Requirements

- Podman
- A host `~/.pi/agent` directory with the pi agent installed

## Usage

```bash
./pi-box.sh
```

On first run in a directory, a container named `pi-box-<slug>` is created from
the image; on later runs the existing container is started. Either way you are
dropped into an interactive bash shell inside it, so you decide how to start pi
(`pi`, or `pi -r` to resume a previous session, and so on). Exiting the shell
stops the container again, but its filesystem is preserved, so anything you
installed is still there the next time you run the script in that directory.

### Session history

pi keeps sessions in `~/.pi/agent/sessions/--<cwd with slashes turned into
dashes>--` and only offers the sessions whose recorded cwd is the current
one. The box therefore mounts your project at its own host path (and works
there) instead of a fixed `/workspace`, and mounts `~/.pi/agent/sessions`
read-write into `/home/piuser/.pi/agent/sessions`. Both sides end up with the
same directory name, the same recorded cwd, and the same files, so:

- `pi -r` in the box lists the sessions you have on the host, and vice versa
- a session started in the box can be resumed on the host, and a session
  started on the host can be resumed in the box

The one thing to avoid is running pi as root: `manage` gives you a root shell,
and anything pi writes there lands on the host owned by a subuid instead of
you. Install as root, work as your user.

### Installing things

pi runs as an unprivileged user, so it cannot install system packages. Use
`manage` to get a root shell in the same container instead of starting pi:

```bash
./pi-box.sh manage
```

That is the room for preparing a directory before a session: `apk add` a JDK,
unpack a tarball, fetch fixtures. Everything you install lands in the
container's writable layer: it survives restarts, and is discarded if you
recreate the container.

## Container naming

Containers are named after the directory you run the script from. Long paths
are truncated and suffixed with a short hash to stay unique:

```
/home/<user>/projects/theproject  ->  pi-box-home-<user>-projects-theproject
```

## Image

The Dockerfile is minimal by design: Alpine 3.25, Node 24, and the tools pi
relies on. To rebuild after changes:

```bash
podman build -t pi-box .
```

A container keeps running the image it was created from, so rebuilding does not
reach a container that already exists. `pi-box.sh` warns you when that happens
and leaves the choice to you; recreating the container is what picks up the new
image. `./pi-box.sh rm` (or `remove`) removes the container for the current
directory:

```bash
./pi-box.sh rm
./pi-box.sh
```

This discards everything installed inside the container. If the image is
missing altogether, `pi-box.sh` stops and tells you to build it rather than
letting podman try to pull a `pi-box` that only exists locally.
