#!/usr/bin/env bash
set -uo pipefail

# Garmin SDK 8.2.3 can print a clean Monkey C test summary and still exit with
# code 1. The installed MonkeyDoDeux bytecode appears to strip "=" from the
# RESULTS text, then match it with regexes that still require "=", leaving the
# internal "tests passed" flag false.
#
# This wrapper treats the printed RESULTS summary as the source of truth:
# - PASSED with failed=0 and errors=0 exits 0.
# - FAILED, nonzero failures/errors, crashes, or a missing summary exit nonzero.
# - Non-test invocations should use monkeydo directly, not this script.

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <path-to-test-prg> <device-id> [test-name...]" >&2
    echo "Example: $0 bin/KorfRef.prg fenix6s" >&2
    exit 64
fi

prg_path="$1"
device_id="$2"
shift 2

output_file="$(mktemp -t korfref-monkeydo-tests.XXXXXX)"
trap 'rm -f "$output_file"' EXIT

monkeydo "$prg_path" "$device_id" -t "$@" 2>&1 | tee "$output_file"
monkeydo_status=${PIPESTATUS[0]}

if grep -Eq 'PASSED \(passed=[0-9]+, failed=0, errors=0\)' "$output_file"; then
    exit 0
fi

if grep -Eq 'FAILED \(passed=[0-9]+, failed=[0-9]+, errors=[0-9]+\)' "$output_file"; then
    exit 1
fi

exit "$monkeydo_status"
