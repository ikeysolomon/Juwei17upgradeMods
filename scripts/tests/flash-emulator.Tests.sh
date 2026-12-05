#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
rom=$'ets Jun  8 2016 00:22:57\nboot:0x12 (SPI_FAST_FLASH_BOOT)\nentry 0x40080600\n'
signature='MSG: OnStepX, application starting'

assert_start() {
  local expected=$1 name=$2 expected_error=$3 log=$4 actual output
  if output=$(printf '%s' "$log" | awk -f "$script_dir/check-emulator-start.awk" 2>&1); then
    actual=0
  else
    actual=$?
  fi
  if [ "$actual" -ne "$expected" ] || [[ "$output" != *"$expected_error"* ]]; then
    printf 'FAIL: %s (expected exit %s and "%s", got exit %s: %s)\n' \
      "$name" "$expected" "$expected_error" "$actual" "$output" >&2
    exit 1
  fi
}

assert_start 0 'application marker after ROM entry' '' "$rom$signature"
assert_start 0 'blank lines before application marker' '' "$rom"$'\n \t\n'"$signature"
assert_start 1 'reset banner as first output' 'The chip reset' "$rom"$'\nets Jun  8 2016 00:22:57\n'
assert_start 1 'reset followed by a later application marker' 'The chip reset' "$rom"$'ets Jun  8 2016 00:22:57\n'"$signature"
assert_start 1 'unrelated output followed by application marker' 'Expected the OnStepX' "$rom"$'Guru Meditation Error\n'"$signature"
assert_start 1 'no application output' 'No OnStepX' "$rom"$'\n \t\n'
assert_start 1 'marker only before ROM entry' 'No OnStepX' "$signature"$'\n'"$rom"
assert_start 1 'missing ROM entry' 'No OnStepX' "$signature"

echo 'PASS: emulator startup signature regression tests.'
