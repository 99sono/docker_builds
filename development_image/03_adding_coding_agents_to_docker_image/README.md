# Layer 03 — Adding Coding Agents to Docker Image

## Purpose
This layer builds on top of the Level 02 "dev environments" image to install AI coding agent CLIs and the RTK (Retool) plugin system.

This follows the project's layered approach:
- Level 01: Base software
- Level 02: Development environments (Java, Node.js, Python via Miniforge, build tools)
- Level 03: Coding agents (this layer)
- Level 04: Project stubs and final assembly

## Agents Included

| Agent | Install Method | RTK Plugin Command |
|-------|---------------|-------------------|
| RTK (shared) | Native binary (curl) | — |
| Cline | `npm install -g cline` | `rtk init --agent cline` |
| OpenCode | `scripts/install_opencode.sh` (official installer, latest) | `rtk init -g --opencode` |
| Antigravity | Native binary (curl) | `rtk init --agent antigravity` |
| OpenAI Codex | `npm install -g @openai/codex` | `rtk init -g --codex` |

## Install Order

1. **RTK** — shared prerequisite, must be installed first
2. **Cline** — npm global + RTK plugin
3. **OpenCode** — npm global + RTK plugin
4. **Antigravity** — native binary + RTK plugin
5. **OpenAI Codex** — npm global + RTK plugin

Each agent's install script is self-contained: it installs the agent AND registers its RTK plugin in one atomic step.

## Build Instructions
From this directory:
```bash
./build.sh
```

This will produce an image tagged as:
```
development-level03-coding-agents:${IMAGE_VERSION}
```

## Verify Instructions
```bash
cd verify
./00_run_all_verifications.sh
```

## Runtime API Keys
For real usage, agents require authentication at runtime:
- Cline: Uses its own auth flow
- OpenCode: API key via config
- Antigravity: Google auth
- OpenAI Codex: `codex login` (exposes port 1455 for auth callback)

Verification scripts only check command presence and version, not API access.

## Files in this layer
- `Dockerfile`: Builds on Level 02 and installs all agents.
- `scripts/`: Self-contained installer scripts (one per agent + RTK).
- `build.sh`: Builds the Level 03 image.
- `verify/`: Verification scripts and orchestrator.

## OpenCode config template & runtime setup

The committed template `opencode.config.template.jsonc` is an educational
skeleton of a real `~/.config/opencode/opencode.json`. It contains **no real
IPs, no API keys** — only the hostname-based base URLs (see "Network design" below)
and:

- `{env:OPENCODE_..._API_KEY}` placeholders for secrets (substituted by opencode
  from the environment at runtime).

### Pre-build placement (local dev only — never commit the real file)

If you want a real config baked into a **local, never-published** image, copy
your real `~/.config/opencode/opencode.json` into this directory **before**
building. That file is git-ignored (see the repo-root `.gitignore` entry for
`development_image/03_adding_coding_agents_to_docker_image/opencode.json`), so
it cannot be committed accidentally.

> Do **not** bake the real config into an image that will be published — the
> secrets would leak to Docker Hub. See `opencode_config_notes.md` for the
> safe pattern.

### Recommended mechanism (safe, publishable): runtime setup

No URL patching is needed — the template already carries the right hostnames.
The image bakes the template + helper into `/home/developer/opencode-config/`
(no secrets — only hostname baseURLs + `{env:...}` placeholders), owned by the
developer user. To install it locally, run the helper:

```bash
/home/developer/opencode-config/setup_opencode_config.sh
```

The script:

- writes `~/.config/opencode/opencode.jsonc` (never overwrites an existing
  `opencode.json` / `opencode.jsonc` — back up your real config first),
- leaves `{env:...}` secret placeholders intact (substituted at runtime by opencode),
- never prints secret values,
- leaves the file private (`chmod 600`).

The finished config references inference servers by **hostname** — the
container-local design below makes those hostnames resolvable.

### Network design (inside the container)

- **RTX 5090 engine** — the container joins the external `development-network`
  (see `development_image/05_docker_compose_template/docker-compose.yml`) and is
  reached by its hostname `inference-server`: `http://inference-server:8000/v1`
  (hardcoded in the template). No IP patching needed.
- **Spark 01 / Spark 02 engines** (LAN, not on the docker network) — the
  container gets container-local **dummy `127.0.0.1` hosts** for `spark01` /
  `spark02` (via `/usr/local/bin/ensure_inference_hosts.sh`, wired at container
  start via the entrypoint (`--quiet`) and at every login via `.bashrc`). A prominent login banner warns while they still point at
  `127.0.0.1`. To patch to the real LAN IPs, set `SPARK01_IP` / `SPARK02_IP` in
  the container's environment (docker-compose `.env`) and re-run
  `ensure_inference_hosts.sh` — it rewrites `/etc/hosts` via `sudo` (NOPASSWD for
  the developer user). The login hook applies this automatically at every login
  when the env vars are set; the banner disappears once the real IPs land.
- **No `extra_hosts` for the sparks** — Docker appends `extra_hosts` entries
  *after* the baked hosts lines and the resolver uses first-match, so baked
  dummies win regardless of any `extra_hosts` entry. The runtime rewrite above
  is the reliable mechanism. (Note: Docker regenerates `/etc/hosts` at container
  start, so the dummy entries are ensured at login by the hook, not baked into
  the image's `/etc/hosts` file.)
- **Secrets** stay in the container environment via compose — the template never
  carries them.
