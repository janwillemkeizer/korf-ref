import Toybox.Attention;
import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class KorfRefView extends WatchUi.View {
    const DEFAULT_PERIODS = 2;
    const DEFAULT_PERIOD_MINUTES = 30;
    const MAX_TIMEOUTS = 2;
    const MAX_SUBSTITUTIONS = 8;
    const MESSAGE_VISIBLE_MS = 3000;
    const PAUSE_RUNNING_MIN_MS = 6000;
    const PAUSE_RUNNING_CHECK_MS = 1000;
    const PAUSE_RUNNING_WINDOW_MS = 4000;
    const PAUSE_RUNNING_STEP_THRESHOLD = 10;
    const MAX_UNDO_ACTIONS = 5;
    const CLOCK_NORMAL_Y = 128;
    const PAUSE_PERIOD_Y = 104;
    const PAUSE_TIMER_Y = 150;

    private var _timer as Timer.Timer?;
    private var _periodCount as Lang.Number;
    private var _periodLength as Lang.Number;
    private var _period as Lang.Number = 1;
    private var _periodRemaining as Lang.Number = 0;
    private var _periodExpired as Lang.Boolean = false;
    private var _running as Lang.Boolean = false;
    private var _matchStarted as Lang.Boolean = false;
    private var _pauseStartedAtMs as Lang.Number = 0;
    private var _pauseTimerActive as Lang.Boolean = false;
    private var _ignoreStartReleaseUntilMs as Lang.Number = 0;
    private var _pauseRunWindowSteps as Lang.Number = -1;
    private var _pauseRunWindowStartedAtMs as Lang.Number = 0;
    private var _pauseRunningAlerted as Lang.Boolean = false;
    private var _lastPauseRunningCheckMs as Lang.Number = 0;
    private var _lastTickMs as Lang.Number = 0;
    private var _timerNowForTest as Lang.Number?;
    private var _activityRecorder as KorfRefActivityRecorder;
    private var _activityRecordingEnabled as Lang.Boolean = true;
    private var _recordingFinishedForMatch as Lang.Boolean = false;

    private var _homeScore as Lang.Number = 0;
    private var _awayScore as Lang.Number = 0;
    private var _homeTimeouts as Lang.Number = 0;
    private var _awayTimeouts as Lang.Number = 0;
    private var _homeSubstitutions as Lang.Number = 0;
    private var _awaySubstitutions as Lang.Number = 0;

    private var _message as Lang.String = "";
    private var _messageUntilMs as Lang.Number = 0;
    private var _history as Array<Dictionary>;

    public function initialize() {
        View.initialize();
        _timer = null;
        _periodCount = DEFAULT_PERIODS;
        _periodLength = DEFAULT_PERIOD_MINUTES * 60;
        _history = [];
        _activityRecorder = new $.KorfRefActivityRecorder();
        _activityRecordingEnabled = true;
        resetMatchState();
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        if (_timer == null) {
            syncTimer();
        }
    }

    public function stopTimer() as Void {
        if (_timer != null) {
            (_timer as Timer.Timer).stop();
            _timer = null;
        }
    }

    private function syncTimer() as Void {
        if (((_running && (_periodRemaining > 0)) || isPauseTimerVisible() || isMessageVisible())) {
            if (_timer == null) {
                _timer = new Timer.Timer();
                (_timer as Timer.Timer).start(method(:onTick), 500, true);
            }
        } else {
            stopTimer();
        }
    }

    public function onTick() as Void {
        if (!_running) {
            if (isPauseTimerVisible() || isMessageVisible()) {
                checkPauseRunning();
                WatchUi.requestUpdate();
            } else {
                if (clearExpiredMessage()) {
                    WatchUi.requestUpdate();
                }
                stopTimer();
            }

            return;
        }

        var now = nowMs();
        var elapsedMs = now - _lastTickMs;

        if (elapsedMs < 0) {
            elapsedMs = 0;
            _lastTickMs = now;
        }

        var elapsedSeconds = elapsedMs / 1000;

        if (elapsedSeconds > 0) {
            _lastTickMs += elapsedSeconds * 1000;
            var remainingBeforeTick = _periodRemaining;
            _periodRemaining -= elapsedSeconds;

            if (_periodRemaining <= 0) {
                var extraElapsedSeconds = elapsedSeconds - remainingBeforeTick;
                if (extraElapsedSeconds < 0) {
                    extraElapsedSeconds = 0;
                }

                _periodRemaining = 0;
                _running = false;
                _periodExpired = true;
                _pauseStartedAtMs = now - (extraElapsedSeconds * 1000);
                _pauseTimerActive = true;
                _pauseRunningAlerted = false;
                clearMessage();
                syncTimer();
                buzzPeriodEnd();
                WatchUi.requestUpdate();
                return;
            }
        }

        WatchUi.requestUpdate();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var width = dc.getWidth();
        var height = dc.getHeight();
        var centerX = width / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        drawScoreboard(dc, width, centerX);
        drawClock(dc, centerX);
        drawCounters(dc, width, height, centerX);
        drawMessage(dc, centerX);
    }

    public function toggleRunning() as Void {
        if (_running) {
            _running = false;
            _pauseStartedAtMs = nowMs();
            _pauseTimerActive = true;
            clearMessage();
            resetPauseRunningWatch();
            syncTimer();
        } else if (_periodRemaining > 0) {
            var now = nowMs();
            var startsMatch = !_matchStarted;
            _running = true;
            _matchStarted = true;
            _pauseStartedAtMs = 0;
            _pauseTimerActive = false;
            _pauseRunWindowSteps = -1;
            _pauseRunWindowStartedAtMs = 0;
            _pauseRunningAlerted = false;
            _periodExpired = false;
            _lastTickMs = now;
            clearMessage();
            startActivityRecordingIfNeeded(startsMatch);
            buzzClockStart();
            syncTimer();
        } else {
            clearMessage();
        }

        WatchUi.requestUpdate();
    }

    public function addGoal(team as Lang.Number) as Void {
        if (team == $.TEAM_HOME) {
            remember("doelpunt thuis");
            _homeScore++;
            showMessage("Doelpunt thuis");
        } else {
            remember("doelpunt uit");
            _awayScore++;
            showMessage("Doelpunt uit");
        }

        buzzShort();
        syncTimer();
        WatchUi.requestUpdate();
    }

    public function subtractGoal(team as Lang.Number) as Void {
        if (team == $.TEAM_HOME) {
            if (_homeScore <= 0) {
                showMessage("Thuis al 0");
                syncTimer();
                WatchUi.requestUpdate();
                return;
            }

            remember("doelpunt thuis -1");
            _homeScore--;
            showMessage("Doelpunt thuis -1");
        } else {
            if (_awayScore <= 0) {
                showMessage("Uit al 0");
                syncTimer();
                WatchUi.requestUpdate();
                return;
            }

            remember("doelpunt uit -1");
            _awayScore--;
            showMessage("Doelpunt uit -1");
        }

        buzzShort();
        syncTimer();
        WatchUi.requestUpdate();
    }

    public function addTimeout(team as Lang.Number) as Void {
        if (team == $.TEAM_HOME) {
            if (_homeTimeouts >= MAX_TIMEOUTS) {
                showMessage("Max TO thuis");
                WatchUi.requestUpdate();
                return;
            }

            remember("time-out thuis");
            _homeTimeouts++;
            showMessage("Time-out thuis");
        } else {
            if (_awayTimeouts >= MAX_TIMEOUTS) {
                showMessage("Max TO uit");
                WatchUi.requestUpdate();
                return;
            }

            remember("time-out uit");
            _awayTimeouts++;
            showMessage("Time-out uit");
        }

        buzzShort();
        WatchUi.requestUpdate();
    }

    public function subtractTimeout(team as Lang.Number) as Void {
        if (team == $.TEAM_HOME) {
            if (_homeTimeouts <= 0) {
                showMessage("Thuis TO al 0");
                WatchUi.requestUpdate();
                return;
            }

            remember("time-out thuis -1");
            _homeTimeouts--;
            showMessage("Time-out thuis -1");
        } else {
            if (_awayTimeouts <= 0) {
                showMessage("Uit TO al 0");
                WatchUi.requestUpdate();
                return;
            }

            remember("time-out uit -1");
            _awayTimeouts--;
            showMessage("Time-out uit -1");
        }

        buzzShort();
        WatchUi.requestUpdate();
    }

    public function addSubstitution(team as Lang.Number) as Void {
        if (team == $.TEAM_HOME) {
            if (_homeSubstitutions >= MAX_SUBSTITUTIONS) {
                showMessage("Max W thuis");
                WatchUi.requestUpdate();
                return;
            }

            remember("wissel thuis");
            _homeSubstitutions++;
            showMessage("Wissel thuis");
        } else {
            if (_awaySubstitutions >= MAX_SUBSTITUTIONS) {
                showMessage("Max W uit");
                WatchUi.requestUpdate();
                return;
            }

            remember("wissel uit");
            _awaySubstitutions++;
            showMessage("Wissel uit");
        }

        buzzShort();
        WatchUi.requestUpdate();
    }

    public function subtractSubstitution(team as Lang.Number) as Void {
        if (team == $.TEAM_HOME) {
            if (_homeSubstitutions <= 0) {
                showMessage("Thuis W al 0");
                WatchUi.requestUpdate();
                return;
            }

            remember("wissel thuis -1");
            _homeSubstitutions--;
            showMessage("Wissel thuis -1");
        } else {
            if (_awaySubstitutions <= 0) {
                showMessage("Uit W al 0");
                WatchUi.requestUpdate();
                return;
            }

            remember("wissel uit -1");
            _awaySubstitutions--;
            showMessage("Wissel uit -1");
        }

        buzzShort();
        WatchUi.requestUpdate();
    }

    public function resetCurrentPeriod() as Void {
        remember("periode reset");
        _running = false;
        stopTimer();
        _periodRemaining = _periodLength;
        _periodExpired = false;
        _matchStarted = false;
        _pauseStartedAtMs = 0;
        _pauseTimerActive = false;
        _pauseRunWindowSteps = -1;
        _pauseRunWindowStartedAtMs = 0;
        _pauseRunningAlerted = false;
        clearMessage();
        WatchUi.requestUpdate();
    }

    public function newMatch() as Void {
        remember("nieuwe wedstrijd");
        finishActivityRecording(false);
        resetMatchState();
        clearMessage();
        WatchUi.requestUpdate();
    }

    public function applyPreset(periods as Lang.Number, minutes as Lang.Number) as Void {
        remember("instelling");
        finishActivityRecording(false);
        _periodCount = periods;
        _periodLength = minutes * 60;
        resetMatchState();
        clearMessage();
        WatchUi.requestUpdate();
    }

    public function undoLast() as Void {
        if (_history.size() == 0) {
            showMessage("Niets te herstellen");
            WatchUi.requestUpdate();
            return;
        }

        var index = _history.size() - 1;
        var snapshot = _history[index] as Dictionary;
        _history.remove(snapshot);

        var label = snapshot[:label] as Lang.String;
        _periodCount = snapshot[:periodCount] as Lang.Number;
        _periodLength = snapshot[:periodLength] as Lang.Number;
        _period = snapshot[:period] as Lang.Number;
        _periodRemaining = snapshot[:periodRemaining] as Lang.Number;
        _periodExpired = snapshot[:periodExpired] as Lang.Boolean;
        _running = snapshot[:running] as Lang.Boolean;
        _matchStarted = snapshot[:matchStarted] as Lang.Boolean;
        _pauseStartedAtMs = snapshot[:pauseStartedAtMs] as Lang.Number;
        _pauseTimerActive = snapshot[:pauseTimerActive] as Lang.Boolean;
        resetPauseRunningWatch();
        _homeScore = snapshot[:homeScore] as Lang.Number;
        _awayScore = snapshot[:awayScore] as Lang.Number;
        _homeTimeouts = snapshot[:homeTimeouts] as Lang.Number;
        _awayTimeouts = snapshot[:awayTimeouts] as Lang.Number;
        _homeSubstitutions = snapshot[:homeSubstitutions] as Lang.Number;
        _awaySubstitutions = snapshot[:awaySubstitutions] as Lang.Number;
        _lastTickMs = nowMs();
        syncTimer();

        showMessage("Hersteld: " + label);
        WatchUi.requestUpdate();
    }

    public function isRunning() as Lang.Boolean {
        return _running;
    }

    public function isInMatch() as Lang.Boolean {
        return _matchStarted;
    }

    public function hasActivityRecording() as Lang.Boolean {
        return _activityRecorder.hasSession();
    }

    public function saveActivityRecording() as Void {
        if (_activityRecorder.save()) {
            _recordingFinishedForMatch = true;
            showMessage("Activiteit opgeslagen");
        } else {
            showMessage("Geen activiteit");
        }

        WatchUi.requestUpdate();
    }

    public function discardActivityRecording() as Void {
        if (_activityRecorder.discard()) {
            _recordingFinishedForMatch = true;
            showMessage("Activiteit gewist");
        } else {
            showMessage("Geen activiteit");
        }

        WatchUi.requestUpdate();
    }

    public function finishActivityRecordingForAppStop() as Void {
        finishActivityRecording(false);
    }

    public function disableActivityRecordingForTest() as Void {
        _activityRecordingEnabled = false;
    }

    public function periodTimeLabel() as Lang.String {
        return formatTime(_periodRemaining);
    }

    public function setupLabel() as Lang.String {
        return _periodCount + " x " + (_periodLength / 60) + " min";
    }

    public function timeoutsSummary() as Lang.String {
        return "Thuis-Uit " + _homeTimeouts + "-" + _awayTimeouts;
    }

    public function timeoutLabel(team as Lang.Number) as Lang.String {
        var count = team == $.TEAM_HOME ? _homeTimeouts : _awayTimeouts;
        return count + "/" + MAX_TIMEOUTS + " geregistreerd";
    }

    public function substitutionsSummary() as Lang.String {
        return "Thuis-Uit " + _homeSubstitutions + "-" + _awaySubstitutions;
    }

    public function substitutionLabel(team as Lang.Number) as Lang.String {
        var count = team == $.TEAM_HOME ? _homeSubstitutions : _awaySubstitutions;
        return count + "/" + MAX_SUBSTITUTIONS + " geregistreerd";
    }

    public function countersSummary() as Lang.String {
        return "TO " + _homeTimeouts + "-" + _awayTimeouts + "  W " + _homeSubstitutions + "-" + _awaySubstitutions;
    }

    public function activitySummary() as Lang.String {
        if (!_activityRecorder.isSupported()) {
            return "Niet ondersteund";
        }

        if (_activityRecorder.isRecording()) {
            return "Neemt op";
        }

        if (_recordingFinishedForMatch) {
            return recoverySummary();
        }

        if (_matchStarted) {
            return "Niet actief";
        }

        return "Start bij wedstrijdstart";
    }

    public function scoreSummary() as Lang.String {
        return _homeScore + "-" + _awayScore;
    }

    public function periodStateSummary() as Lang.String {
        return _period + "/" + _periodCount + " " + periodTimeLabel();
    }

    public function statusLineLabel() as Lang.String {
        if (isPauseTimerVisible()) {
            return formatTime(pauseSeconds());
        }

        clearExpiredMessage();
        return _message;
    }

    public function clockRenderInfoForTest(width as Lang.Number, height as Lang.Number) as Dictionary {
        return clockRenderInfo(width, height);
    }

    public function setTimerNowForTest(now as Lang.Number) as Void {
        _timerNowForTest = now;
    }

    public function clearTimerNowForTest() as Void {
        _timerNowForTest = null;
    }

    public function isPauseTimerVisibleForTest() as Lang.Boolean {
        return isPauseTimerVisible();
    }

    public function ignoreNextStartRelease() as Void {
        _ignoreStartReleaseUntilMs = nowMs() + 1200;
    }

    public function consumeIgnoredStartRelease() as Lang.Boolean {
        if (_ignoreStartReleaseUntilMs == 0) {
            return false;
        }

        var now = nowMs();
        var shouldIgnore = now <= _ignoreStartReleaseUntilMs;
        _ignoreStartReleaseUntilMs = 0;
        return shouldIgnore;
    }

    public function pauseRunningCadenceDetectedForTest(startMs as Lang.Number, startSteps as Lang.Number, sampleMs as Lang.Number, sampleSteps as Lang.Number) as Lang.Boolean {
        resetPauseRunningCadenceForTest(startMs, startSteps);
        return pauseRunningCadenceSampleForTest(sampleMs, sampleSteps);
    }

    public function resetPauseRunningCadenceForTest(startMs as Lang.Number, startSteps as Lang.Number) as Void {
        _pauseRunWindowStartedAtMs = startMs;
        _pauseRunWindowSteps = startSteps;
        _pauseRunningAlerted = false;
    }

    public function pauseRunningCadenceSampleForTest(sampleMs as Lang.Number, sampleSteps as Lang.Number) as Lang.Boolean {
        return processPauseRunningSample(sampleMs, sampleSteps);
    }

    private function resetMatchState() as Void {
        stopTimer();
        _period = 1;
        _periodRemaining = _periodLength;
        _periodExpired = false;
        _running = false;
        _matchStarted = false;
        _pauseStartedAtMs = 0;
        _pauseTimerActive = false;
        _ignoreStartReleaseUntilMs = 0;
        _pauseRunWindowSteps = -1;
        _pauseRunWindowStartedAtMs = 0;
        _pauseRunningAlerted = false;
        _lastPauseRunningCheckMs = 0;
        _lastTickMs = nowMs();
        _recordingFinishedForMatch = false;
        _homeScore = 0;
        _awayScore = 0;
        _homeTimeouts = 0;
        _awayTimeouts = 0;
        _homeSubstitutions = 0;
        _awaySubstitutions = 0;
        clearMessage();
    }

    private function nowMs() as Lang.Number {
        if (_timerNowForTest != null) {
            return _timerNowForTest as Lang.Number;
        }

        return System.getTimer();
    }

    private function showMessage(message as Lang.String) as Void {
        _message = message;
        _messageUntilMs = nowMs() + MESSAGE_VISIBLE_MS;
        syncTimer();
    }

    private function clearMessage() as Void {
        _message = "";
        _messageUntilMs = 0;
    }

    private function isMessageVisible() as Lang.Boolean {
        if (_message.equals("")) {
            return false;
        }

        return (_messageUntilMs == 0) || (nowMs() <= _messageUntilMs);
    }

    private function clearExpiredMessage() as Lang.Boolean {
        if (!_message.equals("") && (_messageUntilMs != 0) && (nowMs() > _messageUntilMs)) {
            clearMessage();
            return true;
        }

        return false;
    }

    private function remember(label as Lang.String) as Void {
        _history.add({
            :label=>label,
            :periodCount=>_periodCount,
            :periodLength=>_periodLength,
            :period=>_period,
            :periodRemaining=>_periodRemaining,
            :periodExpired=>_periodExpired,
            :running=>_running,
            :matchStarted=>_matchStarted,
            :pauseStartedAtMs=>_pauseStartedAtMs,
            :pauseTimerActive=>_pauseTimerActive,
            :homeScore=>_homeScore,
            :awayScore=>_awayScore,
            :homeTimeouts=>_homeTimeouts,
            :awayTimeouts=>_awayTimeouts,
            :homeSubstitutions=>_homeSubstitutions,
            :awaySubstitutions=>_awaySubstitutions
        });

        if (_history.size() > MAX_UNDO_ACTIONS) {
            var oldest = _history[0] as Dictionary;
            _history.remove(oldest);
        }
    }

    private function isPauseTimerVisible() as Lang.Boolean {
        return _matchStarted &&
               !_running &&
               ((_periodRemaining > 0) || _periodExpired) &&
               _pauseTimerActive;
    }

    private function pauseSeconds() as Lang.Number {
        if (!_pauseTimerActive) {
            return 0;
        }

        var elapsedMs = nowMs() - _pauseStartedAtMs;

        if (elapsedMs < 0) {
            return 0;
        }

        return elapsedMs / 1000;
    }

    private function resetPauseRunningWatch() as Void {
        _pauseRunWindowSteps = getCurrentSteps();
        _pauseRunWindowStartedAtMs = nowMs();
        _pauseRunningAlerted = false;
        _lastPauseRunningCheckMs = _pauseRunWindowStartedAtMs;
    }

    private function checkPauseRunning() as Void {
        if (!isPauseTimerVisible() || _periodExpired || _pauseRunningAlerted) {
            return;
        }

        var now = nowMs();
        if ((now - _pauseStartedAtMs) < PAUSE_RUNNING_MIN_MS) {
            return;
        }

        if ((now - _lastPauseRunningCheckMs) < PAUSE_RUNNING_CHECK_MS) {
            return;
        }

        _lastPauseRunningCheckMs = now;

        var steps = getCurrentSteps();
        if (steps < 0) {
            return;
        }

        if ((_pauseRunWindowSteps < 0) || (steps < _pauseRunWindowSteps)) {
            _pauseRunWindowSteps = steps;
            _pauseRunWindowStartedAtMs = now;
            return;
        }

        if ((now - _pauseRunWindowStartedAtMs) < PAUSE_RUNNING_WINDOW_MS) {
            return;
        }

        if (processPauseRunningSample(now, steps)) {
            _pauseRunningAlerted = true;
            alertPausedRunning();
        }
    }

    private function processPauseRunningSample(now as Lang.Number, steps as Lang.Number) as Lang.Boolean {
        if (_pauseRunningAlerted) {
            return false;
        }

        if ((_pauseRunWindowSteps < 0) || (steps < _pauseRunWindowSteps)) {
            _pauseRunWindowSteps = steps;
            _pauseRunWindowStartedAtMs = now;
            return false;
        }

        if ((now - _pauseRunWindowStartedAtMs) < PAUSE_RUNNING_WINDOW_MS) {
            return false;
        }

        if ((steps - _pauseRunWindowSteps) >= PAUSE_RUNNING_STEP_THRESHOLD) {
            return true;
        }

        _pauseRunWindowSteps = steps;
        _pauseRunWindowStartedAtMs = now;
        return false;
    }

    private function getCurrentSteps() as Lang.Number {
        if (!(ActivityMonitor has :getInfo)) {
            return -1;
        }

        var info = ActivityMonitor.getInfo();
        if ((info != null) && (info has :steps) && (info.steps != null)) {
            return info.steps as Lang.Number;
        }

        return -1;
    }

    private function startActivityRecordingIfNeeded(startsMatch as Lang.Boolean) as Void {
        if (!startsMatch || !_activityRecordingEnabled || _recordingFinishedForMatch || _activityRecorder.hasSession()) {
            return;
        }

        if (!_activityRecorder.isSupported()) {
            return;
        }

        if (!_activityRecorder.start()) {
            showMessage("Geen FIT opname");
        }
    }

    private function finishActivityRecording(showStatus as Lang.Boolean) as Void {
        if (!_activityRecorder.hasSession()) {
            return;
        }

        if (_activityRecorder.save()) {
            _recordingFinishedForMatch = true;
            if (showStatus) {
                showMessage("Activiteit opgeslagen");
            }
        } else if (showStatus) {
            showMessage("Opslaan mislukt");
        }
    }

    private function recoverySummary() as Lang.String {
        if (!(ActivityMonitor has :getInfo)) {
            return "Opgeslagen";
        }

        var info = ActivityMonitor.getInfo();
        if ((info != null) && (info has :timeToRecovery) && (info.timeToRecovery != null)) {
            return "Herstel " + (info.timeToRecovery as Lang.Number) + "u";
        }

        return "Opgeslagen";
    }

    private function drawScoreboard(dc as Graphics.Dc, width as Lang.Number, centerX as Lang.Number) as Void {
        var leftX = centerX - (width / 4);
        var rightX = centerX + (width / 4);
        var accentWidth = 56;
        var accentY = 28;

        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_GREEN);
        dc.fillRectangle(leftX - (accentWidth / 2), accentY, accentWidth, 4);
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_YELLOW);
        dc.fillRectangle(rightX - (accentWidth / 2), accentY, accentWidth, 4);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(leftX, 43, Graphics.FONT_TINY, "THUIS", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(rightX, 43, Graphics.FONT_TINY, "UIT", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(leftX, 70, Graphics.FONT_NUMBER_MEDIUM, _homeScore.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(rightX, 70, Graphics.FONT_NUMBER_MEDIUM, _awayScore.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_DK_GRAY);
        dc.fillRectangle(leftX - 28, 90, 56, 2);
        dc.fillRectangle(rightX - 28, 90, 56, 2);
    }

    private function drawClock(dc as Graphics.Dc, centerX as Lang.Number) as Void {
        var info = clockRenderInfo(dc.getWidth(), dc.getHeight());
        if (info[:showsPauseTimer] as Lang.Boolean) {
            dc.setColor(info[:periodColor] as Lang.Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(centerX, info[:periodY] as Lang.Number, Graphics.FONT_SMALL, info[:periodLabel], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(info[:pauseColor] as Lang.Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(centerX, info[:pauseY] as Lang.Number, Graphics.FONT_NUMBER_HOT, info[:pauseLabel], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        dc.setColor(info[:periodColor] as Lang.Number, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, info[:periodY] as Lang.Number, Graphics.FONT_NUMBER_HOT, info[:periodLabel], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function clockRenderInfo(width as Lang.Number, height as Lang.Number) as Dictionary {
        var color = Graphics.COLOR_WHITE;
        if (_periodRemaining <= 60) {
            color = Graphics.COLOR_RED;
        } else if (_periodRemaining <= 180) {
            color = Graphics.COLOR_YELLOW;
        }

        if (isPauseTimerVisible()) {
            return {
                :showsPauseTimer=>true,
                :periodLabel=>formatTime(_periodRemaining),
                :periodY=>PAUSE_PERIOD_Y,
                :periodFontId=>"small",
                :periodColor=>color,
                :pauseLabel=>formatTime(pauseSeconds()),
                :pauseY=>PAUSE_TIMER_Y,
                :pauseFontId=>"number_hot",
                :pauseColor=>Graphics.COLOR_YELLOW
            };
        }

        return {
            :showsPauseTimer=>false,
            :periodLabel=>formatTime(_periodRemaining),
            :periodY=>CLOCK_NORMAL_Y,
            :periodFontId=>"number_hot",
            :periodColor=>color,
            :pauseLabel=>"",
            :pauseY=>0,
            :pauseFontId=>"",
            :pauseColor=>Graphics.COLOR_BLACK
        };
    }

    private function drawProgress(dc as Graphics.Dc, width as Lang.Number) as Void {
        var x = width / 7;
        var y = 154;
        var barWidth = width - (x * 2);
        var elapsed = _periodLength - _periodRemaining;
        var filled = 0;
        var color = Graphics.COLOR_GREEN;

        if (_periodLength > 0) {
            filled = (elapsed * barWidth) / _periodLength;
        }

        if (filled < 0) {
            filled = 0;
        } else if (filled > barWidth) {
            filled = barWidth;
        }

        if (_periodRemaining <= 60) {
            color = Graphics.COLOR_RED;
        } else if (_periodRemaining <= 180) {
            color = Graphics.COLOR_YELLOW;
        }

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_DK_GRAY);
        dc.fillRectangle(x, y, barWidth, 6);
        dc.setColor(color, color);
        dc.fillRectangle(x, y, filled, 6);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_LT_GRAY);
        dc.fillRectangle(x, y - 2, 2, 10);
        dc.fillRectangle(x + barWidth - 2, y - 2, 2, 10);
    }

    private function drawMessage(dc as Graphics.Dc, centerX as Lang.Number) as Void {
        if (isPauseTimerVisible()) {
            return;
        }

        var text = statusLineLabel();

        if (text.equals("")) {
            return;
        }

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, 158, Graphics.FONT_TINY, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawCounters(dc as Graphics.Dc, width as Lang.Number, height as Lang.Number, centerX as Lang.Number) as Void {
        var y = height - 48;
        var chipWidth = 50;
        var gap = 8;
        var leftX = centerX - chipWidth - (gap / 2);
        var rightX = centerX + (gap / 2);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(leftX + (chipWidth / 2), y + 9, Graphics.FONT_TINY, "TO " + _homeTimeouts + "-" + _awayTimeouts, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(rightX + (chipWidth / 2), y + 9, Graphics.FONT_TINY, "W " + _homeSubstitutions + "-" + _awaySubstitutions, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function formatTime(seconds as Lang.Number) as Lang.String {
        var minutes = seconds / 60;
        var secs = seconds % 60;
        return minutes + ":" + twoDigits(secs);
    }

    private function twoDigits(value as Lang.Number) as Lang.String {
        if (value < 10) {
            return "0" + value;
        }

        return value.toString();
    }

    private function buzzShort() as Void {
        if ((Attention has :vibrate) && (Attention has :VibeProfile)) {
            Attention.vibrate([new Attention.VibeProfile(60, 120)]);
        }
    }

    private function buzzClockStart() as Void {
        if ((Attention has :vibrate) && (Attention has :VibeProfile)) {
            Attention.vibrate([new Attention.VibeProfile(100, 180)]);
        }
    }

    private function buzzPeriodEnd() as Void {
        if ((Attention has :vibrate) && (Attention has :VibeProfile)) {
            Attention.vibrate([
                new Attention.VibeProfile(100, 350),
                new Attention.VibeProfile(50, 250),
                new Attention.VibeProfile(100, 500)
            ]);
        }
    }

    private function alertPausedRunning() as Void {
        if (Attention has :playTone) {
            Attention.playTone(Attention.TONE_LOUD_BEEP);
        }

        if ((Attention has :vibrate) && (Attention has :VibeProfile)) {
            Attention.vibrate([
                new Attention.VibeProfile(100, 250),
                new Attention.VibeProfile(0, 120),
                new Attention.VibeProfile(100, 250),
                new Attention.VibeProfile(0, 120),
                new Attention.VibeProfile(100, 350)
            ]);
        }
    }
}
