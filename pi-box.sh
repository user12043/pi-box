#!/bin/bash
set -euo pipefail

usage() {
    printf 'usage: pi-box.sh [--manage]\n\n'
    printf '  (no flags)  bash shell (start pi yourself)\n'
    printf '  --manage    root shell for installing packages\n'
}

manage=0
if [ $# -gt 0 ]; then
    case "$1" in
        -h | --help) usage; exit 0 ;;
        --manage) manage=1 ;;
        *)
            printf 'pi-box.sh: unknown option: %s\n' "$1" >&2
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
    podman create \
        --name "$container" \
        --init \
        --entrypoint tail \
        -v ~/.pi/agent/bin:/home/piuser/.pi/agent/bin:ro \
        -v ~/.pi/agent/git:/home/piuser/.pi/agent/git:ro \
        -v ~/.pi/agent/install:/home/piuser/.pi/agent/install:ro \
        -v ~/.pi/agent/models.json:/home/piuser/.pi/agent/models.json:ro \
        -v ~/.pi/agent/settings.json:/home/piuser/.pi/agent/settings.json:ro \
        -v .:/workspace \
        -w /workspace \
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
if [ "$manage" -eq 1 ]; then
    podman exec -u root -it "$container" bash || session_status=$?
else
    podman exec -it "$container" bash || session_status=$?
fi

podman stop "$container" >/dev/null

exit "$session_status"
