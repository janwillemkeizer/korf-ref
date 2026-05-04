# Agent Instructions

## Regression Tests

- Only run the regression tests when the user explicitly asks for them.
- When regression tests are requested, first rebuild the unit-test PRG with `monkeyc -d fenix6s -f monkey.jungle -o bin/KorfRef-test.prg -y .developer_key.der -t`, then run `scripts/run-regression-tests.sh bin/KorfRef-test.prg fenix6s`.
- Do not run regression tests against the normal app build `bin/KorfRef.prg`; it is not compiled with unit tests.
- Use `scripts/run-regression-tests.sh` instead of calling `monkeydo -t` directly. The wrapper corrects a Garmin SDK runner bug where a clean `PASSED` summary can still exit with code 1, while preserving real test failures.

## Garmin Connect IQ Quirks

- `System.getTimer()` rolls over. Garmin documents rollover around 25 days after reboot and periodically after that, so real watches can return negative millisecond values while the simulator still returns positive values. Never use `> 0` as a sentinel for an active timer, deadline, or suppression state. Track active state with a separate boolean, then store the timer value separately.
- Pause/extra-time timer visibility must be state-driven, not timestamp-sign-driven. The app should show the secondary timer when the match has started, the main clock is not running, the explicit timer state is active, and either there is remaining period time or the period has expired at `0:00`.
- When the main clock reaches `0:00`, the secondary timer intentionally starts and acts as extra game time. Do not clear it in the expiry path, and do not run the paused-running movement alert during expired extra time.
- The simulator is not enough for button behavior. Physical watches may deliver both raw key events and `BehaviorDelegate` callbacks for the same button press, and the order can differ from the simulator. START/STOP handling must avoid double toggles between raw release and `onSelect()`.
- `START/STOP` is exposed through `BehaviorDelegate.onSelect()` on Fenix-class devices, while raw key handlers may also see `KEY_START` or `KEY_ENTER`. Test both delegate-only and raw-key-plus-select paths when changing clock controls.
- Hardware button holds can be intercepted by the system on some buttons. DOWN and BACK/LAP hold actions were unreliable because they opened system screens, so quick score correction uses double press plus undo history instead.
- Do not reintroduce LIGHT-button app logic unless there is a proven device path. On the physical watch it did not trigger the intended app action reliably, so undo/correction should not depend on it.
- A normal app build is `bin/KorfRef.prg`. A test build is `bin/KorfRef-test.prg` and must be compiled with `-t`. Deploy only the normal app PRG to the watch.
- When a bug appears only on the watch, add a focused regression that models the device-specific condition instead of relying on screenshots or simulator behavior. The pause timer rollover regression is the reference example.
