# Docker Compose Template — Dev Environment (Illustrative)

## Purpose

This template demonstrates how to run the final assembled development image produced by this layered build (Layer 04). It is intentionally minimal and focused on the dev environment only.

## Image to run

The template references the Layer 04 image with an overridable version:
```
services:
  dev:
    image: development-level04-project-stubs:${IMAGE_VERSION:-1.0.0}
```

You can change `IMAGE_VERSION` by exporting it in your shell or using a `.env` file next to `docker-compose.yml`:
```
IMAGE_VERSION=1.0.0
```

## Coding agent authentication

The current agent set (Layer 03) and their auth methods:

| Agent | Auth method | Env var needed? |
|-------|-------------|-----------------|
| Cline | VS Code / web auth flow | No |
| OpenCode | `opencode auth` / config file | No |
| Antigravity | Google OAuth (browser) | No |
| OpenAI Codex | `codex login` (interactive) | Optional: `OPENAI_API_KEY` |

The compose template passes `OPENAI_API_KEY` as an optional alternative to `codex login`. Other agents manage their own authentication internally.

## How to use

1. Build the images via the layered pipeline (01 → 02 → 03 → 04):
   ```
   cd scripts
   ./build_all.sh
   ```
2. Copy `.env.example` to `.env` (only if you need `OPENAI_API_KEY`):
   ```
   cp .env.example .env
   ```
3. Start the dev container:
   ```
   docker compose up -d
   ```
4. Connect via SSH:
   ```
   ssh -p 2222 developer@localhost
   ```
   Or enter interactively:
   ```
   ./03_enter_container.sh
   ```

## Ports

| Host | Container | Purpose |
|------|-----------|---------|
| 2222 | 22 | SSH access |

## Volumes (optional)

If you want your source code to persist on the host:
```
volumes:
  - ./workspace:/home/developer/dev
```

## Layered image structure

- **Layer 01**: Base software (sshd, base OS setup)
- **Layer 02**: Dev environments (Miniforge3, Java 21, build tools)
- **Layer 03**: Coding agents (RTK, Cline, OpenCode, Antigravity, Codex)
- **Layer 04**: Project stubs (final assembly image)

## Scripts

| Script | Purpose |
|--------|---------|
| `01_pull_images.sh` | Pulls the image (useful if built on another machine) |
| `02_start_dev.sh` | Starts the container via `docker compose up -d` |
| `03_enter_container.sh` | Enters the running container with an interactive shell |

## Security considerations

- Do not commit actual API keys to version control.
- Only commit `.env.example` (placeholders). Keep your real `.env` local and gitignored.

## Network patching (LAN inference servers)

Inside the container, `localhost` is the container itself and the host-only
hostnames (`spark01`, `spark02`, and the GPU host's own hostname) do not
resolve on their own — the container's `/etc/hosts` is managed by Docker and only contains the
container's own entries (and Docker regenerates it at container creation,
discarding anything baked into the image).

The final design is **hostname-based, with no IP patching for the 5090**:

- **RTX 5090 inference engine** — the dev service joins the external
  `development-network` (see `networks:` in `docker-compose.yml`) and reaches
  the inference server by its hostname `inference-server`:
  `http://inference-server:8000/v1` (hardcoded in the committed opencode
  template). No IP patching needed — the engine lives on the same network.
- **Spark 01 / Spark 02 engines** (LAN, not on the docker network) — the image
  runs `/usr/local/bin/ensure_inference_hosts.sh` at container start (via the
  entrypoint, quiet) and again at every login (via a `.bashrc` hook). It:
  1. ensures a dummy `127.0.0.1` `/etc/hosts` entry exists for `spark01` and
     `spark02` (if missing), and
  2. if `SPARK01_IP` / `SPARK02_IP` are set in the container's environment
     (this compose file passes them through from `.env`), rewrites the `/etc/hosts`
     lines to the real LAN IPs (via `sudo`, NOPASSWD for the developer user) —
     otherwise the login banner warns that the sparks are unreachable.
     The `.bashrc` hook runs in full (with the banner) at login; the entrypoint
     runs the script with `--quiet`.

  Do **not** add `extra_hosts` for the sparks: Docker appends `extra_hosts`
  entries *after* the baked hosts lines and the resolver uses first-match, so
  the baked dummies win regardless of the `extra_hosts` entry. The runtime
  rewrite is the reliable mechanism.

Secrets (`OPENCODE_*_API_KEY`) stay in `.env` (git-ignored) and are passed
through the `environment:` section — never baked into the image.
