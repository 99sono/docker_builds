#!/bin/bash

# Generate SSH host keys if they don't already exist.
# The sshd-keygen script is idempotent: it checks for existing keys (e.g., /etc/ssh/ssh_host_*_key)
# and only generates missing keys. This ensures keys are not regenerated unnecessarily on container restarts,
# preventing issues with SSH clients expecting consistent host keys.
# Note: For consistent keys across container restarts, /etc/ssh/ must be persisted (e.g., via a Docker volume).
#  (e.g., -v ssh_keys:/etc/ssh).
# The '|| true' ensures the script continues even if sshd-keygen fails (e.g., due to permissions or missing directories).

# Generate SSH host keys if missing
if [ ! -f /etc/ssh/ssh_host_rsa_key ]; then
    echo Generate SSH host keys as they are missing.
    sudo /usr/bin/ssh-keygen -A
fi


# Start the SSH daemon in the background.
# This runs sshd as a service, allowing remote SSH connections to the container.
# NOTE: Start the SSH daemon as root using 'sudo su -c', as a workaround for
# "start-stop-daemon: unable to set gid to 0 (Operation not permitted)".
# Even though 'developer' is a passwordless sudoer (UID/GID 1000), starting sshd
# directly with sudo can still fail in Docker due to capability restrictions.
# This approach ensures sshd runs as root, while keeping the default user as 'developer'.
echo Start the ssh service.
sudo su -c "/usr/sbin/sshd"


# Run a custom SSH setup script if it exists.
# This allows additional SSH configuration (e.g., setting up user keys) as the 'developer' user.
# The script is optional and only executed if present.
if [ -f /usr/local/bin/setup_ssh.sh ]; then
    /usr/local/bin/setup_ssh.sh
fi


# Ensure the spark01/spark02 inference hostnames exist in /etc/hosts.
# The script is baked into the image (see the stage 01 Dockerfile) and:
#   - by default, adds dummy 127.0.0.1 /etc/hosts entries for spark01/spark02
#   - if SPARK01_IP / SPARK02_IP are set in the environment, rewrites the
#     /etc/hosts lines to the real LAN IPs (via sudo)
# It also prints the same prominent banner at login time (via .bashrc) when
# any of the hostnames still resolve to 127.0.0.1. Non-fatal: a failure here
# must never stop the container from starting.
if [ -x /usr/local/bin/ensure_inference_hosts.sh ]; then
    # --quiet: hosts work happens without printing the login banner (the
    # .bashrc hook prints it). Never fatal.
    /usr/local/bin/ensure_inference_hosts.sh --quiet || true
fi


# Grant access to a mounted host docker socket (docker-out-of-docker).
# The socket's group is a host-side id (e.g. gid 1001 'docker' on Docker
# Desktop WSL2); this script (baked, stage 01) creates it in the image if
# missing and adds 'developer' to it. Non-fatal: a failure here must never
# stop the container from starting.
if [ -x /usr/local/bin/setup_docker_socket.sh ]; then
    /usr/local/bin/setup_docker_socket.sh || true
fi


# Install the OpenCode config template into ~/.config/opencode (first start
# only — the helper refuses to overwrite an existing real config, so this is
# a no-op on restarts and never clobbers the user's own config). The helper
# is baked into the image at /home/developer/opencode-config/ (stage 03).
# Non-fatal: a failure here must never stop the container from starting.
if [ ! -f "$HOME/.config/opencode/opencode.jsonc" ] && [ ! -f "$HOME/.config/opencode/opencode.json" ] && [ -x /home/developer/opencode-config/setup_opencode_config.sh ]; then
    /home/developer/opencode-config/setup_opencode_config.sh || true
fi


# Keep the container running indefinitely.
# Using 'tail -f /dev/null' as a lightweight way to prevent the container from exiting,
# while running as the 'developer' user.
exec tail -f /dev/null