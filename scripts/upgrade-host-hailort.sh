#!/usr/bin/env bash
# Upgrade host HailoRT runtime and Hailo-10H PCIe driver/firmware.
# Usage: sudo ./scripts/upgrade-host-hailort.sh <dir-with-debs> [version]
# Stops the Frigate container first. Reboot afterwards to load the new firmware.
set -euo pipefail

DIR="${1:?usage: $0 <dir-with-debs> [version]}"
VER="${2:-5.5.0}"
DRIVER="$DIR/hailort-pcie-driver_${VER}_all.deb"
RUNTIME="$DIR/hailort_${VER}_arm64.deb"

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo." >&2; exit 1; }
for f in "$DRIVER" "$RUNTIME"; do
  [ -f "$f" ] || { echo "Missing $f" >&2; exit 1; }
done
[ "$(dpkg-deb -f "$DRIVER" Package)" = "h10-hailort-pcie-driver" ] \
  || { echo "$DRIVER is not h10-hailort-pcie-driver" >&2; exit 1; }

if docker ps --format '{{.Names}}' | grep -qx frigate; then
  echo "== Stopping Frigate"
  docker stop frigate
fi

if [ -n "${FRIGATE_CONFIG_DIR:-}" ] && [ -d "$FRIGATE_CONFIG_DIR" ]; then
  BK="$FRIGATE_CONFIG_DIR/backup-$(date +%Y%m%d-%H%M)"
  echo "== Backing up Frigate config and database to $BK"
  mkdir -p "$BK"
  cp -a "$FRIGATE_CONFIG_DIR"/config.yaml "$FRIGATE_CONFIG_DIR"/config.yml "$FRIGATE_CONFIG_DIR"/frigate.db* "$BK"/ 2>/dev/null || true
fi

echo "== Installing $DRIVER and $RUNTIME"
apt-get install -y "$DRIVER" "$RUNTIME"

echo "== Result"
dpkg -l h10-hailort-pcie-driver hailort | awk '/^ii/{print $2, $3}'
dkms status | grep -i hailo || true
echo
echo "Done. Reboot now (sudo reboot) to load the ${VER} firmware."
