#!/bin/bash
#
# 06_verify_opencode_inference.sh
#
# Headless verification that the built development image can run OpenCode and
# reach the inference engines — without an interactive shell.
#
# Usage:
#   ./06_verify_opencode_inference.sh [--connectivity-only]
#
# Environment overrides:
#   IMAGE_TAG        (default: development-level04-project-stubs:1.0.0)
#   NETWORK_NAME     (default: development-network; pass SKIP to use no network)
#   MODEL            (default: ryzen9-5090/inkling-2-mini — provider/model from
#                     the committed opencode.config.template.jsonc)
#   PROMPT           (default: "Reply with exactly: hello from the dev container")
#   TIMEOUT          (default: 180 — seconds for the headless opencode run)
#   CONNECTIVITY_URL (default: http://inference-server:8000/v1/models — the
#                     5090 engine as hardcoded in the committed template)
#
# Pass-throughs (forwarded from the caller's environment when set — never
# hardcoded): SPARK01_IP, SPARK02_IP, OPENCODE_SPARK01_API_KEY,
#             OPENCODE_SPARK02_API_KEY, OPENCODE_RYZEN9_API_KEY.
#
# The script is secret-free: it never prints secret values, and never writes
# anything outside the repo. Exit code 0 = PASS, 1 = FAIL.
#
set -uo pipefail

CONNECTIVITY_ONLY=0
for arg in "$@"; do
    case "$arg" in
        --connectivity-only) CONNECTIVITY_ONLY=1 ;;
        -h|--help) sed -n '2,32p' "$0"; exit 0 ;;
        *) echo "[06_verify] ERROR: unknown argument: $arg" >&2; exit 2 ;;
    esac
done

IMAGE_TAG="${IMAGE_TAG:-development-level04-project-stubs:1.0.0}"
NETWORK_NAME="${NETWORK_NAME:-development-network}"
MODEL="${MODEL:-ryzen9-5090/inkling-2-mini}"
PROMPT="${PROMPT:-Reply with exactly: hello from the dev container}"
TIMEOUT="${TIMEOUT:-180}"
CONNECTIVITY_URL="${CONNECTIVITY_URL:-http://inference-server:8000/v1/models}"

# Build the -e pass-through list for vars that are actually set. Also pass
# the script's own config vars.
declare -a run_env=(-e "MODEL=$MODEL" -e "PROMPT=$PROMPT" -e "TIMEOUT=$TIMEOUT" -e "CONNECTIVITY_URL=$CONNECTIVITY_URL")
for var in SPARK01_IP SPARK02_IP OPENCODE_SPARK01_API_KEY OPENCODE_SPARK02_API_KEY OPENCODE_RYZEN9_API_KEY; do
    if [ -n "${!var:-}" ]; then
        run_env+=(-e "$var")
    fi
done

# Join the network when it exists (or was explicitly disabled).
declare -a network_args=()
if [ "$NETWORK_NAME" != "SKIP" ] && docker network inspect "$NETWORK_NAME" >/dev/null 2>&1; then
    network_args=(--network "$NETWORK_NAME")
    echo "[06_verify] Joining network: $NETWORK_NAME"
else
    echo "[06_verify] Network $NETWORK_NAME not found (or disabled) — using default bridge."
fi

if [ "$CONNECTIVITY_ONLY" -eq 1 ]; then
    MODE="connectivity"
    inner='
        /usr/local/bin/ensure_inference_hosts.sh --quiet || true
        echo "=== curl $CONNECTIVITY_URL ==="
        if [ -n "${OPENCODE_RYZEN9_API_KEY:-}" ]; then
            curl -s -m 30 -H "Authorization: Bearer $OPENCODE_RYZEN9_API_KEY" -w "\nHTTP_STATUS=%{http_code}\n" "$CONNECTIVITY_URL"
        else
            curl -s -m 30 -w "\nHTTP_STATUS=%{http_code}\n" "$CONNECTIVITY_URL"
        fi
    '
    echo "[06_verify] Connectivity-only mode against $CONNECTIVITY_URL"
    output=$(docker run --rm --entrypoint bash "${network_args[@]}" "${run_env[@]}" "$IMAGE_TAG" -c "$inner")
    rc=$?
    echo "$output"
else
    MODE="headless opencode run"
    inner='
        set -e
        export PATH="$HOME/.opencode/bin:$HOME/.cargo/bin:$PATH"
        /usr/local/bin/ensure_inference_hosts.sh --quiet || true
        echo "=== opencode --version ==="
        opencode --version
        echo "=== installing config ==="
        /home/developer/opencode-config/setup_opencode_config.sh
        echo "=== opencode run --model $MODEL ==="
        timeout "$TIMEOUT" opencode run --model "$MODEL" "$PROMPT"
    '
    echo "[06_verify] Headless mode: model=$MODEL timeout=${TIMEOUT}s"
    output=$(docker run --rm --entrypoint bash "${network_args[@]}" "${run_env[@]}" "$IMAGE_TAG" -c "$inner")
    rc=$?
    echo "$output"
fi

echo "------------------------------------------------------------------"
if [ "$rc" -eq 0 ] && [ -n "$output" ]; then
    echo "[06_verify] PASS ($MODE)"
    exit 0
fi
echo "[06_verify] FAIL ($MODE) — exit=$rc"
echo "[06_verify] Note: OPENCODE_*_API_KEY must be set in the caller's"
echo "[06_verify]       environment for the real inference calls to work."
exit 1
