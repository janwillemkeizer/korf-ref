#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-fenix6s}"
ARTIFACT_DIR="${GUI_TEST_ARTIFACT_DIR:-$ROOT_DIR/gui-test-artifacts}"
DEVICE_DIR="${CONNECTIQ_DEVICE_DIR:-$HOME/Library/Application Support/Garmin/ConnectIQ/Devices/$DEVICE}"
SIMULATOR_JSON="$DEVICE_DIR/simulator.json"
DEVICE_IMAGE="$DEVICE_DIR/$DEVICE.png"
PRG="$ARTIFACT_DIR/KorfRef-gui.prg"
CONSOLE_LOG="$ARTIFACT_DIR/simulator-console.log"
WINDOW_X=40
WINDOW_Y=40
LAUNCHER_PID=""

fail() {
    echo "GUI TEST FAILED: $*" >&2
    echo "Artifacts: $ARTIFACT_DIR" >&2
    exit 1
}

need_command() {
    command -v "$1" >/dev/null 2>&1 || fail "required command not found: $1"
}

cleanup() {
    if [[ -n "$LAUNCHER_PID" ]]; then
        kill "$LAUNCHER_PID" >/dev/null 2>&1 || true
    fi

    if pgrep -x simulator >/dev/null 2>&1; then
        osascript -e 'tell application "System Events" to tell process "simulator" to click menu item "Kill App" of menu "File" of menu bar item "File" of menu bar 1' >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT

need_command jq
need_command magick
need_command monkeyc
need_command monkeydo
need_command openssl
need_command osascript
need_command realpath
need_command swift

[[ "$(uname -s)" == "Darwin" ]] || fail "the Connect IQ GUI harness currently requires macOS"
[[ -f "$SIMULATOR_JSON" ]] || fail "device simulator metadata not found: $SIMULATOR_JSON"
[[ -f "$DEVICE_IMAGE" ]] || fail "device image not found: $DEVICE_IMAGE"

if [[ "$(osascript -e 'tell application "System Events" to UI elements enabled' 2>/dev/null)" != "true" ]]; then
    fail "Accessibility access is required for the terminal running this script"
fi

mkdir -p "$ARTIFACT_DIR"
rm -f "$ARTIFACT_DIR"/*.png "$CONSOLE_LOG"

SDK_BIN="$(dirname "$(realpath "$(command -v monkeyc)")")"
CONNECTIQ="${CONNECTIQ:-$SDK_BIN/connectiq}"
[[ -x "$CONNECTIQ" ]] || fail "Connect IQ simulator launcher not found: $CONNECTIQ"

if pgrep -x simulator >/dev/null 2>&1; then
    pkill -x simulator >/dev/null 2>&1 || true
    for _ in $(seq 1 20); do
        pgrep -x simulator >/dev/null 2>&1 || break
        sleep 0.2
    done
fi
"$CONNECTIQ"

for _ in $(seq 1 30); do
    if osascript -e 'tell application "System Events" to tell process "simulator" to exists window 1' 2>/dev/null | grep -q true; then
        break
    fi
    sleep 0.5
done
if ! osascript -e 'tell application "System Events" to tell process "simulator" to exists window 1' 2>/dev/null | grep -q true; then
    fail "Connect IQ simulator window did not start"
fi

KEY_DER="$ARTIFACT_DIR/developer-key.der"
KEY_PEM="$ARTIFACT_DIR/developer-key.pem"
openssl genrsa -out "$KEY_PEM" 4096 >/dev/null 2>&1
openssl pkcs8 -topk8 -inform PEM -outform DER -in "$KEY_PEM" -out "$KEY_DER" -nocrypt
monkeyc -d "$DEVICE" -f "$ROOT_DIR/monkey-e2e.jungle" -o "$PRG" -y "$KEY_DER"

osascript -e 'tell application "System Events" to tell process "simulator" to click menu item "Kill App" of menu "File" of menu bar item "File" of menu bar 1' >/dev/null 2>&1 || true
monkeydo "$PRG" "$DEVICE" >"$CONSOLE_LOG" 2>&1 &
LAUNCHER_PID=$!

IMAGE_WIDTH="$(sips -g pixelWidth "$DEVICE_IMAGE" 2>/dev/null | awk '/pixelWidth/ {print $2}')"
IMAGE_HEIGHT="$(sips -g pixelHeight "$DEVICE_IMAGE" 2>/dev/null | awk '/pixelHeight/ {print $2}')"
for _ in $(seq 1 30); do
    current_width="$(osascript -e 'tell application "System Events" to tell process "simulator" to get item 1 of size of window 1' 2>/dev/null || true)"
    if [[ "$current_width" == "$IMAGE_WIDTH" ]]; then
        break
    fi
    sleep 0.5
done
sleep 1

osascript <<APPLESCRIPT >/dev/null
tell application "System Events"
    tell process "simulator"
        set frontmost to true
        set position of window 1 to {$WINDOW_X, $WINDOW_Y}
    end tell
end tell
APPLESCRIPT
sleep 0.5

WINDOW_GEOMETRY="$(osascript <<'APPLESCRIPT'
tell application "System Events"
    tell process "simulator"
        set p to position of window 1
        set s to size of window 1
        return (item 1 of p as text) & "," & (item 2 of p as text) & "," & (item 1 of s as text) & "," & (item 2 of s as text)
    end tell
end tell
APPLESCRIPT
)"
IFS=, read -r ACTUAL_X ACTUAL_Y WINDOW_WIDTH WINDOW_HEIGHT <<<"$WINDOW_GEOMETRY"

[[ "$WINDOW_WIDTH" -eq "$IMAGE_WIDTH" ]] || fail "unexpected simulator window width: $WINDOW_WIDTH (device image: $IMAGE_WIDTH)"

# The native title bar and bottom status bar are equal height in the simulator.
CHROME_HEIGHT=$((WINDOW_HEIGHT - IMAGE_HEIGHT))
TITLE_HEIGHT=$((CHROME_HEIGHT / 2))
DISPLAY_X="$(jq -r '.display.location.x' "$SIMULATOR_JSON")"
DISPLAY_Y="$(jq -r '.display.location.y' "$SIMULATOR_JSON")"
DISPLAY_WIDTH="$(jq -r '.display.location.width' "$SIMULATOR_JSON")"
DISPLAY_HEIGHT="$(jq -r '.display.location.height' "$SIMULATOR_JSON")"

refresh_window_position() {
    local position
    position="$(osascript <<APPLESCRIPT
tell application "System Events"
    tell process "simulator"
        set frontmost to true
        set position of window 1 to {$WINDOW_X, $WINDOW_Y}
        set p to position of window 1
        return (item 1 of p as text) & "," & (item 2 of p as text)
    end tell
end tell
APPLESCRIPT
)"
    IFS=, read -r ACTUAL_X ACTUAL_Y <<<"$position"
}

capture_display() {
    local name="$1"
    refresh_window_position
    local window_capture="$ARTIFACT_DIR/$name-window.png"
    "$ROOT_DIR/scripts/gui-capture.swift" "$window_capture"
    local captured_width
    captured_width="$(sips -g pixelWidth "$window_capture" 2>/dev/null | awk '/pixelWidth/ {print $2}')"
    local scale=$((captured_width / WINDOW_WIDTH))
    (( scale > 0 )) || fail "invalid simulator capture scale"
    local crop_x=$((DISPLAY_X * scale))
    local crop_y=$(( (TITLE_HEIGHT + DISPLAY_Y) * scale ))
    local crop_width=$((DISPLAY_WIDTH * scale))
    local crop_height=$((DISPLAY_HEIGHT * scale))
    magick "$window_capture" -crop "${crop_width}x${crop_height}+${crop_x}+${crop_y}" +repage "$ARTIFACT_DIR/$name.png"
    rm -f "$window_capture"
    [[ -s "$ARTIFACT_DIR/$name.png" ]] || fail "screen capture failed; grant Screen Recording access"
}

press_button() {
    local id="$1"
    local hold_ms="${2:-120}"
    local settle_seconds="${3:-0.35}"
    local click_count="${4:-1}"
    local gap_ms="${5:-100}"
    local geometry
    geometry="$(jq -r --arg id "$id" '.keys[] | select(.id == $id and ((.isHold // false) == false)) | [.location.x, .location.y, .location.width, .location.height] | @csv' "$SIMULATOR_JSON" | head -1 | tr -d '"')"
    [[ -n "$geometry" ]] || fail "button not found in simulator metadata: $id"
    local bx by bw bh
    IFS=, read -r bx by bw bh <<<"$geometry"
    refresh_window_position
    local screen_x=$((ACTUAL_X + bx + (bw / 2)))
    local screen_y=$((ACTUAL_Y + TITLE_HEIGHT + by + (bh / 2)))
    osascript -e 'tell application "System Events" to tell process "simulator" to set frontmost to true' >/dev/null
    sleep 0.1
    "$ROOT_DIR/scripts/gui-input.swift" "$screen_x" "$screen_y" "$hold_ms" "$click_count" "$gap_ms"
    sleep "$settle_seconds"
}

double_press_button() {
    local id="$1"
    press_button "$id" 120 0.35 2 250
}

assert_changed() {
    local before="$ARTIFACT_DIR/$1.png"
    local after="$ARTIFACT_DIR/$2.png"
    local minimum="${3:-100}"
    local changed
    changed="$(magick compare -metric AE "$before" "$after" null: 2>&1 || true)"
    changed="${changed%% *}"
    [[ "$changed" =~ ^[0-9]+$ ]] || fail "could not compare $before and $after"
    (( changed >= minimum )) || fail "$2 did not visibly change from $1 ($changed pixels; expected at least $minimum)"
    echo "PASS: $1 -> $2 changed $changed pixels"
}

assert_no_crash() {
    if grep -q "Encountered an app crash" "$CONSOLE_LOG" 2>/dev/null; then
        tail -40 "$CONSOLE_LOG" >&2
        fail "the app crashed in the simulator"
    fi
}

assert_text() {
    local image_name="$1"
    local expected="$2"
    local text_file="$ARTIFACT_DIR/$image_name.txt"
    "$ROOT_DIR/scripts/gui-ocr.swift" "$ARTIFACT_DIR/$image_name.png" >"$text_file"
    if ! grep -Fqi "$expected" "$text_file"; then
        echo "Recognized text in $image_name:" >&2
        cat "$text_file" >&2
        fail "$image_name does not contain expected text: $expected"
    fi
    echo "PASS: $image_name contains '$expected'"
}

restart_app() {
    if [[ -n "$LAUNCHER_PID" ]]; then
        kill "$LAUNCHER_PID" >/dev/null 2>&1 || true
        wait "$LAUNCHER_PID" >/dev/null 2>&1 || true
    fi
    osascript -e 'tell application "System Events" to tell process "simulator" to click menu item "Kill App" of menu "File" of menu bar item "File" of menu bar 1' >/dev/null 2>&1 || true
    monkeydo "$PRG" "$DEVICE" >"$CONSOLE_LOG" 2>&1 &
    LAUNCHER_PID=$!
    sleep 2
    osascript -e 'tell application "System Events" to tell process "simulator" to set frontmost to true' >/dev/null
    sleep 0.2
}

press_repeated() {
    local id="$1"
    local count="$2"
    for _ in $(seq 1 "$count"); do
        press_button "$id" 80 0.2
    done
}

open_main_menu() {
    press_button up 1500
}

select_main_item() {
    local index="$1"
    open_main_menu
    if (( index > 0 )); then
        press_repeated down "$index"
    fi
    press_button enter
}

select_submenu_item() {
    local main_index="$1"
    local sub_index="$2"
    select_main_item "$main_index"
    if (( sub_index > 0 )); then
        press_repeated down "$sub_index"
    fi
    press_button enter
}

echo "SCENARIO GUI-SCORE: scoreboard, correction, and undo"
capture_display score_initial
assert_text score_initial "0:06"
assert_text score_initial "TO 0-0 W 0-0"
press_button down
capture_display score_home
assert_text score_home "Doelpunt thuis"
press_button esc
capture_display score_away
assert_text score_away "Doelpunt"
assert_changed score_home score_away
double_press_button down
capture_display score_home_corrected
assert_text score_home_corrected "Doelpunt thuis -"
double_press_button esc
capture_display score_away_corrected
assert_text score_away_corrected "Doelpunt"
assert_changed score_home_corrected score_away_corrected
press_button down
capture_display score_before_undo
select_main_item 4
capture_display score_undo
assert_changed score_before_undo score_undo
assert_no_crash

echo "SCENARIO GUI-CLOCK: running, pause, resume, and reset"
restart_app
press_button enter
capture_display clock_running_1
sleep 1.1
capture_display clock_running_2
assert_changed clock_running_1 clock_running_2 20
press_button enter
capture_display clock_paused_1
sleep 1.1
capture_display clock_paused_2
assert_text clock_paused_1 "0:00"
assert_changed clock_paused_1 clock_paused_2 20
press_button enter
sleep 0.4
press_button enter 900
capture_display clock_reset
assert_text clock_reset "0:06"
assert_text clock_reset "TO 0-0 W 0-0"
assert_no_crash

echo "SCENARIO GUI-PERIODS: period expiry, next period, and match completion"
restart_app
press_button enter
sleep 6.8
capture_display period_one_expired
assert_text period_one_expired "0:00"
press_button enter 900
capture_display period_two_ready
assert_text period_two_ready "Periode 2 klaar"
assert_text period_two_ready "0:06"
press_button enter
sleep 6.8
capture_display period_two_expired
assert_text period_two_expired "0:00"
press_button enter 900
capture_display match_finished
assert_text match_finished "Wedstrijd"
assert_changed period_two_expired match_finished
assert_no_crash

echo "SCENARIO GUI-TIMEOUTS: timeout counters, limits, and corrections"
restart_app
select_submenu_item 1 2
capture_display timeout_home_zero
assert_text timeout_home_zero "al 0"
select_submenu_item 1 3
capture_display timeout_away_zero
assert_text timeout_away_zero "al 0"
select_submenu_item 1 0
capture_display timeout_home_one
assert_text timeout_home_one "TO 1-0 W 0-0"
select_submenu_item 1 0
capture_display timeout_home_two
assert_text timeout_home_two "TO 2-0 W 0-0"
select_submenu_item 1 0
capture_display timeout_home_max
assert_text timeout_home_max "Max TO thuis"
select_submenu_item 1 1
capture_display timeout_away_one
assert_text timeout_away_one "TO 2-1 W 0-0"
select_submenu_item 1 1
capture_display timeout_away_two
assert_text timeout_away_two "TO 2-2 W 0-0"
select_submenu_item 1 1
capture_display timeout_away_max
assert_text timeout_away_max "Max TO uit"
select_submenu_item 1 2
capture_display timeout_home_minus
assert_text timeout_home_minus "TO 1-2 W 0-0"
select_submenu_item 1 3
capture_display timeout_away_minus
assert_text timeout_away_minus "TO 1-1 W 0-0"
select_submenu_item 1 3
capture_display timeout_away_minus_twice
assert_text timeout_away_minus_twice "TO 1-0 W 0-0"
assert_no_crash

echo "SCENARIO GUI-SUBSTITUTIONS: substitution counters, limits, and corrections"
restart_app
select_submenu_item 2 2
capture_display substitutions_home_zero
assert_text substitutions_home_zero "al 0"
select_submenu_item 2 3
capture_display substitutions_away_zero
assert_text substitutions_away_zero "al 0"
for count in $(seq 1 8); do
    select_submenu_item 2 1
done
capture_display substitutions_away_eight
assert_text substitutions_away_eight "TO 0-0 W 0-8"
select_submenu_item 2 1
capture_display substitutions_away_max
assert_text substitutions_away_max "Max W uit"
select_submenu_item 2 3
capture_display substitutions_away_minus
assert_text substitutions_away_minus "TO 0-0 W 0-7"
for count in $(seq 1 8); do
    select_submenu_item 2 0
done
capture_display substitutions_home_eight
assert_text substitutions_home_eight "TO 0-0 W 8-7"
select_submenu_item 2 0
capture_display substitutions_home_max
assert_text substitutions_home_max "Max W thuis"
select_submenu_item 2 2
capture_display substitutions_home_minus
assert_text substitutions_home_minus "TO 0-0 W 7-7"
assert_no_crash

echo "SCENARIO GUI-PRESETS: presets"
restart_app
select_submenu_item 0 1
open_main_menu
capture_display preset_2x25
assert_text preset_2x25 "2 x 25 min"
press_button esc
select_submenu_item 0 2
open_main_menu
capture_display preset_4x10
assert_text preset_4x10 "4 x 10 min"
press_button esc
select_submenu_item 0 0
open_main_menu
capture_display preset_2x30
assert_text preset_2x30 "2 x 30 min"
press_button esc
assert_no_crash

echo "SCENARIO GUI-NEW-MATCH: new match and undo boundary"
restart_app
press_button down
select_submenu_item 1 0
select_main_item 5
capture_display new_match
assert_text new_match "TO 0-0 W 0-0"
select_main_item 4
capture_display new_match_undo
assert_text new_match_undo "Niets te herstellen"
assert_no_crash

echo "SCENARIO GUI-ACTIVITY: activity status, save, and discard"
restart_app
select_main_item 3
capture_display activity_status
assert_text activity_status "Status"
press_button enter
sleep 1.3
press_button enter
press_button enter 900
select_main_item 3
capture_display activity_recording_menu
assert_text activity_recording_menu "Opslaan"
press_button enter
capture_display activity_saved
assert_text activity_saved "Activiteit opgeslagen"
restart_app
press_button enter
press_button enter 900
select_main_item 3
press_button down
press_button enter
capture_display activity_discarded
assert_text activity_discarded "Activiteit gewist"
assert_no_crash

echo "SCENARIO GUI-MENU/GUI-EXIT: menu visibility and exit"
restart_app
open_main_menu
capture_display main_menu
assert_text main_menu "Instellingen"
assert_text main_menu "Time-outs"
press_button down
capture_display main_menu_scrolled
assert_text main_menu_scrolled "Wissels"
press_button esc
select_main_item 6
sleep 0.8
assert_no_crash

echo "Complete GUI regression test passed for $DEVICE"
echo "Artifacts: $ARTIFACT_DIR"
