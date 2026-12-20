#!/usr/bin/env bash
set -euo pipefail

# 1. Prompt: Press Enter to disable Docker on boot, or any other key to cancel
printf "Press [ENTER] to disable Docker on startup (or any other key to cancel): "
IFS= read -rsn1 key
echo ""

if [[ -n "$key" ]]; then
    echo "Cancelled."
    exit 0
fi

# 2. Set up sudo if not running as root
SUDO=""
if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
    else
        echo "Error: Not running as root and 'sudo' is not installed." >&2
        exit 1
    fi
fi

# 3. Disable Docker on startup based on your distro's init system
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
    # Ubuntu, Debian, Mint, Pop!_OS, Arch, Manjaro, Fedora, RHEL, Rocky, Alma, openSUSE
    echo "Disabling Docker services via systemd..."
    $SUDO systemctl disable --now docker.service docker.socket containerd.service 2>/dev/null || true

    # Also disable Docker Desktop if installed for the current user
    if systemctl --user is-enabled --quiet docker-desktop.service 2>/dev/null; then
        systemctl --user disable --now docker-desktop.service 2>/dev/null || true
    fi

elif command -v rc-update >/dev/null 2>&1; then
    # Alpine Linux, Gentoo, Artix (OpenRC)
    echo "Disabling Docker service via OpenRC..."
    $SUDO rc-service docker stop 2>/dev/null || true
    $SUDO rc-update del docker default 2>/dev/null || true

elif command -v sv >/dev/null 2>&1 && [ -d /var/service ]; then
    # Void Linux, Artix (runit)
    echo "Disabling Docker service via runit..."
    $SUDO sv down docker 2>/dev/null || true
    $SUDO rm -f /var/service/docker 2>/dev/null || true

elif command -v update-rc.d >/dev/null 2>&1; then
    # Devuan / SysVinit Debian derivatives
    echo "Disabling Docker service via SysVinit..."
    $SUDO service docker stop 2>/dev/null || true
    $SUDO update-rc.d docker disable 2>/dev/null || true

else
    echo "Error: Could not detect a supported init system (systemd, OpenRC, runit, or SysVinit)." >&2
    exit 1
fi

echo "Done! Docker will not start when your laptop boots, saving your RAM."
