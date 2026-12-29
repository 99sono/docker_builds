# Base Software Image (Level 01)

This layer provides the foundation for development environments with system utilities and security configurations.

## Contents

### System Tools
- Version Control: git, git-lfs
- Network Tools: net-tools, curl, wget, tcpdump
- System Monitoring: htop, top, psmisc
- Text Editors: vim, nano
- Terminal Multiplexer: tmux
- Compression: zip, unzip
- System Services: logrotate, cron
- SSH Server with secure configuration

### Docker Support (client-only)
- Docker CLI + compose plugin baked in at build time (`scripts/install_docker_cli.sh`, pinned versions)
- `scripts/setup_docker_socket.sh` (entrypoint, container start) grants the `developer` user access to a bind-mounted host docker socket — no sudo needed
- No daemon inside the image: containers started from within are driven by the HOST daemon via `/var/run/docker.sock` (docker-out-of-docker), e.g. to test the inference-containers scripts from inside the dev container

### Development Setup
- Non-root user 'developer' with sudo access
- Structured workspace in /home/developer/dev
- Git-aware command prompt
- Timezone configuration (default: Europe/Zurich)

## Building

```bash
# From this directory
./build.sh
```

## Usage

1. Start a container:
```bash
docker run -d \
  -p 2222:22 \
  --name base-dev \
  development-level01-basic-software:1.0.0
```

2. Configure SSH access:
```bash
# Copy your SSH public key
docker cp ~/.ssh/id_rsa.pub base-dev:/home/developer/.ssh/authorized_keys

# Fix permissions inside container
docker exec base-dev chown developer:developer /home/developer/.ssh/authorized_keys
docker exec base-dev chmod 600 /home/developer/.ssh/authorized_keys
```

3. Connect:
```bash
ssh -p 2222 developer@localhost
```

## Customization

### SSH Configuration
- Edit `config/sshd_config` before building
- Key-based authentication only
- Root login disabled

### Workspace Structure
The `/home/developer/dev` directory contains:
- java/
- python/
- node/

Each directory is prepared for its respective development environment.

## Inference hostnames (spark01 / spark02)

This mechanism is wired in two places:

- at container start (the entrypoint calls the script with `--quiet`), and
- at every interactive login (a one-line hook appended to `.bashrc`).

The script (`/usr/local/bin/ensure_inference_hosts.sh`):

- ensures dummy `127.0.0.1` `/etc/hosts` entries exist for the `spark01` and
  `spark02` hostnames (the sparks live on the LAN, not on the docker network), and
- if `SPARK01_IP` / `SPARK02_IP` are set in the environment, rewrites the
  `/etc/hosts` lines to the real LAN IPs (via `sudo` — NOPASSWD for the
  developer user), and
- prints a prominent error banner at login while any of the hostnames still
  point at `127.0.0.1` (quiet mode used at container start).

Docker regenerates `/etc/hosts` at container creation, so the dummy entries
are ensured at container start and at every login, not baked into the image's
`/etc/hosts` file. Do NOT use
`extra_hosts` to override them — Docker appends `extra_hosts` after the baked
lines and the resolver uses first-match. The runtime rewrite above is the
reliable mechanism.

## OpenCode config auto-install (stage 03+)

At container start the entrypoint installs the OpenCode config template into
`~/.config/opencode/opencode.jsonc` (if not already present) via the baked
`/home/developer/opencode-config/setup_opencode_config.sh` — first-start only,
never overwrites an existing real config, non-fatal. The 5090 engine's URL is
hardcoded in the template; secrets stay in the environment via `{env:...}`.
