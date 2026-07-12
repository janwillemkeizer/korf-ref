import Toybox.Lang;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

function waitMs(ms as Lang.Number) as Void {
    var waitUntil = System.getTimer() + ms;
    while (System.getTimer() < waitUntil) {
    }
}

function assertViewState(
    view as KorfRefView,
    score as Lang.String,
    counters as Lang.String,
    time as Lang.String,
    status as Lang.String
) as Void {
    Test.assertEqualMessage(score, view.scoreSummary(), "score mismatch");
    Test.assertEqualMessage(counters, view.countersSummary(), "counter summary mismatch");
    Test.assertEqualMessage(time, view.periodTimeLabel(), "period time mismatch");
    Test.assertEqualMessage(status, view.statusLineLabel(), "status line mismatch");
}

function newKorfRefViewForTest() as KorfRefView {
    var view = new $.KorfRefView();
    view.disableActivityRecordingForTest();
    return view;
}

(:test)
function initialStateAndSetupLabels(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    Test.assert(!view.isRunning());
    Test.assert(!view.isInMatch());
    Test.assertEqualMessage("0-0", view.scoreSummary(), "initial score should be 0-0");
    Test.assertEqualMessage("30:00", view.periodTimeLabel(), "default period should be 30 minutes");
    Test.assertEqualMessage("1/2 30:00", view.periodStateSummary(), "default period summary should include period count");
    Test.assertEqualMessage("2 x 30 min", view.setupLabel(), "default setup should be 2 x 30");
    Test.assertEqualMessage("Thuis-Uit 0-0", view.timeoutsSummary(), "initial timeout summary should be empty");
    Test.assertEqualMessage("Thuis-Uit 0-0", view.substitutionsSummary(), "initial substitution summary should be empty");
    Test.assertEqualMessage("TO 0-0  W 0-0", view.countersSummary(), "initial footer counters should be empty");
    Test.assertEqualMessage("", view.statusLineLabel(), "initial status should be blank");

    return true;
}

(:test)
function goalsIncrementDecrementAndClampAtZero(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.addGoal($.TEAM_HOME);
    assertViewState(view, "1-0", "TO 0-0  W 0-0", "30:00", "Doelpunt thuis");

    view.addGoal($.TEAM_AWAY);
    assertViewState(view, "1-1", "TO 0-0  W 0-0", "30:00", "Doelpunt uit");

    view.subtractGoal($.TEAM_HOME);
    assertViewState(view, "0-1", "TO 0-0  W 0-0", "30:00", "Doelpunt thuis -1");

    view.subtractGoal($.TEAM_HOME);
    assertViewState(view, "0-1", "TO 0-0  W 0-0", "30:00", "Thuis al 0");

    view.subtractGoal($.TEAM_AWAY);
    view.subtractGoal($.TEAM_AWAY);
    assertViewState(view, "0-0", "TO 0-0  W 0-0", "30:00", "Uit al 0");

    return true;
}

(:test)
function timeoutCountersIncrementDecrementClampAndCap(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.subtractTimeout($.TEAM_HOME);
    Test.assertEqualMessage("Thuis TO al 0", view.statusLineLabel(), "home timeout should clamp at zero");
    Test.assertEqualMessage("0/2 geregistreerd", view.timeoutLabel($.TEAM_HOME), "home timeout label should stay zero");

    view.addTimeout($.TEAM_HOME);
    view.addTimeout($.TEAM_AWAY);
    Test.assertEqualMessage("TO 1-1  W 0-0", view.countersSummary(), "both teams should have one timeout");

    view.addTimeout($.TEAM_HOME);
    view.addTimeout($.TEAM_HOME);
    Test.assertEqualMessage("2/2 geregistreerd", view.timeoutLabel($.TEAM_HOME), "home time-outs should stay capped");
    Test.assertEqualMessage("Max TO thuis", view.statusLineLabel(), "home timeout cap should report");

    view.subtractTimeout($.TEAM_HOME);
    Test.assertEqualMessage("1/2 geregistreerd", view.timeoutLabel($.TEAM_HOME), "home timeout decrement should work");

    view.addTimeout($.TEAM_AWAY);
    view.addTimeout($.TEAM_AWAY);
    Test.assertEqualMessage("2/2 geregistreerd", view.timeoutLabel($.TEAM_AWAY), "away time-outs should stay capped");
    Test.assertEqualMessage("Max TO uit", view.statusLineLabel(), "away timeout cap should report");

    view.subtractTimeout($.TEAM_AWAY);
    view.subtractTimeout($.TEAM_AWAY);
    view.subtractTimeout($.TEAM_AWAY);
    Test.assertEqualMessage("0/2 geregistreerd", view.timeoutLabel($.TEAM_AWAY), "away timeout decrement should clamp");
    Test.assertEqualMessage("Uit TO al 0", view.statusLineLabel(), "away timeout clamp should report");

    return true;
}

(:test)
function substitutionCountersIncrementDecrementClampAndCap(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.subtractSubstitution($.TEAM_HOME);
    Test.assertEqualMessage("Thuis W al 0", view.statusLineLabel(), "home substitution should clamp at zero");
    Test.assertEqualMessage("0/8 geregistreerd", view.substitutionLabel($.TEAM_HOME), "home substitution label should stay zero");

    var count = 0;
    while (count < 8) {
        view.addSubstitution($.TEAM_HOME);
        count++;
    }

    Test.assertEqualMessage("8/8 geregistreerd", view.substitutionLabel($.TEAM_HOME), "home substitutions should reach cap");
    view.addSubstitution($.TEAM_HOME);
    Test.assertEqualMessage("Max W thuis", view.statusLineLabel(), "home substitution cap should report");

    view.addSubstitution($.TEAM_AWAY);
    Test.assertEqualMessage("TO 0-0  W 8-1", view.countersSummary(), "away substitution should increment");

    view.subtractSubstitution($.TEAM_AWAY);
    view.subtractSubstitution($.TEAM_AWAY);
    Test.assertEqualMessage("0/8 geregistreerd", view.substitutionLabel($.TEAM_AWAY), "away substitution decrement should clamp");
    Test.assertEqualMessage("Uit W al 0", view.statusLineLabel(), "away substitution clamp should report");

    count = 0;
    while (count < 8) {
        view.addSubstitution($.TEAM_AWAY);
        count++;
    }

    view.addSubstitution($.TEAM_AWAY);
    Test.assertEqualMessage("8/8 geregistreerd", view.substitutionLabel($.TEAM_AWAY), "away substitutions should stay capped");
    Test.assertEqualMessage("Max W uit", view.statusLineLabel(), "away substitution cap should report");

    return true;
}

(:test)
function applyPresetAndNewMatchResetMatchState(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.addGoal($.TEAM_HOME);
    view.addTimeout($.TEAM_HOME);
    view.addSubstitution($.TEAM_AWAY);
    view.applyPreset(4, 10);

    Test.assertEqualMessage("4 x 10 min", view.setupLabel(), "preset should update setup label");
    Test.assertEqualMessage("10:00", view.periodTimeLabel(), "preset should reset period length");
    Test.assertEqualMessage("1/4 10:00", view.periodStateSummary(), "preset should update period summary");
    Test.assertEqualMessage("0-0", view.scoreSummary(), "preset should reset score");
    Test.assertEqualMessage("TO 0-0  W 0-0", view.countersSummary(), "preset should reset counters");
    Test.assert(!view.isRunning());
    Test.assert(!view.isInMatch());

    view.addGoal($.TEAM_AWAY);
    view.addTimeout($.TEAM_AWAY);
    view.newMatch();

    Test.assertEqualMessage("4 x 10 min", view.setupLabel(), "new match should keep selected preset");
    Test.assertEqualMessage("10:00", view.periodTimeLabel(), "new match should reset selected period length");
    Test.assertEqualMessage("1/4 10:00", view.periodStateSummary(), "new match should keep selected period summary");
    Test.assertEqualMessage("0-0", view.scoreSummary(), "new match should reset score");
    Test.assertEqualMessage("TO 0-0  W 0-0", view.countersSummary(), "new match should reset counters");

    return true;
}

(:test)
function undoRestoresActionsInReverseOrder(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.undoLast();
    Test.assertEqualMessage("Niets te herstellen", view.statusLineLabel(), "empty undo should report");

    view.addGoal($.TEAM_HOME);
    view.addTimeout($.TEAM_AWAY);
    view.addSubstitution($.TEAM_HOME);
    assertViewState(view, "1-0", "TO 0-1  W 1-0", "30:00", "Wissel thuis");

    view.undoLast();
    assertViewState(view, "1-0", "TO 0-1  W 0-0", "30:00", "Hersteld: wissel thuis");

    view.undoLast();
    assertViewState(view, "1-0", "TO 0-0  W 0-0", "30:00", "Hersteld: time-out uit");

    view.undoLast();
    assertViewState(view, "0-0", "TO 0-0  W 0-0", "30:00", "Hersteld: doelpunt thuis");

    return true;
}

(:test)
function undoKeepsOnlyLastFiveActions(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.addGoal($.TEAM_HOME);
    view.addGoal($.TEAM_AWAY);
    view.addTimeout($.TEAM_HOME);
    view.addTimeout($.TEAM_AWAY);
    view.addSubstitution($.TEAM_HOME);
    view.addSubstitution($.TEAM_AWAY);

    assertViewState(view, "1-1", "TO 1-1  W 1-1", "30:00", "Wissel uit");

    view.undoLast();
    assertViewState(view, "1-1", "TO 1-1  W 1-0", "30:00", "Hersteld: wissel uit");

    view.undoLast();
    assertViewState(view, "1-1", "TO 1-1  W 0-0", "30:00", "Hersteld: wissel thuis");

    view.undoLast();
    assertViewState(view, "1-1", "TO 1-0  W 0-0", "30:00", "Hersteld: time-out uit");

    view.undoLast();
    assertViewState(view, "1-1", "TO 0-0  W 0-0", "30:00", "Hersteld: time-out thuis");

    view.undoLast();
    assertViewState(view, "1-0", "TO 0-0  W 0-0", "30:00", "Hersteld: doelpunt uit");

    view.undoLast();
    assertViewState(view, "1-0", "TO 0-0  W 0-0", "30:00", "Niets te herstellen");

    return true;
}

(:test)
function pauseTimerAppearsOnlyWhileMatchIsPaused(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    Test.assertEqualMessage("", view.statusLineLabel(), "status line should be blank before the match starts");

    view.toggleRunning();
    Test.assertEqualMessage("", view.statusLineLabel(), "status line should stay blank while the match clock runs");

    view.toggleRunning();
    var firstPauseLabel = view.statusLineLabel();
    logger.debug("first pause label = " + firstPauseLabel);
    Test.assertEqualMessage("0:00", firstPauseLabel, "pause timer should start at zero when the clock is paused");

    waitMs(1100);

    var laterPauseLabel = view.statusLineLabel();
    logger.debug("later pause label = " + laterPauseLabel);
    Test.assertNotEqualMessage("0:00", laterPauseLabel, "pause timer should increase while the clock stays paused");

    view.toggleRunning();
    Test.assertEqualMessage("", view.statusLineLabel(), "status line should hide again when the match clock restarts");

    view.stopTimer();
    return true;
}

(:test)
function pauseTimerUsesProminentClockRenderLayout(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    var initialInfo = view.clockRenderInfoForTest(240, 240);
    Test.assertEqualMessage(false, initialInfo[:showsPauseTimer] as Lang.Boolean, "initial clock should not draw pause timer");
    Test.assertEqualMessage("number_hot", initialInfo[:periodFontId] as Lang.String, "normal clock should use large number font");

    view.toggleRunning();
    var runningInfo = view.clockRenderInfoForTest(240, 240);
    Test.assertEqualMessage(false, runningInfo[:showsPauseTimer] as Lang.Boolean, "running clock should not draw pause timer");

    view.toggleRunning();
    var pausedInfo = view.clockRenderInfoForTest(240, 240);

    Test.assertEqualMessage(true, pausedInfo[:showsPauseTimer] as Lang.Boolean, "paused match must draw the pause timer");
    Test.assertEqualMessage("30:00", pausedInfo[:periodLabel] as Lang.String, "paused layout should keep the match clock visible");
    Test.assertEqualMessage("0:00", pausedInfo[:pauseLabel] as Lang.String, "paused layout should draw the idle timer text");
    Test.assertEqualMessage(Graphics.COLOR_YELLOW, pausedInfo[:pauseColor] as Lang.Number, "pause timer should be yellow");
    Test.assertEqualMessage("number_hot", pausedInfo[:pauseFontId] as Lang.String, "pause timer should use the prominent number font");
    Test.assert((pausedInfo[:periodY] as Lang.Number) < (pausedInfo[:pauseY] as Lang.Number));
    Test.assert((pausedInfo[:pauseY] as Lang.Number) >= 120);
    Test.assert((pausedInfo[:pauseY] as Lang.Number) <= 170);

    view.stopTimer();
    return true;
}

(:test)
function pauseTimerStaysVisibleAfterSystemTimerRollover(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.setTimerNowForTest(-2147483000);
    view.toggleRunning();
    Test.assert(view.isRunning());

    view.setTimerNowForTest(-2147481000);
    view.onTick();
    Test.assertEqualMessage("29:58", view.periodTimeLabel(), "negative timer values should still advance the match clock");

    view.toggleRunning();
    Test.assert(!view.isRunning());
    Test.assert(view.isPauseTimerVisibleForTest());

    var pausedInfo = view.clockRenderInfoForTest(240, 240);
    Test.assertEqualMessage(true, pausedInfo[:showsPauseTimer] as Lang.Boolean, "rolled-over timer values must not hide the pause timer");
    Test.assertEqualMessage("0:00", pausedInfo[:pauseLabel] as Lang.String, "pause timer should start at zero after rollover");

    view.setTimerNowForTest(-2147480000);
    pausedInfo = view.clockRenderInfoForTest(240, 240);
    Test.assertEqualMessage("0:01", pausedInfo[:pauseLabel] as Lang.String, "pause timer should increase after rollover");

    view.clearTimerNowForTest();
    view.stopTimer();
    return true;
}

(:test)
function periodExpiryStartsExtraTimeTimer(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.setTimerNowForTest(1000);
    view.toggleRunning();

    view.setTimerNowForTest(1801000);
    view.onTick();

    Test.assert(!view.isRunning());
    Test.assert(view.isPauseTimerVisibleForTest());
    Test.assertEqualMessage("0:00", view.periodTimeLabel(), "period timer should stay at zero after expiry");
    Test.assertEqualMessage("0:00", view.statusLineLabel(), "extra-time timer should start at zero when the period reaches zero");

    var expiredInfo = view.clockRenderInfoForTest(240, 240);
    Test.assertEqualMessage(true, expiredInfo[:showsPauseTimer] as Lang.Boolean, "expired period should draw the secondary timer");
    Test.assertEqualMessage("0:00", expiredInfo[:periodLabel] as Lang.String, "expired layout should keep the main clock at zero");
    Test.assertEqualMessage(Graphics.COLOR_RED, expiredInfo[:periodColor] as Lang.Number, "expired main clock should be red");

    view.setTimerNowForTest(1803500);
    Test.assertEqualMessage("0:02", view.statusLineLabel(), "extra-time timer should increase after the period expires");

    view.clearTimerNowForTest();
    view.stopTimer();
    return true;
}

(:test)
function delegateStartReleaseAfterSelectDoesNotCancelStart(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();
    var delegate = new $.KorfRefDelegate(view);

    delegate.onKeyPressedForTest(WatchUi.KEY_ENTER);
    Test.assert(!view.isRunning());

    delegate.onSelect();
    Test.assert(!view.isRunning());

    waitMs(350);
    delegate.onKeyReleasedForTest(WatchUi.KEY_ENTER);

    Test.assert(view.isRunning());

    view.stopTimer();
    return true;
}

(:test)
function delegateSelectAloneStartsAndPausesClock(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();
    var delegate = new $.KorfRefDelegate(view);

    delegate.onSelect();
    Test.assert(view.isRunning());
    Test.assertEqualMessage("", view.statusLineLabel(), "clock should not show pause timer while running");

    delegate.onSelect();
    Test.assert(!view.isRunning());
    Test.assertEqualMessage("0:00", view.statusLineLabel(), "second select should pause and show pause timer");

    view.stopTimer();
    return true;
}

(:test)
function delegateHomeScoreRawReleaseThenNextPageDoesNotDoubleCount(logger as Test.Logger) as Lang.Boolean {
    var view = new $.KorfRefView();
    var delegate = new $.KorfRefDelegate(view);

    delegate.onKeyPressedForTest(WatchUi.KEY_DOWN);
    delegate.onKeyReleasedForTest(WatchUi.KEY_DOWN);
    Test.assertEqualMessage("1-0", view.scoreSummary(), "raw down release should add one home goal");

    delegate.onNextPage();
    Test.assertEqualMessage("1-0", view.scoreSummary(), "next-page callback for the same press must not add another home goal");

    view.stopTimer();
    return true;
}

(:test)
function delegateAwayScoreRawReleaseThenBackDoesNotDoubleCount(logger as Test.Logger) as Lang.Boolean {
    var view = new $.KorfRefView();
    var delegate = new $.KorfRefDelegate(view);

    delegate.onKeyPressedForTest(WatchUi.KEY_LAP);
    delegate.onKeyReleasedForTest(WatchUi.KEY_LAP);
    Test.assertEqualMessage("0-1", view.scoreSummary(), "raw lap release should add one away goal");

    delegate.onBack();
    Test.assertEqualMessage("0-1", view.scoreSummary(), "back callback for the same press must not add another away goal");

    view.stopTimer();
    return true;
}

(:test)
function periodResetClearsPauseTimer(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.toggleRunning();
    view.toggleRunning();

    waitMs(1100);

    logger.debug("pause label before reset = " + view.statusLineLabel());
    Test.assertNotEqualMessage("", view.statusLineLabel(), "pause timer should be visible before reset");

    view.resetCurrentPeriod();
    Test.assertEqualMessage("30:00", view.periodTimeLabel(), "period timer should reset to the full period length");
    Test.assertEqualMessage("", view.statusLineLabel(), "pause timer should be hidden after reset");

    view.toggleRunning();
    Test.assertEqualMessage("", view.statusLineLabel(), "status line should stay blank after starting again");

    view.toggleRunning();
    Test.assertEqualMessage("0:00", view.statusLineLabel(), "pause timer should restart from zero after reset");

    view.stopTimer();
    return true;
}

(:test)
function pauseRunningCadenceIgnoresWalkingAndDetectsRunning(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    Test.assertEqualMessage(false, view.pauseRunningCadenceDetectedForTest(1000, 100, 3000, 110), "running cadence should wait for the full window");
    Test.assertEqualMessage(false, view.pauseRunningCadenceDetectedForTest(1000, 100, 5000, 109), "nine steps in four seconds should not alert");
    Test.assertEqualMessage(true, view.pauseRunningCadenceDetectedForTest(1000, 100, 5000, 110), "ten steps in four seconds should alert");
    Test.assertEqualMessage(false, view.pauseRunningCadenceDetectedForTest(1000, 100, 5000, 95), "step counter reset or rollover should not alert");

    view.resetPauseRunningCadenceForTest(1000, 100);
    Test.assertEqualMessage(false, view.pauseRunningCadenceSampleForTest(5000, 105), "walking cadence should not alert");
    Test.assertEqualMessage(true, view.pauseRunningCadenceSampleForTest(9000, 115), "running cadence after a walking window should alert");

    return true;
}

(:test)
function resetCurrentPeriodStopsMatch(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.toggleRunning();
    Test.assert(view.isRunning());
    Test.assert(view.isInMatch());

    view.resetCurrentPeriod();

    Test.assert(!view.isRunning());
    Test.assert(!view.isInMatch());
    Test.assertEqualMessage("30:00", view.periodTimeLabel(), "reset should restore period time");
    Test.assertEqualMessage("", view.statusLineLabel(), "reset should clear status");

    return true;
}

(:test)
function releaseGuardConsumesDuplicatesUntilItExpires(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.ignoreNextStartRelease();
    Test.assert(view.consumeIgnoredStartRelease());
    Test.assert(view.consumeIgnoredStartRelease());

    view.ignoreNextStartRelease();
    waitMs(1300);
    Test.assert(!view.consumeIgnoredStartRelease());
    Test.assert(!view.consumeIgnoredStartRelease());

    return true;
}

(:test)
function menuSelectionConsumesStartRelease(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    Test.assert(!view.consumeIgnoredStartRelease());

    view.ignoreNextStartRelease();
    Test.assert(view.consumeIgnoredStartRelease());
    Test.assert(view.consumeIgnoredStartRelease());

    view.toggleRunning();
    Test.assert(view.isRunning());

    view.ignoreNextStartRelease();
    Test.assert(view.consumeIgnoredStartRelease());
    Test.assert(view.isRunning());

    view.stopTimer();
    return true;
}

(:test)
function timeoutsAndSubstitutionsAreCapped(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();

    view.addTimeout($.TEAM_HOME);
    view.addTimeout($.TEAM_HOME);
    Test.assertEqualMessage("2/2 geregistreerd", view.timeoutLabel($.TEAM_HOME), "home time-outs should reach the cap");

    view.addTimeout($.TEAM_HOME);
    Test.assertEqualMessage("2/2 geregistreerd", view.timeoutLabel($.TEAM_HOME), "home time-outs should stay capped");
    Test.assertEqualMessage("Max TO thuis", view.statusLineLabel(), "capped home time-out should explain the limit");

    var substitutions = 0;
    while (substitutions < 8) {
        view.addSubstitution($.TEAM_AWAY);
        substitutions++;
    }

    Test.assertEqualMessage("8/8 geregistreerd", view.substitutionLabel($.TEAM_AWAY), "away substitutions should reach the cap");

    view.addSubstitution($.TEAM_AWAY);
    Test.assertEqualMessage("8/8 geregistreerd", view.substitutionLabel($.TEAM_AWAY), "away substitutions should stay capped");
    Test.assertEqualMessage("Max W uit", view.statusLineLabel(), "capped away substitution should explain the limit");

    return true;
}

(:test)
function expiredPeriodsAdvanceAndFinalPeriodFinishesMatch(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();
    view.applyPreset(2, 25);
    view.setTimerNowForTest(1000);
    view.toggleRunning();
    view.setTimerNowForTest(1501000);
    view.onTick();

    Test.assertEqualMessage("1/2 0:00", view.periodStateSummary(), "first period should expire");
    view.handlePeriodHold();
    Test.assertEqualMessage("2/2 25:00", view.periodStateSummary(), "hold should prepare the next period");
    Test.assert(view.isInMatch());

    view.toggleRunning();
    view.setTimerNowForTest(3001000);
    view.onTick();
    view.handlePeriodHold();

    Test.assert(!view.isRunning());
    Test.assert(!view.isInMatch());
    Test.assertEqualMessage("Wedstrijd afgelopen", view.statusLineLabel(), "last period should finish the match");
    view.clearTimerNowForTest();
    return true;
}

(:test)
function newMatchAndPresetAreUndoBoundaries(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();
    view.addGoal($.TEAM_HOME);
    view.newMatch();
    view.undoLast();
    Test.assertEqualMessage("0-0", view.scoreSummary(), "new match must not restore an old score");
    Test.assertEqualMessage("Niets te herstellen", view.statusLineLabel(), "new match should clear undo history");

    view.addGoal($.TEAM_AWAY);
    view.applyPreset(4, 10);
    view.undoLast();
    Test.assertEqualMessage("0-0", view.scoreSummary(), "preset must not restore an old score");
    Test.assertEqualMessage("Niets te herstellen", view.statusLineLabel(), "preset should clear undo history");
    return true;
}

(:test)
function transientMessageSurvivesSystemTimerRollover(logger as Test.Logger) as Lang.Boolean {
    var view = newKorfRefViewForTest();
    view.setTimerNowForTest(2147483000);
    view.addGoal($.TEAM_HOME);
    view.setTimerNowForTest(-2147483000);
    Test.assertEqualMessage("Doelpunt thuis", view.statusLineLabel(), "message deadline should cross timer rollover");
    view.clearTimerNowForTest();
    return true;
}

(:test)
function restoredRunningMatchReturnsPaused(logger as Test.Logger) as Lang.Boolean {
    var original = newKorfRefViewForTest();
    original.addGoal($.TEAM_HOME);
    original.toggleRunning();
    var state = original.stateForPersistence();
    state[:recordingExpected] = false;

    var restored = newKorfRefViewForTest();
    restored.restoreState(state);
    Test.assert(!restored.isRunning());
    Test.assert(restored.isInMatch());
    Test.assertEqualMessage("1-0", restored.scoreSummary(), "score should survive suspension");
    Test.assert(restored.isPauseTimerVisibleForTest());
    original.stopTimer();
    restored.stopTimer();
    return true;
}
