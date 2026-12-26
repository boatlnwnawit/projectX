#!/usr/bin/env bash
# iDroid browser kit — auto-installer for Linux arm64 hosts
# Usage: chmod +x install-linux.sh && ./install-linux.sh
# Requires: arm64 CPU, Linux kernel 5.13+, Docker, 8GB+ RAM, ~40GB free disk
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
ok()   { echo -e "${GREEN}[OK]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
fail() { echo -e "${RED}[X]${NC} $1"; exit 1; }

echo "=== iDroid browser kit — Linux arm64 installer ==="
echo "iOS in a browser, with the Dynamic Island on and a low-latency viewer."
echo

# 1. Architecture check
ARCH="$(uname -m)"
if [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
  ok "CPU architecture: $ARCH (arm64) — supported"
else
  fail "CPU architecture is '$ARCH', but iDroid needs real arm64/aarch64.
It runs unmodified iOS natively (no CPU emulation), so x86_64 cannot run it.
Use an arm64 Linux machine, or a Mac with Apple Silicon (use install-mac.sh),
or run iDroid as the Android app on a supported phone."
fi

# 2. Kernel version check
KVER="$(uname -r | grep -oE '^[0-9]+\.[0-9]+' | head -1)"
KMAJ="${KVER%%.*}"; KMIN="${KVER##*.}"
if [[ "$KMAJ" -gt 5 || ( "$KMAJ" -eq 5 && "$KMIN" -ge 13 ) ]]; then
  ok "Linux kernel: $(uname -r) (>= 5.13 required)"
else
  warn "Linux kernel $(uname -r) is below 5.13 — iDroid officially requires 5.13+
on Docker hosts. It may fail; upstream also allows 5.10/4.19 only under
specific conditions (see README / KNOWN-ISSUES.md)."
fi

# 3. Docker check
if command -v docker >/dev/null 2>&1; then
  ok "Docker found: $(docker --version)"
  docker info >/dev/null 2>&1 || fail "Docker is installed but the daemon is not reachable. Start it first (sudo systemctl start docker)."
else
  fail "Docker is not installed. Install it first: https://docs.docker.com/engine/install/"
fi

# 4. Memory check (>= 8 GB recommended; warns below)
MEM_GB="$(awk '/MemTotal/ {printf "%.1f", $2/1048576}' /proc/meminfo)"
if awk "BEGIN{exit !($MEM_GB >= 8)}"; then
  ok "RAM: ${MEM_GB} GB (>= 8 GB)"
else
  warn "RAM: ${MEM_GB} GB — upstream requires at least 8 GB available to Docker
(4 GB is experimental on Android phones). Expect crashes or a failed first boot."
fi

# 5. Free disk check (~40 GB needed; firmware alone is ~11 GB)
AVAIL_GB="$(df -BG --output=avail -k / | tail -1 | tr -dc '0-9')"
if [[ "$AVAIL_GB" -ge 40 ]]; then
  ok "Free disk: ${AVAIL_GB} GB (>= 40 GB)"
else
  warn "Free disk: ${AVAIL_GB} GB — the first run downloads ~11 GB of iOS firmware
and iDroid needs ~40 GB total. Free up space before continuing."
fi

# 6. Smoother-on-slow-hosts presets (kit's low-latency viewer)
echo
echo "=== Smoothness presets (kit's low-latency viewer) ==="
echo "  1) crisp   — 720px stream, JPEG 82 (strong host)"
echo "  2) smooth  — 640px stream, JPEG 70 (default; good on most machines)"
echo "  3) fastest — 480px stream, JPEG 55 (weakest hosts / remote viewing)"
read -r -p "Choose [1/2/3, default 2]: " PRESET
case "${PRESET:-2}" in
  1) WEB_QUALITY=82; WEB_MAX_WIDTH=720 ;;
  2) WEB_QUALITY=70; WEB_MAX_WIDTH=640 ;;
  3) WEB_QUALITY=55; WEB_MAX_WIDTH=480 ;;
  *) WEB_QUALITY=70; WEB_MAX_WIDTH=640 ;;
esac
ok "Preset applied: quality=${WEB_QUALITY}, max-width=${WEB_MAX_WIDTH}px"
echo "(change anytime: IDROID_WEB_QUALITY=.. IDROID_WEB_MAX_WIDTH=.. docker compose up -d)"

# 7. Dynamic Island choice
read -r -p "Dynamic Island: [1] always (default) [2] only with Live Activities [3] off: " ISLAND
case "${ISLAND:-1}" in
  1) IDROID_ISLAND=always ;;
  2) IDROID_ISLAND=activities ;;
  3) IDROID_ISLAND=off ;;
  *) IDROID_ISLAND=always ;;
esac
ok "Dynamic Island: ${IDROID_ISLAND}"

# 8. Pull and run
echo
echo "Pulling ghcr.io/tiann/idroid:latest (first boot downloads ~11 GB iOS"
echo "firmware from Apple and prepares the rootfs — be patient)."
docker compose pull idroid || docker pull ghcr.io/tiann/idroid:latest
echo
IDROID_ISLAND="$IDROID_ISLAND" \
IDROID_WEB_QUALITY="$WEB_QUALITY" \
IDROID_WEB_MAX_WIDTH="$WEB_MAX_WIDTH" \
docker compose up -d idroid
sleep 3
docker compose ps

URL="http://127.0.0.1:8080"
echo
ok "Started. Open ${URL} in your browser once the container finishes preparing."
echo "Follow the container log:   docker compose logs -f idroid"
echo "  (look for: [idroid] Dynamic Island: always  → island is enabled)"
echo "Stop:                       docker compose down"
echo "Firmware volume persists:   volume 'idroid-data' (reused on next runs)"
echo "Reboot iOS (fresh data):    docker compose down -v"
echo
if command -v xdg-open >/dev/null 2>&1; then
  ( sleep 2; xdg-open "$URL" ) >/dev/null 2>&1 || true
fi
