#!/usr/bin/env bash
# Flashes the three firmware images into an emulated ESP32 with the README's esptool command,
# then boots the emulated flash. Usage: flash-emulator.sh IMAGE_DIR
# Needs QEMU (Espressif's qemu-system-xtensa) and PYTHON with the esptool version pinned in the README.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
image_dir=$(cd "$1" && pwd)
qemu=${QEMU:?Set QEMU to Espressif qemu-system-xtensa}
python=${PYTHON:-python3}
port=${QEMU_PORT:-5555}
work=$(mktemp -d)
qemu_pid=
cleanup() {
  if [ -n "$qemu_pid" ]; then
    kill "$qemu_pid" 2> /dev/null || true
    wait "$qemu_pid" 2> /dev/null || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

cp "$image_dir"/OnStepX.ino.bin "$image_dir"/OnStepX.ino.bootloader.bin "$image_dir"/OnStepX.ino.partitions.bin "$work"/
cd "$work"
curl --fail --silent --show-error --location --retry 3 --retry-delay 5 \
  --output boot_app0.bin \
  https://raw.githubusercontent.com/espressif/arduino-esp32/2.0.17/tools/partitions/boot_app0.bin
echo "f94c5d786a7a8fab06ac5d10e33bf37711a6697636dc037559ea19cc410a17f0  boot_app0.bin" | sha256sum -c -

# Blank 4 MB flash, then start the emulated ESP32 in serial download mode (GPIO0 strapped low).
head -c 4194304 /dev/zero | tr '\0' '\377' > flash.bin
"$qemu" -nographic -machine esp32 -m 4M -drive file=flash.bin,if=mtd,format=raw \
  -global driver=esp32.gpio,property=strap_mode,value=0x0f \
  -serial "tcp:127.0.0.1:$port,server,nowait" -monitor none > qemu-download.log 2>&1 &
qemu_pid=$!

# Wait for the emulator's serial socket instead of relying on a fixed startup delay.
ready=0
for _ in $(seq 1 40); do
  if "$python" -c "import socket; s=socket.create_connection(('127.0.0.1', int('$port')), 0.25); s.close()" 2> /dev/null; then
    ready=1
    break
  fi
  if ! kill -0 "$qemu_pid" 2> /dev/null; then
    echo "QEMU exited while starting the serial download server" >&2
    cat qemu-download.log >&2
    exit 1
  fi
  sleep 0.25
done
if [ "$ready" -ne 1 ]; then
  echo "Timed out waiting for the QEMU serial download server" >&2
  cat qemu-download.log >&2
  exit 1
fi

# The README command, with the port replaced by the emulator's socket.
"$python" -m esptool --chip esp32 --port "socket://127.0.0.1:$port" --baud 115200 \
  --before default_reset --after hard_reset write_flash -z \
  --flash_mode dio --flash_freq 80m --flash_size 4MB \
  0x1000 OnStepX.ino.bootloader.bin \
  0x8000 OnStepX.ino.partitions.bin \
  0xe000 boot_app0.bin \
  0x10000 OnStepX.ino.bin | tee esptool.log
verified=$(grep -c "Hash of data verified" esptool.log || true)
if [ "$verified" -ne 4 ]; then
  echo "Expected 4 verified regions, got $verified" >&2
  exit 1
fi
kill "$qemu_pid"
wait "$qemu_pid" 2> /dev/null || true
qemu_pid=

# Boot normally from the flash esptool wrote.
boot_status=0
timeout 20 "$qemu" -nographic -machine esp32 -m 4M -drive file=flash.bin,if=mtd,format=raw \
  -serial file:boot.log -monitor none > /dev/null 2>&1 || boot_status=$?
if [ "$boot_status" -ne 0 ] && [ "$boot_status" -ne 124 ]; then
  echo "QEMU failed while booting the flashed firmware (exit $boot_status)" >&2
  exit 1
fi
tr -d '\r' < boot.log > boot.txt
head -n 30 boot.txt
if ! grep -q "boot:0x12 (SPI_FAST_FLASH_BOOT)" boot.txt || ! grep -q "^entry 0x" boot.txt; then
  echo "The ROM did not load the bootloader from flash" >&2
  exit 1
fi
if grep -Eq "invalid header|No bootable app|Failed to verify|image at 0x10000 has invalid" boot.txt; then
  echo "The bootloader rejected the flashed partition table or application" >&2
  exit 1
fi
# The Arduino bootloader is silent; require the application's own setup-entry marker.
awk -f "$script_dir/check-emulator-start.awk" boot.txt
echo "PASS: the README esptool command wrote and verified all four regions, and the emulated ESP32 entered OnStepX setup."
