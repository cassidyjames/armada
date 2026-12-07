#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BOOTSTRAP="$ROOT/system_files/usr/libexec/armada/desktop-bootstrap"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

stub_bin="$TEST_ROOT/bin"
mkdir -p "$stub_bin"
printf '%s\n' '#!/usr/bin/env bash' 'exit 0' > "$stub_bin/device-env"
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'printf '\''%s\n'\'' "$*" >> "$INHIBIT_LOG"' > "$stub_bin/touchscreen-inhibit"
chmod +x "$stub_bin"/*

INHIBIT_LOG="$TEST_ROOT/inhibit.log"
: > "$INHIBIT_LOG"

run_bootstrap() {
    env \
        XDG_SESSION_TYPE="${1}" \
        ARMADA_SECONDARY_TOUCHSCREEN="${2}" \
        ARMADA_DEVICE_ENV="$stub_bin/device-env" \
        ARMADA_TOUCHSCREEN_INHIBIT="$stub_bin/touchscreen-inhibit" \
        INHIBIT_LOG="$INHIBIT_LOG" \
        "$BOOTSTRAP"
}

run_bootstrap wayland ''
[[ ! -s "$INHIBIT_LOG" ]] || { echo 'single-screen device touched a touchscreen' >&2; exit 1; }

run_bootstrap x11 bottom_touchscreen
[[ ! -s "$INHIBIT_LOG" ]] || { echo 'non-Wayland session touched a touchscreen' >&2; exit 1; }

run_bootstrap wayland bottom_touchscreen
[[ "$(<"$INHIBIT_LOG")" == 'bottom_touchscreen 0' ]] || {
    printf 'secondary touchscreen not re-enabled: %q\n' "$(<"$INHIBIT_LOG")" >&2
    exit 1
}

bash -n "$BOOTSTRAP"

printf 'Desktop bootstrap tests passed\n'
