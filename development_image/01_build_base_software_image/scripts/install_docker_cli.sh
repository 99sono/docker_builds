#!/bin/bash
#
# install_docker_cli.sh — bake the Docker CLI + compose plugin into the image
# (stage 01, run at BUILD time from the Dockerfile).
#
# CLIENT ONLY: this installs the `docker` CLI and the compose plugin — NOT
# dockerd/containerd. The image never runs its own daemon; containers started
# from inside the dev container are driven by the HOST daemon through the
# bind-mounted /var/run/docker.sock (docker-out-of-docker). That is how the
# inference-containers scripts (RTX 5090 stack) get tested from inside.
#
# Versions are PINNED for reproducible builds (repo convention: fast-moving
# agent CLIs stay unpinned, infrastructure tooling is pinned). The CLI is
# backward compatible with older daemons, so a pinned CLI works against
# newer hosts; bump deliberately:
#   - Docker CLI static builds: https://download.docker.com/linux/static/stable/
#   - Compose releases:         https://github.com/docker/compose/releases
# Override at build time if needed:
#   DOCKER_CLI_VERSION=29.10.1 DOCKER_COMPOSE_VERSION=v5.8.1 ./install_docker_cli.sh
#
set -euo pipefail

DOCKER_CLI_VERSION="${DOCKER_CLI_VERSION:-29.10.1}"
DOCKER_COMPOSE_VERSION="${DOCKER_COMPOSE_VERSION:-v5.8.1}"

# Architecture mapping (the build host is x86_64; aarch64 kept for portability)
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64)  DOCKER_ARCH="x86_64";  COMPOSE_ARCH="x86_64" ;;
    aarch64) DOCKER_ARCH="aarch64"; COMPOSE_ARCH="aarch64" ;;
    *) echo "❌ Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

DOCKER_TGZ_URL="https://download.docker.com/linux/static/stable/${DOCKER_ARCH}/docker-${DOCKER_CLI_VERSION}.tgz"
COMPOSE_URL="https://github.com/docker/compose/releases/download/${DOCKER_COMPOSE_VERSION}/docker-compose-linux-${COMPOSE_ARCH}"

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

echo "=== Installing Docker CLI ${DOCKER_CLI_VERSION} + compose ${DOCKER_COMPOSE_VERSION} (${ARCH}) ==="

# --- 1. docker CLI (static binary) ---
echo "Downloading ${DOCKER_TGZ_URL} ..."
curl -fsSL "$DOCKER_TGZ_URL" -o "$TMPDIR/docker.tgz"
# Extract ONLY the docker CLI binary — never dockerd/containerd (no daemon in image)
tar -xzf "$TMPDIR/docker.tgz" -C "$TMPDIR" docker/docker
install -m 0755 "$TMPDIR/docker/docker" /usr/local/bin/docker

# --- 2. compose plugin (discovered by the CLI as 'docker compose ...') ---
echo "Downloading ${COMPOSE_URL} ..."
curl -fsSL "$COMPOSE_URL" -o "$TMPDIR/docker-compose"
mkdir -p /usr/local/lib/docker/cli-plugins
install -m 0755 "$TMPDIR/docker-compose" /usr/local/lib/docker/cli-plugins/docker-compose

# --- 3. Verify (neither check needs a daemon) ---
echo "--- verifying installation ---"
/usr/local/bin/docker --version
docker compose version

echo "✅ Docker CLI + compose plugin installed (client-only; daemon stays on the host)"