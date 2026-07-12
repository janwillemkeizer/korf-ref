import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class KorfRefDelegate extends WatchUi.BehaviorDelegate {
    const HOLD_MS = 700;
    const DOUBLE_PRESS_MS = 900;
    const RAW_SUPPRESS_MS = 150;
    const START_SUPPRESS_MS = 2000;
    const RAW_BACK_KEYS = -1;

    private var _view as KorfRefView;
    private var _pressedKey as Lang.Number?;
    private var _pressedAtMs as Lang.Number;
    private var _lastScoreKey as Lang.Number?;
    private var _lastScoreAtMs as Lang.Number;
    private var _suppressRawKey as Lang.Number?;
    private var _suppressRawStartedAtMs as Lang.Number;
    private var _suppressDelegateScoreKey as Lang.Number?;
    private var _suppressDelegateScoreStartedAtMs as Lang.Number;
    private var _suppressSelectStartedAtMs as Lang.Number;
    private var _suppressSelectActive as Lang.Boolean;

    public function initialize(view as KorfRefView) {
        BehaviorDelegate.initialize();
        _view = view;
        _pressedKey = null;
        _pressedAtMs = 0;
        _lastScoreKey = null;
        _lastScoreAtMs = 0;
        _suppressRawKey = null;
        _suppressRawStartedAtMs = 0;
        _suppressDelegateScoreKey = null;
        _suppressDelegateScoreStartedAtMs = 0;
        _suppressSelectStartedAtMs = 0;
        _suppressSelectActive = false;
    }

    public function onMenu() as Lang.Boolean {
        clearLastScorePress();
        $.pushKorfRefMenu(_view);
        return true;
    }

    public function onBack() as Lang.Boolean {
        if (consumeSuppressedDelegateScoreKey(RAW_BACK_KEYS)) {
            return true;
        }

        handleAwayScorePress();
        suppressRawScoreKey(RAW_BACK_KEYS);
        return true;
    }

    public function onSelect() as Lang.Boolean {
        if (consumeSuppressedSelect()) {
            return true;
        }

        if ((_pressedKey != null) && isStartKey(_pressedKey as Lang.Number)) {
            return true;
        }

        handleStartAction();
        return true;
    }

    public function onPreviousPage() as Lang.Boolean {
        return true;
    }

    public function onNextPage() as Lang.Boolean {
        if (consumeSuppressedDelegateScoreKey(WatchUi.KEY_DOWN)) {
            return true;
        }

        handleHomeScorePress();
        suppressRawScoreKey(WatchUi.KEY_DOWN);
        return true;
    }

    public function onKeyPressed(evt as WatchUi.KeyEvent) as Lang.Boolean {
        return handleKeyPressed(evt.getKey());
    }

    public function onKeyReleased(evt as WatchUi.KeyEvent) as Lang.Boolean {
        return handleKeyReleased(evt.getKey());
    }

    public function onKeyPressedForTest(key as Lang.Number) as Lang.Boolean {
        return handleKeyPressed(key);
    }

    public function onKeyReleasedForTest(key as Lang.Number) as Lang.Boolean {
        return handleKeyReleased(key);
    }

    private function handleKeyPressed(key as Lang.Number) as Lang.Boolean {
        if ((key == WatchUi.KEY_DOWN) || isBackKey(key) || isStartKey(key)) {
            _pressedKey = key;
            _pressedAtMs = System.getTimer();
            return true;
        }

        return false;
    }

    private function handleKeyReleased(key as Lang.Number) as Lang.Boolean {
        if (consumeSuppressedRawScoreKey(key)) {
            _pressedKey = null;
            return true;
        }

        if ((_pressedKey != null) && (key == _pressedKey)) {
            var elapsedMs = System.getTimer() - _pressedAtMs;
            _pressedKey = null;

            if (elapsedMs >= HOLD_MS) {
                if (isStartKey(key)) {
                    _view.handlePeriodHold();
                    suppressSelect();
                    return true;
                }
            } else {
                if (key == WatchUi.KEY_DOWN) {
                    handleHomeScorePress();
                    suppressDelegateScoreKey(WatchUi.KEY_DOWN);
                    return true;
                } else if (isBackKey(key)) {
                    handleAwayScorePress();
                    suppressDelegateScoreKey(RAW_BACK_KEYS);
                    return true;
                } else if (isStartKey(key)) {
                    handleStartAction();
                    suppressSelect();
                    return true;
                }
            }
        }

        _pressedKey = null;

        if (isStartKey(key)) {
            handleStartAction();
            suppressSelect();
            return true;
        }

        return false;
    }

    public function onKey(evt as WatchUi.KeyEvent) as Lang.Boolean {
        var key = evt.getKey();

        if (!isHandledKey(key)) {
            return false;
        }

        var type = evt.getType();
        if (type == WatchUi.PRESS_TYPE_DOWN) {
            return onKeyPressed(evt);
        } else if (type == WatchUi.PRESS_TYPE_UP) {
            return onKeyReleased(evt);
        }

        if (consumeSuppressedRawScoreKey(key)) {
            return true;
        }

        if (isStartKey(key)) {
            handleStartAction();
            suppressSelect();
            return true;
        } else if (key == WatchUi.KEY_DOWN) {
            handleHomeScorePress();
            suppressDelegateScoreKey(WatchUi.KEY_DOWN);
            return true;
        } else if (isBackKey(key)) {
            handleAwayScorePress();
            suppressDelegateScoreKey(RAW_BACK_KEYS);
            return true;
        }

        return false;
    }

    private function isHandledKey(key as Lang.Number) as Lang.Boolean {
        return (key == WatchUi.KEY_DOWN) ||
               isBackKey(key) ||
               isStartKey(key);
    }

    private function isBackKey(key as Lang.Number) as Lang.Boolean {
        return (key == WatchUi.KEY_LAP) || (key == WatchUi.KEY_ESC);
    }

    private function isStartKey(key as Lang.Number) as Lang.Boolean {
        return (key == WatchUi.KEY_START) || (key == WatchUi.KEY_ENTER);
    }

    private function rememberScorePress(key as Lang.Number) as Void {
        _lastScoreKey = key;
        _lastScoreAtMs = System.getTimer();
    }

    private function handleHomeScorePress() as Void {
        handleScorePress(WatchUi.KEY_DOWN, $.TEAM_HOME);
    }

    private function handleAwayScorePress() as Void {
        handleScorePress(WatchUi.KEY_LAP, $.TEAM_AWAY);
    }

    private function handleScorePress(key as Lang.Number, team as Lang.Number) as Void {
        if (consumeScoreDoublePress(key)) {
            _view.undoLast();
            _view.subtractGoal(team);
            return;
        }

        _view.addGoal(team);
        rememberScorePress(key);
    }

    private function handleStartAction() as Void {
        clearLastScorePress();

        if (_view.consumeIgnoredStartRelease()) {
            _pressedKey = null;
            return;
        }

        var shouldReset = false;
        if ((_pressedKey != null) && isStartKey(_pressedKey as Lang.Number)) {
            shouldReset = (System.getTimer() - _pressedAtMs) >= HOLD_MS;
        }

        _pressedKey = null;

        if (shouldReset) {
            _view.handlePeriodHold();
        } else {
            _view.toggleRunning();
        }
    }

    private function consumeScoreDoublePress(key as Lang.Number) as Lang.Boolean {
        if ((_lastScoreKey != null) && (key == _lastScoreKey) && isWithinWindow(_lastScoreAtMs, DOUBLE_PRESS_MS)) {
            clearLastScorePress();
            return true;
        }

        return false;
    }

    private function clearLastScorePress() as Void {
        _lastScoreKey = null;
        _lastScoreAtMs = 0;
    }

    private function suppressRawScoreKey(key as Lang.Number) as Void {
        _suppressRawKey = key;
        _suppressRawStartedAtMs = System.getTimer();
    }

    private function consumeSuppressedRawScoreKey(key as Lang.Number) as Lang.Boolean {
        var matchesSuppressedKey = (_suppressRawKey != null) &&
            ((key == _suppressRawKey) || ((_suppressRawKey as Lang.Number) == RAW_BACK_KEYS && isBackKey(key)));

        if (matchesSuppressedKey && isWithinWindow(_suppressRawStartedAtMs, RAW_SUPPRESS_MS)) {
            _suppressRawKey = null;
            _suppressRawStartedAtMs = 0;
            return true;
        }

        return false;
    }

    private function suppressDelegateScoreKey(key as Lang.Number) as Void {
        _suppressDelegateScoreKey = key;
        _suppressDelegateScoreStartedAtMs = System.getTimer();
    }

    private function consumeSuppressedDelegateScoreKey(key as Lang.Number) as Lang.Boolean {
        var matchesSuppressedKey = (_suppressDelegateScoreKey != null) &&
            ((key == _suppressDelegateScoreKey) || ((_suppressDelegateScoreKey as Lang.Number) == RAW_BACK_KEYS && isBackKey(key)));

        if (matchesSuppressedKey && isWithinWindow(_suppressDelegateScoreStartedAtMs, RAW_SUPPRESS_MS)) {
            _suppressDelegateScoreKey = null;
            _suppressDelegateScoreStartedAtMs = 0;
            return true;
        }

        return false;
    }

    private function suppressSelect() as Void {
        _suppressSelectStartedAtMs = System.getTimer();
        _suppressSelectActive = true;
    }

    private function consumeSuppressedSelect() as Lang.Boolean {
        if (!_suppressSelectActive) {
            return false;
        }

        if (isWithinWindow(_suppressSelectStartedAtMs, START_SUPPRESS_MS)) {
            _suppressSelectActive = false;
            _suppressSelectStartedAtMs = 0;
            return true;
        }

        _suppressSelectActive = false;
        _suppressSelectStartedAtMs = 0;
        return false;
    }

    private function isWithinWindow(startedAtMs as Lang.Number, durationMs as Lang.Number) as Lang.Boolean {
        var elapsedMs = System.getTimer() - startedAtMs;
        return (elapsedMs >= 0) && (elapsedMs <= durationMs);
    }
}
