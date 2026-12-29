#!/bin/bash
#
# setup_docker_socket.sh — runtime socket preparation (called from the
# stage 01 entrypoint at container start; non-fatal).
#
# When the host docker socket is bind-mounted into the container
# (compose: /var/run/docker.sock), its group is a HOST-side id (e.g.
# 'docker', gid 1001 on Docker Desktop WSL2) that does not exist inside
# the image. This script creates a group with that gid (if missing) and
# adds the 'developer' user to it, so plain `docker` commands work for
# the developer user without sudo (docker-out-of-docker).
#
# Idempotent; safe to run on every container start. Exits quietly when no
# socket is mounted. Never fatal (the entrypoint also calls it with || true).
#
set -u

SOCK=/var/run/docker.sock

# No socket mounted -> nothing to do (quiet exit).
[ -S "$SOCK" ] || exit 0

GID="$(stat -c %g "$SOCK" 2>/dev/null)" || exit 0
[ -n "$GID" ] || exit 0

# Ensure a group exists for the socket's gid.
if ! getent group "$GID" >/dev/null; then
    sudo groupadd -g "$GID" docker || exit 0
fi
GROUP="$(getent group "$GID" | cut -d: -f1)"

# Add 'developer' to that group (idempotent).
if ! id -nG developer | tr ' ' '\n' | grep -qx "$GROUP"; then
    sudo usermod -aG "$GROUP" developer || exit 0
    echo "docker socket: added developer to group '$GROUP' (gid $GID)"
fi