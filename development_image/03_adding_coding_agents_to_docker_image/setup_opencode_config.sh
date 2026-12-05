#!/bin/bash
# setup_opencode_config.sh — install the committed opencode config template
# as the local OpenCode config in the user's home directory.
#
# What it does:
#   1. Copies opencode.config.template.jsonc to
#      ~/.config/opencode/opencode.jsonc
#   2. Sets the file readable only by you (chmod 600).
#   3. Refuses to overwrite an existing real config — the real config is
#      authoritative; back it up first if you really want a regenerated file.
#   4. Reports the {env:...} secret placeholders that must be set in the
#      environment at runtime. It NEVER prints secret values.
#
# The template contains:
#   - the real hostname-based baseURLs (spark01/spark02 container-local dummy
#     hosts until /etc/hosts is patched; inference-server over the external
#     development-network) — no URL tokens to substitute;
#   - {env:OPENCODE_SPARK01_API_KEY} / {env:OPENCODE_SPARK02_API_KEY} /
#     {env:OPENCODE_RYZEN9_API_KEY} secret placeholders (substituted by
#     OpenCode at runtime).
#
# Usage:
#   ./setup_opencode_config.sh
#
# No arguments needed. Do NOT pipe real secrets through this script — set the
# OPENCODE_* environment variables in the shell or docker-compose .env instead.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/opencode.config.template.jsonc"
CONFIG_DIR="${HOME}/.config/opencode"
TARGET="${CONFIG_DIR}/opencode.jsonc"

if [ ! -f "${TEMPLATE}" ]; then
    echo "[setup_opencode_config] ERROR: template not found: ${TEMPLATE}" >&2
    exit 1
fi

# Refuse to clobber an existing real config — the real config is authoritative.
for existing in "${CONFIG_DIR}/opencode.json" "${CONFIG_DIR}/opencode.jsonc"; do
    if [ -f "${existing}" ]; then
        echo "[setup_opencode_config] ERROR: ${existing} already exists." >&2
        echo "[setup_opencode_config] This script never overwrites an existing config." >&2
        echo "[setup_opencode_config] Back it up first (e.g. mv ${existing} ${existing}.bak), then re-run." >&2
        exit 2
    fi
done

mkdir -p "${CONFIG_DIR}"
cp "${TEMPLATE}" "${TARGET}"
# The finished config holds secret placeholders; keep it private.
chmod 600 "${TARGET}"

echo "[setup_opencode_config] Wrote ${TARGET}"
echo "[setup_opencode_config] Secrets stay in the environment. Before running opencode, set:"
echo "  OPENCODE_SPARK01_API_KEY, OPENCODE_SPARK02_API_KEY, OPENCODE_RYZEN9_API_KEY"
echo "[setup_opencode_config] (opencode substitutes them via {env:...} at runtime)."
