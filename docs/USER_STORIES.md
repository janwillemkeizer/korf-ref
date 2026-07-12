# User stories and regression traceability

This document is the functional contract for Korf Ref. Every implemented
feature has a stable story identifier and a link to its automated or manual
verification. GUI scenario identifiers refer to `scripts/run-gui-tests.sh`;
unit-test names refer to `source/KorfRefPauseTimerTest.mc`.

## Match and clock

| ID | User story | Acceptance criteria | Regression coverage |
|---|---|---|---|
| US-MATCH-01 | As a referee, I want to select 2 x 30, 2 x 25 or 4 x 10 minutes so the clock matches the competition format. | Selecting a preset resets the match, preserves the selected label and starts at period 1. | GUI-PRESETS; `initialStateAndSetupLabels`, `applyPresetAndNewMatchResetMatchState` |
| US-MATCH-02 | As a referee, I want START/STOP to start, pause and resume the match clock. | The countdown runs only in the running state and resumes from the paused value. | GUI-CLOCK; `delegateSelectAloneStartsAndPausesClock` |
| US-MATCH-03 | As a referee, I want a prominent increasing pause timer so I can see how long play has been stopped. | The secondary timer appears only after the match starts and while the main clock is stopped. | GUI-CLOCK; `pauseTimerAppearsOnlyWhileMatchIsPaused`, `pauseTimerUsesProminentClockRenderLayout` |
| US-MATCH-04 | As a referee, I want to reset the current period with a held START/STOP press. | The main and pause clocks reset, running stops and no duplicate select callback restarts the clock. | GUI-CLOCK; `periodResetClearsPauseTimer`, `resetCurrentPeriodStopsMatch` |
| US-MATCH-05 | As a referee, I want extra time to count upward after the period clock reaches zero. | The main clock remains at 0:00 and the secondary timer continues upward. | GUI-PERIODS; `periodExpiryStartsExtraTimeTimer` |
| US-MATCH-06 | As a referee, I want to prepare the next configured period after extra time. | A held START advances the period, restores its full duration and preserves match counters. | GUI-PERIODS; `expiredPeriodsAdvanceAndFinalPeriodFinishesMatch` |
| US-MATCH-07 | As a referee, I want the final period to finish the match and its FIT recording. | A held START after the final expired period shows the finished state and stops the activity lifecycle. | GUI-PERIODS; `expiredPeriodsAdvanceAndFinalPeriodFinishesMatch` |
| US-MATCH-08 | As a referee, I want a new match action so all match counters return to zero without changing the selected preset. | Score, counters, period and undo history reset; old state cannot be restored. | GUI-NEW-MATCH; `applyPresetAndNewMatchResetMatchState`, `newMatchAndPresetAreUndoBoundaries` |

## Score and corrections

| ID | User story | Acceptance criteria | Regression coverage |
|---|---|---|---|
| US-SCORE-01 | As a referee, I want DOWN to add a home goal and BACK/LAP to add an away goal. | Exactly one goal is recorded per physical press, including devices that emit raw and behavior callbacks. | GUI-SCORE; `goalsIncrementDecrementAndClampAtZero`, `delegateHomeScoreRawReleaseThenNextPageDoesNotDoubleCount`, `delegateAwayScoreRawReleaseThenBackDoesNotDoubleCount` |
| US-SCORE-02 | As a referee, I want a double press to correct a scoring mistake quickly. | The selected team is reduced by one and never below zero. | GUI-SCORE; `goalsIncrementDecrementAndClampAtZero` |
| US-SCORE-03 | As a referee, I want to undo recent actions in reverse order. | Undo restores the previous snapshot, keeps at most five actions and cannot cross a new-match or preset boundary. | GUI-SCORE, GUI-NEW-MATCH; `undoRestoresActionsInReverseOrder`, `undoKeepsOnlyLastFiveActions`, `newMatchAndPresetAreUndoBoundaries` |

## Match administration

| ID | User story | Acceptance criteria | Regression coverage |
|---|---|---|---|
| US-ADMIN-01 | As a referee, I want to add and correct home and away time-outs. | Counts remain between 0 and 2 per team and limit attempts explain the constraint. | GUI-TIMEOUTS; `timeoutCountersIncrementDecrementClampAndCap`, `timeoutsAndSubstitutionsAreCapped` |
| US-ADMIN-02 | As a referee, I want to add and correct home and away substitutions. | Counts remain between 0 and 8 per team and limit attempts explain the constraint. | GUI-SUBSTITUTIONS; `substitutionCountersIncrementDecrementClampAndCap`, `timeoutsAndSubstitutionsAreCapped` |
| US-ADMIN-03 | As a referee, I want the most relevant menu actions first during a match. | Setup appears first before play; time-outs and substitutions appear first after play starts. | GUI-MENU; menu ordering is asserted through visible native menu items. |

## Activity recording and lifecycle

| ID | User story | Acceptance criteria | Regression coverage |
|---|---|---|---|
| US-ACTIVITY-01 | As a referee, I want a FIT activity to start with the first match-clock start. | One generic `Korf Ref` session starts, GPS and heart-rate listeners are enabled and recording continues through match pauses. | GUI-ACTIVITY verifies the session controls; FIT sensor contents require MANUAL-WATCH-01. |
| US-ACTIVITY-02 | As a referee, I want to save or discard the current activity explicitly. | Save and discard show confirmation; failures retain the session so the operation can be retried. | GUI-ACTIVITY; API failure/retry requires MANUAL-WATCH-02 because the simulator cannot force storage failure reliably. |
| US-ACTIVITY-03 | As a referee, I want new match, match completion and app exit to finalize an open activity safely. | Finalization is idempotent and does not leave the recording object or sensors active after success. | GUI-PERIODS, GUI-NEW-MATCH, GUI-ACTIVITY, GUI-EXIT |
| US-LIFECYCLE-01 | As a referee, I want an interrupted app to restore my match without losing score or match time. | Suspend persists serializable state; resume restores the match paused and reacquires an expected recording. | `restoredRunningMatchReturnsPaused`; MANUAL-WATCH-03 validates real task-switcher behavior. |

## Device-specific safety and feedback

| ID | User story | Acceptance criteria | Regression coverage |
|---|---|---|---|
| US-SAFETY-01 | As a referee, I want duplicate hardware callbacks suppressed so one press performs one action. | Raw key and behavior callback order cannot double-score or double-toggle; all menu-return callbacks are ignored during the release window. | GUI-SCORE plus all menu scenarios; delegate and release-guard unit tests |
| US-SAFETY-02 | As a referee, I want timers to remain correct across `System.getTimer()` rollover. | Negative timer values do not hide timers and elapsed windows remain functional across rollover. | `pauseTimerStaysVisibleAfterSystemTimerRollover`, `transientMessageSurvivesSystemTimerRollover` |
| US-SAFETY-03 | As a referee, I want an alert if I appear to be running while the match clock is paused. | Ten or more steps in the configured four-second window trigger one alert; walking and step resets do not. | `pauseRunningCadenceIgnoresWalkingAndDetectsRunning`; MANUAL-WATCH-04 validates sensor behavior. |
| US-DEVICE-01 | As a referee, I want the scoreboard to remain usable on supported watch sizes. | Coordinates scale from the 240 px reference layout and every declared product builds successfully. | Multi-device production build matrix in `README.md`; GUI regression remains anchored to Fenix 6s. |

## Regression set identifiers

| GUI ID | Scenario output label |
|---|---|
| GUI-SCORE | `scoreboard, correction, and undo` |
| GUI-CLOCK | `running, pause, resume, and reset` |
| GUI-PERIODS | `period expiry, next period, and match completion` |
| GUI-TIMEOUTS | `timeout counters, limits, and corrections` |
| GUI-SUBSTITUTIONS | `substitution counters, limits, and corrections` |
| GUI-PRESETS | `presets` |
| GUI-NEW-MATCH | `new match and undo boundary` |
| GUI-ACTIVITY | `activity status, save, and discard` |
| GUI-MENU / GUI-EXIT | `menu visibility and exit` |

The GUI regression uses a dedicated six-second-period build and semantic OCR
assertions. It does not replace focused Monkey C tests or physical-watch tests.
