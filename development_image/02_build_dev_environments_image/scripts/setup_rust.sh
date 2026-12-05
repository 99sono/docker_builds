#!/bin/bash
# setup_rust.sh — install the pinned Rust toolchain for the developer user.
#
# Installs (into /home/developer, not system paths):
#   - rustup-init with --profile minimal and a pinned default toolchain
#   - cargo (via rustup)
#   - clippy and rustfmt components
#   - ~/.cargo/bin on PATH via .bashrc (the Dockerfile also sets ENV PATH)
#
# The toolchain is pinned for reproducible, publishable images. To upgrade,
# bump RUST_VERSION here (or in a future 00_common_env.sh constant), rebuild.

set -euo pipefail

RUST_VERSION="1.100.1"   # pinned; bump deliberately + rebuild
export RUSTUP_HOME="$HOME/.rustup"
export CARGO_HOME="$HOME/.cargo"

echo "[setup_rust] Downloading rustup-init..."
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
  | sh -s -- -y --no-modify-path --default-toolchain "${RUST_VERSION}" --profile minimal

source "$HOME/.cargo/env"

echo "[setup_rust] Installing components: clippy, rustfmt"
rustup component add clippy rustfmt

echo "[setup_rust] PATH setup in .bashrc"
if ! grep -q '.cargo/bin' "$HOME/.bashrc"; then
    echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> "$HOME/.bashrc"
fi

echo "[setup_rust] Verifying..."
cargo --version
rustc --version
cargo clippy --version
rustfmt --version

echo "[setup_rust] Setup complete."
