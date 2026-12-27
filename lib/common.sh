#!/usr/bin/env bash
# OpenPen :: shared helpers

if [[ -z "${NO_COLOR:-}" ]] && [[ -t 1 ]]; then
    C_RED=$'\033[1;31m'; C_GREEN=$'\033[1;32m'; C_YELLOW=$'\033[1;33m'
    C_CYAN=$'\033[1;36m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
    C_RESET=$'\033[0m'
else
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_CYAN=''; C_BOLD=''; C_DIM=''; C_RESET=''
fi

OPENPEN_LOG_DIR="${OPENPEN_HOME}/logs"
mkdir -p "$OPENPEN_LOG_DIR" 2>/dev/null || true
OPENPEN_LOG_FILE="${OPENPEN_LOG_DIR}/session.log"

openpen_log() {
    local event="$1"
    local detail="${2:-}"
    printf '%s | %s | %s | %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$event" "${USER:-unknown}" "$detail" \
        >> "$OPENPEN_LOG_FILE" 2>/dev/null || true
}

msg()      { printf '%s\n' "$*"; }
ok()       { printf '%s[+]%s %s\n' "${C_GREEN}" "${C_RESET}" "$*"; }
warn()     { printf '%s[!]%s %s\n' "${C_YELLOW}" "${C_RESET}" "$*"; }
err()      { printf '%s[-]%s %s\n' "${C_RED}" "${C_RESET}" "$*"; }
section()  { printf '\n%s═══ %s ═══%s\n' "${C_CYAN}${C_BOLD}" "$*" "${C_RESET}"; }
hint()     { printf '%s    hint: %s%s\n' "${C_DIM}" "$*" "${C_RESET}"; }

pause() {
    printf '\n%sPress Enter to continue...%s' "${C_DIM}" "${C_RESET}"
    read -r _ || true
}

confirm() {
    local prompt="$1"
    local ans=""
    printf '%s [y/N]: ' "$prompt"
    read -r ans || ans=""
    [[ "$ans" =~ ^[Yy]$ ]]
}

require_cmd() {
    local cmd="$1"
    local pkg="${2:-$1}"
    if command -v "$cmd" >/dev/null 2>&1; then
        return 0
    fi
    err "Required command not found: ${cmd}"
    if [[ -n "${PREFIX:-}" ]] && command -v pkg >/dev/null 2>&1; then
        hint "Termux: pkg install -y ${pkg}"
    elif command -v apt-get >/dev/null 2>&1; then
        hint "Debian/Ubuntu: sudo apt install -y ${pkg}"
    fi
    return 1
}

have_cmd() { command -v "$1" >/dev/null 2>&1; }

# Detect the available package manager: pkg (Termux), apt, dnf, pacman, zypper.
pkg_manager() {
    if [[ -n "${PREFIX:-}" ]] && have_cmd pkg; then echo pkg
    elif have_cmd apt-get; then echo apt
    elif have_cmd dnf; then echo dnf
    elif have_cmd pacman; then echo pacman
    elif have_cmd zypper; then echo zypper
    else echo unknown
    fi
}

is_termux() {
    [[ -n "${PREFIX:-}" && "${PREFIX}" == *com.termux* ]] || \
    [[ -n "${PREFIX:-}" && -d "${PREFIX}/etc/apt" && -x "${PREFIX}/bin/pkg" ]]
}

is_root() { [[ "$(id -u 2>/dev/null || echo 1)" -eq 0 ]]; }

# Check whether a host/IP is loopback or RFC1918 private.
# Usage: is_private_target "host_or_ip"; returns 0 when local/private.
is_private_target() {
    local target="$1"
    python3 - "$target" <<'PY' 2>/dev/null
import ipaddress, re, sys
t = sys.argv[1].strip().lower()
if t in ("localhost", "127.0.0.1", "::1", "0.0.0.0"):
    sys.exit(0)
if t.endswith((".local", ".localhost", ".test", ".internal", ".lan")):
    sys.exit(0)
try:
    ip = ipaddress.ip_address(t)
    sys.exit(0 if (ip.is_private or ip.is_loopback or ip.is_link_local) else 1)
except ValueError:
    # Resolve hostname and require every address to be private/loopback.
    import socket
    try:
        infos = socket.getaddrinfo(t, None)
    except OSError:
        sys.exit(1)
    addrs = {i[4][0] for i in infos}
    if not addrs:
        sys.exit(1)
    for a in addrs:
        ip = ipaddress.ip_address(a)
        if not (ip.is_private or ip.is_loopback or ip.is_link_local):
            sys.exit(1)
    sys.exit(0)
PY
}

# Confirm a target is authorized, adding an extra warning for public hosts.
check_target_authorization() {
    local target="$1"
    if [[ -z "$target" ]]; then
        err "No target specified."
        return 1
    fi
    if ! is_private_target "$target"; then
        warn "TARGET IS PUBLIC / NOT ON A PRIVATE RANGE: ${target}"
        warn "Only continue if you own this system or hold written authorization."
        if ! confirm "I confirm explicit written permission for ${target}"; then
            err "Aborted."
            return 1
        fi
        openpen_log "EXTERNAL TARGET CONFIRMED" "${target}"
    fi
    return 0
}

# Print a numbered select prompt with a default value.
prompt_default() {
    local label="$1" default="$2" out_var="$3"
    local val=""
    printf '%s [%s]: ' "$label" "$default"
    read -r val || val=""
    if [[ -z "$val" ]]; then val="$default"; fi
    printf -v "$out_var" '%s' "$val"
}

# Validate an integer within [min, max].
valid_int() {
    [[ "$1" =~ ^[0-9]+$ ]] && (( $1 >= $2 && $1 <= $3 ))
}
