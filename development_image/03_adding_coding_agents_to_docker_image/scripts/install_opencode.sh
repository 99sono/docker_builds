#!/usr/bin/env bash
#
# install_opencode.sh
#
# Purpose:
#   Install the OpenCode CLI via the official installer (installs to
#   ~/.opencode/bin) and register its RTK plugin.
#
# What this script does:
#   - Downloads and installs the latest OpenCode CLI (v2, official installer,
#     no version pin) into $HOME/.opencode/bin (no npm, no conda needed).
#   - Ensures $HOME/.opencode/bin is on PATH via .bashrc.
#   - Verifies the 'opencode' command is available and reports its version.
#   - Runs `rtk init -g --opencode` to register the RTK plugin.
#
# Notes:
#   - No version pin: the official installer installs the latest release.
#     (Fast-moving CLI — do NOT pin; it is rebuilt as needed.)
#   - The Dockerfile sets ENV PATH with ~/.opencode/bin as well.
#   - RTK must already be installed (install_rtk.sh runs before this script).
#
set -euo pipefail

echo "[install_opencode] Downloading the official OpenCode installer..."
curl --proto '=https' --tlsv1.2 -fsSL https://opencode.ai/v2/install \
  | bash -s -- --no-modify-path

echo "[install_opencode] PATH setup in .bashrc"
if ! grep -qF '.opencode/bin' "$HOME/.bashrc"; then
    echo 'export PATH="$HOME/.opencode/bin:$PATH"' >> "$HOME/.bashrc"
fi

echo "[install_opencode] Verifying opencode is on PATH..."
if ! command -v opencode >/dev/null 2>&1; then
    echo "[install_opencode] ERROR: 'opencode' not found on PATH after installation." >&2
    exit 1
fi

# Version is printed for information only — it is NOT asserted (fast-moving CLI).
opencode --version
echo "[install_opencode] OpenCode CLI installed successfully."

# Register RTK plugin for OpenCode
echo "[install_opencode] Registering RTK plugin for opencode..."
export PATH="/home/developer/.local/bin:$PATH"
rtk init -g --opencode
echo "[install_opencode] RTK plugin for opencode registered."
