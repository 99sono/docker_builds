#!/bin/bash
# ensure_inference_hosts.sh
#
# Ensures the spark01/spark02 hostnames exist in this container's /etc/hosts:
#
#   - DEFAULT (no env vars): both hostnames are added as dummy
#     127.0.0.1 entries so they exist in the container and the container can
#     be told the sparks are NOT reachable yet.
#   - PATCH PATH: when SPARK01_IP / SPARK02_IP are set in the environment
#     (typically via docker-compose.yml), the matching /etc/hosts lines are
#     rewritten to the real LAN IPs instead.
#
# Usage:
#   ensure_inference_hosts.sh                # ensure dummies (or patch from env)
#   SPARK01_IP=<real-spark01-ip> SPARK02_IP=<real-spark02-ip> \
#     ensure_inference_hosts.sh              # patch + rewrite /etc/hosts
#
# Called automatically from .bashrc at every login (see the tail of the
# developer's ~/.bashrc). It rewrites /etc/hosts via sudo — the developer user
# has NOPASSWD sudo in this image. It never prints secrets.
#
# NOTE (important): Docker regenerates /etc/hosts at container creation and
# replaces the image's baked /etc/hosts file, so this script MUST run at login
# (or startup) rather than being baked into the image's /etc/hosts. Do not use
# extra_hosts for the sparks — Docker appends extra_hosts entries AFTER the
# baked hosts lines and the resolver uses first-match, so they will be ignored.
# The runtime rewrite in this script is the reliable mechanism.

set -u

QUIET=0
for arg in "$@"; do
    case "$arg" in
        --quiet|-q) QUIET=1 ;;
        *) echo "[ensure_inference_hosts] ERROR: unknown argument: $arg" >&2; exit 2 ;;
    esac
done

HOSTS=/etc/hosts
SPARKS=("spark01" "spark02")

# Map hostname -> env var holding its real LAN IP.
env_var_for() {
    case "$1" in
        spark01) echo "SPARK01_IP" ;;
        spark02) echo "SPARK02_IP" ;;
        *) return 1 ;;
    esac
}

current_ips() {
    # Print "IP_FIELD" for the first line getent resolves, or empty.
    getent hosts "$1" 2>/dev/null | head -1 | cut -d' ' -f1
}

set_hosts_entry() {
    # $1 = hostname, $2 = IPv4 address (or "127.0.0.1" as dummy)
    local name="$1" ip="$2"
    local tmp
    tmp="$(mktemp /tmp/hosts.XXXXXX)" || {
        echo "[ensure_inference_hosts] ERROR: cannot create temp file" >&2
        return 1
    }
    # Drop any existing line that mentions the hostname as a name/host token,
    # then append the fresh entry.
    grep -vE "(^|[[:space:]])${name}([[:space:]]|$)" "$HOSTS" > "$tmp" 2>/dev/null || true
    echo "${ip} ${name}" >> "$tmp"
    if ! sudo -n cp "$tmp" "$HOSTS" 2>/dev/null; then
        rm -f "$tmp"
        sudo cp "$tmp" "$HOSTS" || {
            rm -f "$tmp"
            echo "[ensure_inference_hosts] ERROR: could not write $HOSTS for $name (sudo failed?)" >&2
            return 1
        }
    fi
    rm -f "$tmp"
    chmod 644 "$HOSTS" 2>/dev/null || sudo chmod 644 "$HOSTS" 2>/dev/null || true
    return 0
}

# --- 1. Patch from env vars, or ensure dummies ---
for name in "${SPARKS[@]}"; do
    var="$(env_var_for "$name")"
    ip="${!var:-}"
    if [ -n "$ip" ]; then
        # Patch: rewrite the hosts line to the real LAN IP.
        if set_hosts_entry "$name" "$ip"; then
            echo "[ensure_inference_hosts] $name -> $ip (from $var)"
        else
            echo "[ensure_inference_hosts] ERROR: failed to patch $name" >&2
        fi
    else
        # No IP configured: ensure the hostname exists as a dummy.
        if [ "$(current_ips "$name")" != "127.0.0.1" ]; then
            if set_hosts_entry "$name" "127.0.0.1"; then
                echo "[ensure_inference_hosts] $name -> 127.0.0.1 (dummy; set $var to patch)"
            fi
        fi
    fi
done

# --- 2. Check what still points at a dummy ---
still_dummy=()
for name in "${SPARKS[@]}"; do
    ip="$(current_ips "$name")"
    if [ "$ip" = "127.0.0.1" ]; then
        still_dummy+=("$name")
    fi
done

show_banner() {
    local w=78
    local inner=$((w-4))
    local border
    border="+$(printf '%.0s-' $(seq 1 $((w-2))))+"
    pad() { printf "| %-${inner}s|\n" "$1"; }
    echo ""
    echo "$border"
    pad "ERROR: inference servers unreachable - still dummy 127.0.0.1"
    pad ""
    pad "  ${still_dummy[*]} resolve to 127.0.0.1 (dummy hosts)."
    pad "  The container CANNOT talk to the spark inference servers"
    pad "  until the real LAN IPs are provided."
    pad ""
    pad "  Fix: export SPARK01_IP=<real-spark01-ip>"
    pad "        SPARK02_IP=<real-spark02-ip>"
    pad "        ensure_inference_hosts.sh"
    pad "  (or set SPARK01_IP/SPARK02_IP in docker-compose .env - they"
    pad "   are passed through to .bashrc at login and applied then)"
    echo "$border"
    echo ""
}

if [ "${#still_dummy[@]}" -gt 0 ]; then
    if [ "$QUIET" -eq 0 ]; then
        show_banner
    else
        echo "[ensure_inference_hosts] WARNING: ${still_dummy[*]} still dummy 127.0.0.1 (set SPARK01_IP/SPARK02_IP)" >&2
    fi
    exit 1
fi

exit 0
