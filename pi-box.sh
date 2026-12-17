#!/bin/bash
set -euo pipefail

# One container per directory, derived from the full path.
# Podman names: [a-zA-Z0-9][a-zA-Z0-9._-]*, so sanitize '/' etc. to '-'.
# Long paths are truncated and suffixed with a short hash to stay unique.
slug=${PWD//[^a-zA-Z0-9._-]/-}
if (( ${#slug} > 48 )); then
    hash=$(printf '%s' "$PWD" | sha1sum | cut -c1-8)
    slug=${slug: -40}-${hash}
fi
container="pi-box${slug}"

if podman container exists "$container" 2>/dev/null; then
    # Container already exists: start it (and attach if it exited)
    exec podman start -ai "$container"
fi

exec podman run -it \
    --name "$container" \
    -v ~/.pi/agent/bin:/home/mamo/.pi/agent/bin:ro \
    -v ~/.pi/agent/git:/home/mamo/.pi/agent/git:ro \
    -v ~/.pi/agent/install:/home/mamo/.pi/agent/install:ro \
    -v ~/.pi/agent/models.json:/home/mamo/.pi/agent/models.json:ro \
    -v ~/.pi/agent/settings.json:/home/mamo/.pi/agent/settings.json:ro \
    -v .:/workspace \
    -w /workspace \
    --userns=keep-id pi-box