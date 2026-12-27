#!/bin/sh
# OpenPen installer — Termux & Debian/Ubuntu Linux
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi

set -u

INSTALL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RED=$'\033[1;31m'; GREEN=$'\033[1;32m'; YELLOW=$'\033[1;33m'
CYAN=$'\033[1;36m'; RESET=$'\033[0m'
[[ -n "${NO_COLOR:-}" ]] && RED='' GREEN='' YELLOW='' CYAN='' RESET=''

printf '%s\n' "${CYAN}╔════════════════════════════════════════════════════════════╗${RESET}"
printf '%s\n' "${CYAN}║              OpenPen :: Termux / Linux Installer           ║${RESET}"
printf '%s\n' "${CYAN}╚════════════════════════════════════════════════════════════╝${RESET}"
printf '%s\n' "${RED}USE WITH YOUR OWN DEVICE ONLY — OR WITH EXPLICIT PERMISSION.${RESET}"
printf '\n'

# 1. Core packages
if command -v pkg >/dev/null 2>&1 && [[ -n "${PREFIX:-}" ]]; then
    echo "[*] Termux detected. Installing core packages..."
    pkg update -y || echo "[!] pkg update failed; continuing."
    pkg install -y git python3 curl || echo "[!] Some core installs failed."
    pkg install -y figlet || echo "[!] figlet unavailable; built-in ASCII logo will be used."
    BIN_DIR="${PREFIX}/bin"
elif command -v apt-get >/dev/null 2>&1; then
    echo "[*] Debian/Ubuntu detected. Installing core packages..."
    if [[ "$(id -u)" -eq 0 ]]; then
        apt-get update -y && apt-get install -y git python3 curl figlet
    else
        sudo apt-get update -y && sudo apt-get install -y git python3 curl figlet
    fi
    BIN_DIR="${HOME}/.local/bin"
else
    echo "[!] Unknown package manager. Make sure git, python3 and curl are installed."
    BIN_DIR="${HOME}/.local/bin"
fi

# 2. Permissions
chmod +x "${INSTALL_DIR}/openpen" "${INSTALL_DIR}/install.sh"
chmod +x "${INSTALL_DIR}/lib/"*.sh "${INSTALL_DIR}/tools/"*.py 2>/dev/null || true

# 3. Default starter wordlists
mkdir -p "${INSTALL_DIR}/wordlists" "${INSTALL_DIR}/logs"
if [[ ! -f "${INSTALL_DIR}/wordlists/common.txt" ]]; then
    cat > "${INSTALL_DIR}/wordlists/common.txt" <<'EOF'
password
123456
12345678
qwerty
admin
admin123
letmein
welcome
password123
iloveyou
root
toor
test
test123
1234
12345
123456789
abc123
monkey
dragon
sunshine
princess
football
baseball
shadow
master
passw0rd
P@ssw0rd
EOF
fi
if [[ ! -f "${INSTALL_DIR}/wordlists/users.txt" ]]; then
    cat > "${INSTALL_DIR}/wordlists/users.txt" <<'EOF'
admin
root
user
test
guest
EOF
fi

# 4. Launcher symlink
mkdir -p "$BIN_DIR"
if [[ -L "${BIN_DIR}/openpen" || -e "${BIN_DIR}/openpen" ]]; then
    rm -f "${BIN_DIR}/openpen"
fi
ln -s "${INSTALL_DIR}/openpen" "${BIN_DIR}/openpen"
echo "[+] Launcher linked: ${BIN_DIR}/openpen -> ${INSTALL_DIR}/openpen"

# 5. Optional security toolset
printf '\n%sOptional external tools (nmap, aircrack-ng, hydra, john, hashcat, dnsutils)...%s\n' "${YELLOW}" "${RESET}"
printf '  [f] Install recommended toolset  [m] Minimal (Python fallbacks)  [s] Skip: '
read -r choice || choice="m"
case "$choice" in
    f|F)
        if command -v pkg >/dev/null 2>&1 && [[ -n "${PREFIX:-}" ]]; then
            pkg install -y root-repo || echo "[!] Could not enable root-repo."
            for p in nmap aircrack-ng hydra john dnsutils whois apache2-utils; do
                pkg install -y "$p" || echo "[!] ${p} unavailable on this device."
            done
        elif command -v apt-get >/dev/null 2>&1; then
            SUDO=""; [[ "$(id -u)" -ne 0 ]] && SUDO="sudo"
            $SUDO apt-get install -y nmap aircrack-ng hashcat john hydra apache2-utils dnsutils whois
        fi
        ;;
    *) echo "[*] Skipping optional tools." ;;
esac

printf '\n%s[+] OpenPen installed!%s\n' "${GREEN}" "${RESET}"
printf '  Run: %sopenpen%s\n' "${CYAN}" "${RESET}"
printf '  Update later: %sgit pull%s\n\n' "${CYAN}" "${RESET}"
printf '%s  REMINDER: Use only on your own device/lab or with explicit written permission.%s\n' "${RED}" "${RESET}"
