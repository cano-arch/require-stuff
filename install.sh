#!/bin/bash

set -e

# --- Colors ---
red='\033[0;31m'
green='\033[0;32m'
yellow='\033[0;33m'
blue='\033[0;34m'
plain='\033[0m'

# --- Must be root ---
[[ $EUID -ne 0 ]] && echo -e "${red}Fatal error:${plain} run as root." && exit 1

# --- Detect OS ---
if [[ -f /etc/os-release ]]; then
    source /etc/os-release
    release=$ID
else
    echo -e "${red}Cannot detect OS.${plain}"
    exit 1
fi
echo -e "Detected OS: ${green}${release}${plain}"

# --- Detect Architecture ---
arch() {
    case "$(uname -m)" in
    x86_64 | amd64) echo 'amd64' ;;
    aarch64 | arm64) echo 'arm64' ;;
    armv7*) echo 'armv7' ;;
    *) echo -e "${red}Unsupported CPU architecture.${plain}" && exit 1 ;;
    esac
}
ARCH=$(arch)
echo -e "Architecture: ${green}${ARCH}${plain}"

# --- Install base packages ---
echo -e "${blue}Installing base packages...${plain}"
case "$release" in
ubuntu | debian | armbian)
    apt-get update -y && apt-get install -y curl wget tar tzdata
    ;;
alpine)
    apk add --no-cache curl wget tar tzdata
    ;;
centos | rocky | almalinux)
    yum install -y curl wget tar tzdata
    ;;
*)
    apt-get update -y && apt-get install -y curl wget tar tzdata
    ;;
esac

# --- Get latest version ---
echo -e "${blue}Fetching latest x-ui version...${plain}"
TAG_VERSION=$(curl -s https://api.github.com/repos/MHSanaei/3x-ui/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')
if [[ -z "$TAG_VERSION" ]]; then
    echo -e "${red}Failed to fetch version info.${plain}"
    exit 1
fi
echo -e "Latest version: ${green}${TAG_VERSION}${plain}"

# --- Download x-ui ---
cd /usr/local
wget -O x-ui-linux-${ARCH}.tar.gz https://github.com/MHSanaei/3x-ui/releases/download/${TAG_VERSION}/x-ui-linux-${ARCH}.tar.gz

# --- Extract and setup ---
tar -xzf x-ui-linux-${ARCH}.tar.gz
rm -f x-ui-linux-${ARCH}.tar.gz
cd x-ui
chmod +x x-ui x-ui.sh bin/xray-linux-${ARCH}

# --- Install CLI helper ---
wget -O /usr/bin/x-ui https://raw.githubusercontent.com/MHSanaei/3x-ui/main/x-ui.sh
chmod +x /usr/bin/x-ui

# --- Generate random credentials ---
rand() {
    LC_ALL=C tr -dc 'a-zA-Z0-9' </dev/urandom | fold -w "$1" | head -n 1
}
USER=$(rand 8)
PASS=$(rand 10)
PORT=$(shuf -i 1024-62000 -n 1)
PATHNAME=$(rand 12)

# --- Configure x-ui ---
/usr/local/x-ui/x-ui setting -username "$USER" -password "$PASS" -port "$PORT" -webBasePath "$PATHNAME"

# --- Start service manually ---
echo -e "${blue}Starting x-ui...${plain}"
nohup /usr/local/x-ui/x-ui &>/usr/local/x-ui/x-ui.log &

sleep 2

# --- Get server IP ---
SERVER_IP=$(curl -s https://api.ipify.org || echo "localhost")

# --- Show access info ---
echo -e "###############################################"
echo -e "${green}x-ui ${TAG_VERSION} installed successfully!${plain}"
echo -e "Username: ${yellow}${USER}${plain}"
echo -e "Password: ${yellow}${PASS}${plain}"
echo -e "Port: ${yellow}${PORT}${plain}"
echo -e "Path: ${yellow}/${PATHNAME}${plain}"
echo -e "Access URL: ${green}http://${SERVER_IP}:${PORT}/${PATHNAME}${plain}"
echo -e "###############################################"

# --- Keep container alive (if running in Docker) ---
tail -f /usr/local/x-ui/x-ui.log
