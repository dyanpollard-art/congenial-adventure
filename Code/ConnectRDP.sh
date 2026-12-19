#!/usr/bin/env bash
set -euo pipefail

TARGET_HOST="127.0.0.1"
RDP_USER="XLinuxApps"
RDP_PASS="123456"

# Helper to find the FreeRDP binary if installed
get_freerdp_bin() {
    if command -v xfreerdp3 >/dev/null 2>&1; then
        echo "xfreerdp3"
    elif command -v xfreerdp >/dev/null 2>&1; then
        echo "xfreerdp"
    else
        return 1
    fi
}

install_freerdp() {
    echo "FreeRDP not found. Detecting Linux distribution..."

    if [ ! -r /etc/os-release ]; then
        echo "Error: Cannot read /etc/os-release to detect distro." >&2
        exit 1
    fi

    . /etc/os-release
    local distro_id="${ID,,}"
    local distro_like="${ID_LIKE:-}"
    distro_like="${distro_like,,}"

    echo "Detected OS: ${PRETTY_NAME:-$distro_id}"

    local sudo_cmd=""
    if [ "${EUID:-$(id -u)}" -ne 0 ]; then
        if command -v sudo >/dev/null 2>&1; then
            sudo_cmd="sudo"
        else
            echo "Error: Not running as root and 'sudo' is not installed." >&2
            exit 1
        fi
    fi

    case " $distro_id $distro_like " in
        *" debian "*|*" ubuntu "*)
            $sudo_cmd apt-get update -qq
            local pkg=""
            for candidate in freerdp-x11 freerdp3-x11 freerdp2-x11; do
                if apt-cache show "$candidate" >/dev/null 2>&1; then
                    pkg="$candidate"
                    break
                fi
            done
            if [ -z "$pkg" ]; then
                echo "Error: No FreeRDP package found in APT repos." >&2
                exit 1
            fi
            DEBIAN_FRONTEND=noninteractive $sudo_cmd apt-get install -y "$pkg"
            ;;

        *" arch "*)
            $sudo_cmd pacman -Sy --noconfirm --needed freerdp
            ;;

        *" fedora "*)
            $sudo_cmd dnf install -y freerdp
            ;;

        *" rhel "*|*" centos "*|*" rocky "*|*" almalinux "*)
            local pkg_mgr="dnf"
            command -v dnf >/dev/null 2>&1 || pkg_mgr="yum"
            $sudo_cmd "$pkg_mgr" install -y epel-release || true
            $sudo_cmd "$pkg_mgr" install -y freerdp
            ;;

        *" suse "*|*" opensuse "*)
            $sudo_cmd zypper --non-interactive install freerdp
            ;;

        *" alpine "*)
            $sudo_cmd apk add --no-cache freerdp
            ;;

        *" void "*)
            $sudo_cmd xbps-install -Sy FreeRDP
            ;;

        *" gentoo "*)
            $sudo_cmd emerge --noreplace net-misc/freerdp
            ;;

        *)
            echo "Error: Unsupported distribution '$distro_id'." >&2
            exit 1
            ;;
    esac
}

# 1. Check if FreeRDP is already installed; if not, install it
if FREERDP_BIN=$(get_freerdp_bin); then
    echo "FreeRDP is already installed ($FREERDP_BIN)."
else
    install_freerdp
    if ! FREERDP_BIN=$(get_freerdp_bin); then
        echo "Error: Installation finished, but FreeRDP binary was not found in PATH." >&2
        exit 1
    fi
    echo "Successfully installed FreeRDP ($FREERDP_BIN)."
fi

# 2. Connect to 127.0.0.1 in fullscreen
echo "Connecting to $TARGET_HOST as $RDP_USER in fullscreen..."
exec "$FREERDP_BIN" \
    /v:"$TARGET_HOST" \
    /u:"$RDP_USER" \
    /p:"$RDP_PASS" \
    /f \
    /cert:tofu \
    +clipboard
