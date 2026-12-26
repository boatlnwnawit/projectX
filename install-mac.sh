#!/usr/bin/env bash
# iDroid browser kit — auto-installer for Apple Silicon Macs
# Usage: chmod +x install-mac.sh && ./install-mac.sh
# Requires: Apple Silicon (M1/M2/M3/M4), Docker Desktop / OrbStack / Colima,
#           >= 8 GB RAM allocated to the Docker VM, ~40 GB free disk
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
ok()   { echo -e "${GREEN}[OK]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
fail() { echo -e "${RED}[X]${NC} $1"; exit 1; }

echo "=== iDroid browser kit — Apple Silicon Mac installer ==="
echo "iOS in a browser, with the Dynamic Island on and a low-latency viewer."
echo

# 1. Architecture check
ARCH="$(uname -m)"
if [[ "$ARCH" == "arm64" ]]; then
  ok "CPU architecture: $ARCH (Apple Silicon) — supported"
else
  fail "This Mac is Intel (x86_64). iDroid runs unmodified iOS natively on arm64
only (no CPU emulation). Use a Mac with Apple Silicon (M1/M2/M3/M4)."
fi

# 2. Docker runtime check (Docker Desktop / OrbStack / Colima)
if command -v docker >/dev/null 2>&1; then
  ok "Docker CLI found: $(docker --version)"
else
  fail "Docker is not installed. Install ONE of:
  - OrbStack (lightest): https://orbstack.dev
  - Docker Desktop:     https://www.docker.com/products/docker-desktop/
  - Colima (brew install colima && colima start)"
fi
docker info >/dev/null 2>&1 || fail "Docker daemon not reachable — start Docker Desktop / OrbStack / Colima first."

# 3. Memory allocated to the Docker VM (>= 8 GB)
if command -v colima >/dev/null 2>&1 && colima status 2>/dev/null | grep -q running; then
  COLIMA_MEM="$(colima list 2>/dev/null | awk 'NR==2 {print $3}' | tr -dc '0-9')"
  [[ -n "${COLIMA_MEM:-}" ]] && awk "BEGIN{exit !($COLIMA_MEM >= 8)}" \
    && ok "Colima VM memory: ${COLIMA_MEM} GB" \
    || warn "Colima VM memory looks below 8 GB — recreate with: colima start --memory 8"
fi
if [[ -x "/Applications/Docker.app" ]]; then
  ok "Docker Desktop detected — check Settings > Resources: allocate >= 8 GB RAM to the VM"
fi

# 4. Free disk (~40 GB)
AVAIL_GB="$(df -BG / | tail -1 | awk '{print $4}' | tr -dc '0-9')"
if [[ "$AVAIL_GB" -ge 40 ]]; then
  ok "Free disk: ${AVAIL_GB} GB (>= 40 GB)"
else
  warn "Free disk: ${AVAIL_GB} GB — first run downloads ~11 GB firmware; ~40 GB needed total."
fi

# 5. Smoother-on-slow-hosts presets (kit's low-latency viewer)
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

# 6. Dynamic Island choice
read -r -p "Dynamic Island: [1] always (default) [2] only with Live Activities [3] off: " ISLAND
case "${ISLAND:-1}" in
  1) IDROID_ISLAND=always ;;
  2) IDROID_ISLAND=activities ;;
  3) IDROID_ISLAND=off ;;
  *) IDROID_ISLAND=always ;;
esac
ok "Dynamic Island: ${IDROID_ISLAND}"

# 7. Pull and run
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
( sleep 2; open "$URL" ) >/dev/null 2>&1 || true
