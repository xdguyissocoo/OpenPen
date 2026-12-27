#!/bin/sh
# OpenPen installer — Termux / Android & real Linux PCs (apt, dnf, pacman, zypper)
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi

set -u

INSTALL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NO_PROMPT=0
[[ "${1:-}" == "--no-prompt" ]] && NO_PROMPT=1

RED=$'\033[1;31m'; GREEN=$'\033[1;32m'; YELLOW=$'\033[1;33m'
CYAN=$'\033[1;36m'; DIM=$'\033[2m'; RESET=$'\033[0m'
[[ -n "${NO_COLOR:-}" ]] && RED='' GREEN='' YELLOW='' CYAN='' DIM='' RESET=''

printf '%s\n' "${CYAN}╔════════════════════════════════════════════════════════════╗${RESET}"
printf '%s\n' "${CYAN}║           OpenPen v1.2.0 :: Termux / Linux Installer       ║${RESET}"
printf '%s\n' "${CYAN}╚════════════════════════════════════════════════════════════╝${RESET}"
printf '%s\n' "${RED}USE WITH YOUR OWN DEVICE ONLY — OR WITH EXPLICIT PERMISSION.${RESET}"
printf '\n'

detect_pm() {
    if [[ -n "${PREFIX:-}" ]] && command -v pkg >/dev/null 2>&1; then echo pkg
    elif command -v apt-get >/dev/null 2>&1; then echo apt
    elif command -v dnf >/dev/null 2>&1; then echo dnf
    elif command -v pacman >/dev/null 2>&1; then echo pacman
    elif command -v zypper >/dev/null 2>&1; then echo zypper
    else echo unknown
    fi
}

PM="$(detect_pm)"
SUDO=""
IS_TERMUX=0
if [[ "$PM" == "pkg" ]]; then
    IS_TERMUX=1
    BIN_DIR="${PREFIX}/bin"
elif [[ "$(id -u)" -ne 0 ]]; then
    if command -v sudo >/dev/null 2>&1; then SUDO="sudo"; fi
fi

echo "[*] Detected package manager: ${PM}"
if [[ "$IS_TERMUX" -eq 0 && -z "$SUDO" && "$(id -u)" -ne 0 ]]; then
    echo "[*] No sudo/root: installing to user-local directory."
fi

# Install scope on real Linux: system-wide (/usr/local/bin) vs user-local (~/.local/bin).
if [[ "$IS_TERMUX" -eq 0 && "$NO_PROMPT" -eq 0 ]]; then
    printf 'Install scope: [u] user-local (recommended, no root) or [s] system-wide (/usr/local/bin): '
    read -r scope || scope="u"
    if [[ "$scope" == "s" && "$(id -u)" -eq 0 ]]; then
        BIN_DIR="/usr/local/bin"
    elif [[ "$scope" == "s" && -n "$SUDO" ]]; then
        BIN_DIR="/usr/local/bin"
    else
        BIN_DIR="${HOME}/.local/bin"
    fi
elif [[ "$IS_TERMUX" -eq 0 ]]; then
    BIN_DIR="${HOME}/.local/bin"
fi

# 1. Core packages
core_install() {
    case "$PM" in
        pkg)    pkg update -y >/dev/null 2>&1 || true; pkg install -y git python3 curl || true; pkg install -y figlet || echo "[!] figlet unavailable; built-in ASCII logo will be used." ;;
        apt)    $SUDO apt-get update -y && $SUDO apt-get install -y git python3 curl figlet ;;
        dnf)    $SUDO dnf install -y git python3 curl figlet ;;
        pacman) $SUDO pacman -S --noconfirm git python3 curl figlet ;;
        zypper) $SUDO zypper install -y git python3 curl figlet ;;
        *)      echo "[!] Unknown package manager; ensure git, python3 and curl are installed." ;;
    esac
}
echo "[*] Installing core packages..."
core_install

# 2. Permissions
chmod +x "${INSTALL_DIR}/openpen" "${INSTALL_DIR}/install.sh"
chmod +x "${INSTALL_DIR}/lib/"*.sh "${INSTALL_DIR}/tools/"*.py 2>/dev/null || true

# 3. Starter wordlists & logs
mkdir -p "${INSTALL_DIR}/wordlists" "${INSTALL_DIR}/logs"
touch "${INSTALL_DIR}/logs/.gitkeep"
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
mkdir -p "$BIN_DIR" 2>/dev/null || $SUDO mkdir -p "$BIN_DIR"
if [[ -w "$BIN_DIR" ]]; then
    rm -f "${BIN_DIR}/openpen"
    ln -s "${INSTALL_DIR}/openpen" "${BIN_DIR}/openpen"
else
    $SUDO rm -f "${BIN_DIR}/openpen"
    $SUDO ln -s "${INSTALL_DIR}/openpen" "${BIN_DIR}/openpen"
fi
echo "[+] Launcher linked: ${BIN_DIR}/openpen -> ${INSTALL_DIR}/openpen"

if [[ "$BIN_DIR" == "${HOME}/.local/bin" ]]; then
    printf '%s' "$PATH" | grep -q "${HOME}/.local/bin" || {
        echo "[!] Add ~/.local/bin to PATH in ~/.bashrc:"
        echo '    export PATH="$HOME/.local/bin:$PATH"'
    }
fi

# 5. Optional external security tools
if [[ "$NO_PROMPT" -eq 0 ]]; then
    printf '\n%sOptional tools (nmap, aircrack-ng, hashcat, john, hydra, dnsutils)...%s\n' "${YELLOW}" "${RESET}"
    printf '  [f] Install recommended toolset  [m] Minimal (built-in Python)  [s] Skip: '
    read -r choice || choice="m"
    if [[ "$choice" == "f" || "$choice" == "F" ]]; then
        pkgs=()
        case "$PM" in
            pkg)
                pkg install -y root-repo || echo "[!] Could not enable root-repo."
                pkgs=(nmap aircrack-ng hydra john dnsutils whois apache2-utils)
                ;;
            apt)    $SUDO apt-get update -y; pkgs=(nmap aircrack-ng hashcat john hydra apache2-utils dnsutils whois wrk) ;;
            dnf)    pkgs=(nmap aircrack-ng hashcat john hydra httpd-tools bind-utils whois wrk) ;;
            pacman) pkgs=(nmap aircrack-ng hashcat john hydra apache bind dnsutils wrk) ;;
            zypper) $SUDO zypper refresh; pkgs=(nmap aircrack-ng hashcat john hydra apache2-utils bind-utils whois wrk) ;;
        esac
        for p in "${pkgs[@]}"; do
            echo "[*] Installing ${p}..."
            case "$PM" in
                pkg)    pkg install -y "$p" ;;
                apt)    $SUDO apt-get install -y "$p" ;;
                dnf)    $SUDO dnf install -y "$p" ;;
                pacman) $SUDO pacman -S --noconfirm "$p" ;;
                zypper) $SUDO zypper install -y "$p" ;;
            esac || echo "[!] ${p} unavailable on this system; built-in fallback will be used."
        done
    fi
fi

printf '\n%s[+] OpenPen installed!%s\n' "${GREEN}" "${RESET}"
printf '  Launch : %sopenpen%s\n' "${CYAN}" "${RESET}"
printf '  Update : %sopenpen update%s   (or: cd %s && git pull)\n' "${CYAN}" "${RESET}" "${INSTALL_DIR}"
printf '  Themes : %sOPENPEN_THEME=matrix openpen%s  (cyber / matrix / crimson)\n\n' "${CYAN}" "${RESET}"
printf '%s  REMINDER: Use only on your own device/lab or with explicit written permission.%s\n' "${RED}" "${RESET}"
