#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# iDroid browser kit entrypoint — derived from upstream docker/entrypoint.sh
# (github.com/tiann/iDroid). Kit modifications, GPL-3.0-or-later:
#   - Dynamic Island: passes `--dynamic-island always` (IDROID_ISLAND) to ikernel
#     and runs `fwprep job -island-fill yes` so SpringBoard draws the idle pill.
#     Both are auto-detected: an older image without support still boots.
#   - Low-latency web viewer: passes --quality/--max-width (IDROID_WEB_QUALITY /
#     IDROID_WEB_MAX_WIDTH) to the patched web-panel.py, which drops queued
#     frames and always encodes the newest one.
set -euo pipefail

DATA="${IDROID_DATA:-/data}"
DEVICE="${IDROID_DEVICE:-iPhone14,7}"
FW_DIR="$DATA/firmware"
ROOT_DIR="$DATA/root"
PANEL_PORT="${IDROID_PANEL_PORT:-27042}"
WEB_PORT="${IDROID_WEB_PORT:-8080}"
REFRESH="${IDROID_REFRESH:-60}"

mkdir -p "$FW_DIR"

if [ ! -f "$ROOT_DIR/.system-volume" ] || [ ! -f "$ROOT_DIR/private/var/.data-volume" ]; then
  echo "[idroid] rootfs not initialized in $ROOT_DIR (device=$DEVICE)"
  LOCAL_IPSW="$(find "$FW_DIR" -maxdepth 1 -name '*.ipsw' | head -n 1 || true)"
  KEEP_FLAG=()
  if [ "${IDROID_KEEP_FIRMWARE:-0}" = "1" ]; then
    KEEP_FLAG=(-keep)
  fi
  if [ -n "$LOCAL_IPSW" ]; then
    echo "[idroid] installing from local IPSW: $LOCAL_IPSW"
    fwprep install -local-ipsw -firmware "$FW_DIR" -root "$ROOT_DIR" -ikernel /usr/local/bin/ikernel -device "$DEVICE" "${KEEP_FLAG[@]}" < "$LOCAL_IPSW"
  else
    python3 /opt/idroid/docker/fetch-firmware.py --device "$DEVICE" --out "$FW_DIR"
    echo "[idroid] preparing iOS rootfs with fwprep install..."
    fwprep install -firmware "$FW_DIR" -root "$ROOT_DIR" -ikernel /usr/local/bin/ikernel -device "$DEVICE" "${KEEP_FLAG[@]}"
  fi
fi

# Dynamic Island idle pill (SBAlwaysRenderSystemApertureFillOnGPU in SpringBoard),
# required by `--dynamic-island always`. Skipped on images whose fwprep predates it.
if [ "${IDROID_ISLAND_FILL:-1}" = "1" ] \
   && [ -d "$ROOT_DIR/System" ] \
   && grep -a -q -e 'island-fill' /usr/local/bin/fwprep 2>/dev/null; then
  echo "[idroid] Dynamic Island: enabling the idle pill (fwprep job -island-fill yes)"
  fwprep job -root "$ROOT_DIR" -island-fill yes >/dev/null 2>&1 || \
    echo "[idroid] island-fill failed; booting anyway" >&2
fi

# Install optional guest components if mounted under /opt/idroid/guest
REFRESH_JOBS=0
if [ -f /opt/idroid/guest/idroid-dns ]; then
  mkdir -p "$ROOT_DIR/usr/libexec"
  cp -f /opt/idroid/guest/idroid-dns "$ROOT_DIR/usr/libexec/idroid-dns"
  chmod 755 "$ROOT_DIR/usr/libexec/idroid-dns"
  REFRESH_JOBS=1
fi

if [ -f /opt/idroid/guest/idroid-installd ]; then
  mkdir -p "$ROOT_DIR/usr/libexec"
  cp -f /opt/idroid/guest/idroid-installd "$ROOT_DIR/usr/libexec/idroid-installd"
  chmod 755 "$ROOT_DIR/usr/libexec/idroid-installd"
  REFRESH_JOBS=1
fi

if [ -f /opt/idroid/guest/iDroidAudio.driver/iDroidAudio ] && [ -f /opt/idroid/guest/iDroidAudio.driver/Info.plist ]; then
  HAL_DIR="$ROOT_DIR/Library/Audio/Plug-Ins/HAL/iDroidAudio.driver"
  mkdir -p "$HAL_DIR"
  cp -f /opt/idroid/guest/iDroidAudio.driver/iDroidAudio "$HAL_DIR/iDroidAudio"
  cp -f /opt/idroid/guest/iDroidAudio.driver/Info.plist "$HAL_DIR/Info.plist"
  chmod 755 "$HAL_DIR/iDroidAudio"
  chmod 644 "$HAL_DIR/Info.plist"
fi

if [ "$REFRESH_JOBS" = "1" ]; then
  fwprep job -root "$ROOT_DIR" >/dev/null || true
fi

if [ "$WEB_PORT" != "0" ]; then
  # The patched viewer accepts --quality/--max-width; the stock one does not.
  WEB_ARGS=()
  if grep -a -q -e 'max-width' /opt/idroid/docker/web-panel.py 2>/dev/null; then
    WEB_ARGS=(--quality "${IDROID_WEB_QUALITY:-82}" --max-width "${IDROID_WEB_MAX_WIDTH:-720}")
  fi
  python3 /opt/idroid/docker/web-panel.py \
    --panel-host 127.0.0.1 \
    --panel-port "$PANEL_PORT" \
    --listen-host 0.0.0.0 \
    --listen-port "$WEB_PORT" \
    "${WEB_ARGS[@]}" &
fi

# Dynamic Island: `--dynamic-island always` shows iOS's own island in place of the
# notch. Auto-detected: an image whose ikernel predates the flag boots without it.
ISLAND_ARGS=""
if [ "${IDROID_ISLAND:-always}" != "off" ]; then
  if grep -a -q -e '--dynamic-island' /usr/local/bin/ikernel 2>/dev/null; then
    ISLAND_ARGS="--dynamic-island ${IDROID_ISLAND:-always}"
    echo "[idroid] Dynamic Island: ${IDROID_ISLAND:-always}"
  else
    echo "[idroid] this image's ikernel has no --dynamic-island yet; update with 'docker compose pull' for the island" >&2
  fi
fi

if [ "$#" -gt 0 ]; then
  # shellcheck disable=SC2086
  exec ikernel --root "$ROOT_DIR" --panel-port "$PANEL_PORT" --refresh "$REFRESH" ${ISLAND_ARGS} "$@"
fi

# shellcheck disable=SC2086
exec ikernel --root "$ROOT_DIR" --panel-port "$PANEL_PORT" --refresh "$REFRESH" ${ISLAND_ARGS} ${IDROID_ARGS:-} /sbin/launchd
