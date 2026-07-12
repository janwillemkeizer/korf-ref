# Researched referee use cases

This backlog is based on the [IKF Rules of Korfball 2024](https://korfball.sport/wp-content/uploads/2024/05/The-Rules-of-Korfball-2024.pdf).
Section and printed-page references below refer to that document. Competition
regulations can override formats, so rule-driven values should be configurable.

## Recommended next features

### P0 - Timeout workflow with 50- and 60-second alerts

**Story:** As a referee, I want starting a registered time-out to launch a
one-minute timer, warn me at 50 seconds and alert again at 60 seconds so teams
retake their positions and play resumes on time.

IKF section 5.8 says a time-out lasts one minute, the referee whistles after 50
seconds and play should restart within 60 seconds (printed page 14). The current
app counts registered time-outs but does not manage this operational timer.

**Implementation direction:** Make `register time-out` and `start time-out`
separate actions; reuse the secondary timer area; provide distinct vibration
patterns at 50 and 60 seconds; prevent a second active time-out until play has
restarted.

### P0 - Injury-treatment timer

**Story:** As a referee, I want a one-minute injury-treatment timer so I know
when the injured player must continue safely, leave, or be substituted.

IKF section 5.10 allows one minute of assessment/treatment starting when the
medical attendant reaches the player (printed page 16).

**Implementation direction:** Add an injury timer independent of team counters,
with start/cancel/complete actions and a strong one-minute alert. Do not infer
medical fitness; the watch only measures elapsed rule time.

### P0 - Cards and four-minute exclusion tracking

**Story:** As a referee, I want to record yellow and red cards by team and person
role, including the four-minute real-playing-time exclusion, so I do not lose
disciplinary state during a busy match.

IKF section 7.6 defines informal warnings, yellow cards, second-yellow plus red,
direct red cards, and four minutes of real playing time for several yellow-card
consequences (printed pages 30-31).

**Implementation direction:** Store team, optional shirt number/role, card type,
match-clock timestamp and exclusion time remaining. Count exclusion time only
while the match clock runs. Warn shortly before eligibility returns. Treat
personal identifiers as local match data and clear them with the match.

### P0 - Zone-change reminder after every two goals

**Story:** As a referee, I want a distinct vibration after every second goal so I
remember the required zone and role change.

IKF section 5.6 requires players to change zones and roles after every two goals
(printed page 14).

**Implementation direction:** Trigger on total score 2, 4, 6, and so on; suppress
or reverse the reminder correctly when a goal is corrected; show a short
`Wissel zones` message without blocking score entry.

### P1 - Golden-goal and penalty-shootout mode

**Story:** As a referee, I want an explicit tie-break workflow so a drawn match
can move into golden goal and, if necessary, an ordered penalty shootout.

IKF section 5.3 specifies a ten-minute golden-goal period that ends on the first
decisive goal, followed by penalty shots if still tied (printed pages 12-13).

**Implementation direction:** Make tie-break rules a competition-profile option;
track the golden-goal possession/start state; finish automatically on the
decisive goal; add alternating penalty results and sudden-death comparison.

### P1 - Event timeline and post-match summary

**Story:** As a referee, I want every score correction, time-out, substitution,
card, period transition and injury interval timestamped so I can reconcile the
match report after the final whistle.

The rules distribute responsibility across referee, jury, timekeeper and
scorekeeper (sections 4.7-4.10, printed page 11). A local audit trail reduces
memory burden but should not claim to replace the official record.

**Implementation direction:** Replace anonymous undo snapshots with typed events;
render a compact recent-events view; export only if a privacy-safe and reliable
phone workflow is later added.

### P1 - Configurable competition profiles

**Story:** As a referee, I want saved presets for period length/count, time-out
limits, substitution limits and tie-break rules so the same app supports local,
youth and international formats.

**Implementation direction:** Use Connect IQ app properties for defaults and a
small on-watch selector. Keep an IKF profile but do not hard-code every
competition to international limits.

## Conditional or lower-priority assistants

### Shot-clock observer

IKF section 6.16 defines a 25-second attack-zone clock and detailed start,
reset, stop and resume cases (printed pages 23-24). The referee is responsible
for checking correct operation, while the official operator controls the clock.
A watch mirror/check timer may help in venues without equipment, but it should
be opt-in and clearly labelled as an assistant, not the official shot clock.

### Four-second free-pass preparation cue

IKF section 7.4 gives defenders four seconds during free-pass preparation and
then allows no more than four seconds for the taker after the whistle (printed
pages 27-28). A vibration cue could help training or low-level matches, but
starting it for every free pass may demand too much button interaction from the
referee. Prototype only after timeout, injury, cards and zone reminders.

### Possession and restart reminder

The rules define throw-offs at each period and after goals, plus possession
handling around technical breaks. Recording the next restart team could prevent
confusion after long stoppages. It should remain a one-action toggle with clear
home/away color coding.

## Product boundaries

- Do not replace the official jury, timekeeper, scorekeeper or shot-clock
  operator where competition rules require them.
- Do not provide medical decisions; only elapsed injury-treatment time.
- Keep disciplinary personal data local by default.
- Any new shortcut must be validated on physical watches because button holds
  and duplicate raw/behavior callbacks differ from the simulator.
