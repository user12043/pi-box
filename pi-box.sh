#!/bin/bash
set -euo pipefail

usage() {
    printf 'usage: pi-box.sh [command]\n\n'
    printf 'commands:\n'
    printf '  (none)      bash shell (start pi yourself)\n'
    printf '  manage      root shell for installing packages\n'
    printf '  rm, remove  remove the container for this directory\n'
    printf '  -h, --help  show this help\n'
}

action=""
if [ $# -gt 0 ]; then
    case "$1" in
        -h | --help) usage; exit 0 ;;
        manage) action="manage" ;;
        rm | remove) action="remove" ;;
        *)
            printf 'pi-box.sh: unknown command: %s\n' "$1" >&2
            exit 2
            ;;
    esac
fi
if [ $# -gt 1 ]; then
    printf 'pi-box.sh: unexpected argument: %s\n' "$2" >&2
    exit 2
fi

slug=${PWD//[^a-zA-Z0-9._-]/-}
if (( ${#slug} > 48 )); then
    hash=$(printf '%s' "$PWD" | sha1sum | cut -c1-8)
    slug=${slug: -40}-${hash}
fi
container="pi-box${slug}"

# rm/remove: delete the container for this directory and stop
if [ "$action" = "remove" ]; then
    if podman container exists "$container" 2>/dev/null; then
        podman rm -f "$container" >/dev/null
        printf 'removed %s\n' "$container"
    else
        printf 'pi-box.sh: no container %s to remove\n' "$container" >&2
        exit 1
    fi
    exit 0
fi

# pi stores sessions in <agent dir>/sessions/--<cwd with / and : turned into ->--,
# and filters them by the cwd recorded in the session header. So the directory pi
# sees inside the box has to be the very same string as on the host, otherwise a
# session started in the box is invisible to pi started on the host (and the other
# way round). Mounting the project at its own host path and working directory
# there keeps both the recorded cwd and the derived session directory identical.
project=$(pwd -P)
case $project in
    *:* | *,*)
        printf 'pi-box.sh: %s contains ":" or ",", which podman cannot map as a mount point\n' "$project" >&2
        exit 1
        ;;
esac

agent_home=$HOME/.pi/agent
sessions_host=$agent_home/sessions
sessions_container=/home/piuser/.pi/agent/sessions

if ! podman image exists pi-box 2>/dev/null; then
    {
        printf 'error: no pi-box image found. Build it first:\n'
        printf '    podman build -t pi-box .\n'
    } >&2
    exit 1
fi

if podman container exists "$container" 2>/dev/null; then
    if current=$(podman image inspect --format '{{.Id}}' pi-box 2>/dev/null) &&
       pinned=$(podman container inspect --format '{{.Image}}' "$container" 2>/dev/null) &&
       [ -n "$current" ] && [ -n "$pinned" ] && [ "$current" != "$pinned" ]; then
        printf 'warning: %s was created from an older pi-box image\n' "$container" >&2
        printf 'warning: recreate it to pick up image changes\n' >&2
    fi
else
    # create it here so podman does not end up owning it
    mkdir -p "$sessions_host"
    podman create \
        --name "$container" \
        --init \
        --entrypoint tail \
        -v "$agent_home/bin:/home/piuser/.pi/agent/bin:ro" \
        -v "$agent_home/git:/home/piuser/.pi/agent/git:ro" \
        -v "$agent_home/install:/home/piuser/.pi/agent/install:ro" \
        -v "$agent_home/models.json:/home/piuser/.pi/agent/models.json:ro" \
        -v "$agent_home/settings.json:/home/piuser/.pi/agent/settings.json:ro" \
        -v "$agent_home/mcp.json:/home/piuser/.pi/agent/mcp.json:ro" \
        -v "$agent_home/extensions:/home/piuser/.pi/agent/extensions:ro" \
        -v "$sessions_host:$sessions_container" \
        -v "$project:$project" \
        -w "$project" \
        --userns=keep-id \
        pi-box -f /dev/null >/dev/null
fi

# exec needs a running container, so start it if it isn't already
if [ "$(podman container inspect --format '{{.State.Status}}' "$container")" != "running" ]; then
    podman start "$container" >/dev/null
fi

# drop into a shell (not pi directly) so the user can pick how to start it,
# e.g. `pi` or `pi -r`; stop the container again once the shell exits
session_status=0
if [ "$action" = "manage" ]; then
    podman exec -u root -it "$container" bash || session_status=$?
else
    podman exec -it "$container" bash || session_status=$?
fi

podman stop "$container" >/dev/null

exit "$session_status"
