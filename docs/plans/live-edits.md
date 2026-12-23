# Changing a workout while it's under way

**Status: design agreed after three panels (storage, API, phone, training, timing): no blockers left.** Ships in 26.52.4.

What the owner asked for, in their words: "everything should be able to be
added in realtime to a workout"; "can't you propose multiple changes at
once?"; "when you make a change to the workout it can't include the change to
the programme if you want it to. like i'm changing this workout for good
including this and all future workouts"; "5 sets but with a timer on each rep
to stay consistent"; "the tempo thing can go". And: editing must be truly
easy, by hand and through an assistant. Assistants' feedback is in §7.

## 1. Where it stands

- The core already accepts one `ChangeProposed` with several `ops` (programme
  first, then the workout under way: `Call::accept_change`), all or nothing,
  and later workout changes can name sets earlier ones make (`NewSets`).
- The MCP server sends one op at a time (`people::propose`), checks
  `edit_workout` against the programme as it is, and never tells assistants
  the new sets' names.
- A set in a workout can become AMRAP, never timed, on an interval or paced;
  those come only from the programme (`schemes`, `measure`).
- On the phone: a lift's page (`weight_adjust_sheet.dart`: weight, reps, sets,
  rest) and a set's page (`set_edit_sheet.dart`: weight, reps, rest, AMRAP).
  Nothing there reaches the programme.

## 2. One vocabulary for a set

| Field | Means |
|---|---|
| `weight_lb` | the weight |
| `reps` / `seconds` / `metres` | exactly one: what the set counts and its number. For a whole lift `reps` may be `[8, 12]` |
| `amrap` | as many (or as long) as they can; the number is the least |
| `rest_seconds` | after it; not with `every_seconds` |
| `every_seconds` | the next set starts this long after this one started (10 to 600), in place of rest |
| `rep_seconds` | the pace: a rep every this many seconds (1 to 30, halves allowed); reps only. Refused if count-in + reps x pace don't fit in `every_seconds` |
| `style` | `"pulse"` or `"one_and_quarter"`; left out: whole reps |

`null` turns `every_seconds`, `rep_seconds` or `style` off. Ranges are checked
when deciding as well as when folding.

### edit_workout

```jsonc
{ "user": "me", "keep": true, "why": "…",
  "changes": [
    { "add": "push_up", "sets": 1, "reps": 10, "amrap": true, "before": "curl" },
    { "adjust": "squat", "sets": 5, "reps": 5, "rep_seconds": 4 },
    { "swap": "barbell_row", "with": "cable_row" },
    { "set": "bench_press:last", "seconds": 30 } ],
  "edits": [ ], "replaces": "<change id>" }
```

- `sets` is **always the whole lift's working sets, done ones included**, as
  today: a number (1 to 20, else refused), or a list, one object a set from set
  1. A field an entry leaves out is as that set is planned now (`{}` changes
  nothing); fields beside the list are every entry's unless it says otherwise.
  Entries for done sets change nothing today and count for `keep`; a list
  shorter than what's done is refused.
- `add` still takes a list of keys; the fields are then each lift's.
- `swap`: the new lift takes the old one's place, group, sets, reps and rest;
  its own weight and progression; its own settings where the measure differs.
  Sets done stay with the old lift and the new one gets the rest: 2 of 5 done
  is 3 today and 5 kept. Kept, `workouts[t].lifts.<new>` gets those numbers and
  the old lift's entry goes. A lift already in the workout is refused.
- A loaded lift never done, added or swapped in with no `weight_lb`, finds its
  weight first (a ramp): `sets`, `reps`, `rest_seconds` hold for the sets after
  it and may be kept; anything per set is refused with "give weight_lb".
- `edits` are programme edits, permanent whatever `keep` says, made first;
  everything after is checked against the programme they leave.
- `keep`, on the call or on one change (which wins). A call's applies field by
  field to what can be kept, and the answer lists `kept` and `just_today` by
  field; on one change that can't all be kept it is refused, saying which field
  to send as its own change.
- `null` with `keep` writes an explicit off, so a pace set lower down doesn't
  come back. With `every_seconds` off, rest is the lift's own again; a rest for
  every lift leaves sets on an interval alone and says so.
- **Names:** `<lift>:<n>` / `<lift>:last`: the nth working set not taken out,
  from one shared function that the card and `get_history` (`"name"`) use too.
  Every kind that takes a set takes a name. An error lists the lift's sets.
- **Nothing is ignored:** a field a kind doesn't take, or of the wrong type, is
  refused, naming those it does. `tempo`: "gone: use rep_seconds".
- **One change waits at a time** for each sender *and* assistant. The next call,
  `edit_workout` or `set_program`, is read as if the waiting one were accepted
  (its sets have names), carries **all** of it forward, and says so
  (`builds_on`). A part that no longer applies (its set is done) is left out
  and listed in `dropped`. `program` and `from_user` start the programme half
  over, nothing else. `replaces` drops the waiting one instead, and with no
  `changes` withdraws it; if it was answered already, the answer says how.
  `discard` withdraws it too. `also_waiting` lists other assistants' changes.
  The withdrawal says what replaced it, so an Accept made offline of the first
  still counts, whole, and withdraws the second. The card shows both `why`s.
- `set_program` gains `starting_weights`; `log_set`/`fix_set` take `seconds`
  and `metres`; `get_history` shows unit, pace, interval and style.
- **The card** says it all: "Push-Up: added, 1 x 10+"; "Squat: 5 x 5, 4 s a
  rep"; "Bench Press set 3: 30 s". Two headings, rows never merged across them:
  *This workout* and *From now on, in Legs*.

## 3. How it's stored: no new fact, no rewrite

- `SetPlan`, `SetPlanned`, `ProposedSet`, `PlannedSet` gain what they lack of
  `measure`, `every_seconds`, `rep_seconds`, `style`.
- **An add with its own sets is one fact:** they go in the decision's existing
  `scheme_sets`. Differing exact weights need a `SetsPlanned` as well; that path
  is `all_or_none`, and `append_workout_mutations` stops discarding an add's
  error.
- `tempo`: no longer shown, offered, set or planned. The programme's field and
  the fold's copies stay, so stored documents open and re-encode as they were.
- A regenerated warmup takes the lift's measure, not its first working set's.

**What history reads.** A set is *off-measure* when its `measure` isn't the one
in its workout's recorded decision (none recorded: the lift's own), or it is a
pulse. Off-measure sets count as sets and toward muscles and recovery; never in
weight x reps, total reps, top set, max, records, hits and misses,
`on_miss`, "how was that", or achievements about weight or reps. A lift with
only those keeps an outcome that "says nothing": its date moves on, as a
deload's does. 1¼ and paced reps can raise a max, never lower it; pace is not
part of a progression's track.

## 4. "From now on"

**It keeps what this change says, never what the workout has become.** One core
function turns the lifts and fields *in this change or this Save* into named
programme edits (`workouts[t].lifts.squat.sets`, never a whole list). An
assistant's are worked out when it proposes, so the card is what happens; the
phone's at the tap.

| Changed | What is written, for the workout being done |
|---|---|
| Sets, reps that `cycle` or the lift's formula gives | refused, naming the progression |
| Sets, where the scheme's steps are all numbered | a new scheme with them |
| Sets, otherwise | that lift's `sets`. If a by-hand number for the lift has its own `sets`, which would win, they are cleared (`OverrideSet.clear_sets`: its weight, time and place in the history stay); the card says that is every workout |
| Reps inside its range, `double` and `estimated_max` | nothing: it goes on from what is done (`estimated_max`: is picked from the max); the answer says so, and an explicit `keep` is taken |
| Reps outside it | `double`, `estimated_max`: a range as wide from there; else (`linear`, `fixed`, `percent_of_max`, which work at the bottom of a range) the number, whenever it isn't the bottom already. The next weight then comes from the max at those reps, as when the range is changed by hand today |
| Rest, pace | that field |
| Sets that differ, AMRAP, an interval, a style, some timed | a scheme (below) |
| Every set timed, or a pulse | the scheme, and `progression: fixed` at that weight (in a deload, the weight before its cut) |
| Weight: `fixed` | its `weight_lb`, here; not in a deload, whose weight is already cut |
| Weight: any other | not kept: next time's goes from what is lifted, or from the max. An assistant is told so, field by field |
| Added, taken out, swapped, reordered, grouped, warmups off | `workouts[t]`'s exercises and groups; one added or swapped in, its `lifts` entry too |

**A scheme made this way says what it came from:** `schemes[x].like`, the scheme
the lift had (or `"straight"`). Sessions done either way are one way of doing
the lift, so a progression, its fails and a cycle's step carry on; nothing about
it is stored in the workout. The main run is `count: "rest"`, with reps left out
where they are the rule's and weights as fractions; an identical scheme from
the same root is reused. Taking the change back points the lift at its old scheme and leaves the
new one in the programme, so sessions done with it still count.

- `like` is one level deep: it names a root, never a scheme that has one itself
  (refused); a root the programme no longer has counts by its name.
- A programme set whole keeps the `like` schemes that history names, and may not
  reuse such a name for something else; ones neither history nor a lift names go.

If **any** phase sets that field for the lift, `phases[p].lifts.<lift>` of the
phase under way is written **as well as** the workout's, unless another phase
would lose its own numbers to the workout's: then only the phase's. A "deload now" that
is no phase of the programme's uses the phase it returns to, or none. Card and
page say which: "You're in Volume, so this changes squats in every workout until
it ends, then stays in Legs." / "… until it ends."

On the phone this is recorded as `ProgramEdited::Save` where that can say it,
else a whole `ProgramSet` (a scheme, a phase). Never kept: logging, notes, skipping, the rest running, the
end; and anything in a workout with no template. If the workout ends before
Accept, the whole change lapses, and the card and answer say so.

## 5. Pacing

- Start begins a 3 s count-in: outlined circle, "Get ready". Then it fills and
  counts reps; rep *n* is due at `start + lead + n x pace`, always from those
  absolute times: a late tick is skipped, never bunched.
- Reps logged: `clamp(floor((tap - start - lead + pace/2) / pace), 0, target)`,
  AMRAP not capped, whole ms; the phone's number wins; the same test vectors in
  Dart, Kotlin and Swift. At the target it holds the number until tapped.
- **A tap that would log no reps takes the start back**, in the count-in or just
  after it, except in the first second, when it is a double tap and does
  nothing. No new event: one `SetsPlanned` that takes the set out and puts it
  back, which every app folds as not started. The phone applies this to a
  watch's tap whichever kind it sends; the watch shows nothing until it answers.
- An AMRAP's count includes racking, so once done its circle asks "How many?"
  with a minus as well as the plus.
- It is taken back only if that set is still being lifted from the same start. A
  question passed over at Start doesn't come back.
- Lifting time includes the count-in, which is one constant in the core.
- The phone keeps its screen on from Start to the target, an AMRAP to the tap
  (10 minutes at most), and re-arms both on resume. The app says ticks
  need the screen on or a watch.
- One device buzzes: the watch tells the phone it is cueing this set (its id and
  start) when it arms, and the phone then only ticks for that set. Ticks are their own preloaded click,
  don't duck or stop music, and follow the sound setting.
- Wear OS: the ticks run in `WorkoutForegroundService` under one
  wakelock taken again at each tick for the pace + 2 s, let go when the set is
  done or gone; the face may dim and shows the target. Apple Watch: a strict
  `DispatchSourceTimer` in the workout session. The rest-end buzz uses it too.
- Snapshot *and* `WearAfterTap` gain `lifting_rep_ms`, `lifting_lead_ms`,
  `lifting_target_reps`, `lifting_open_ended`; `lifting_target_seconds` stays 0
  for a paced set; `wire_version` stays 1.
- A timed set's end is cued off screen and on the watch, and the Live Activity
  and notification count timed and paced sets down.

## 6. On the phone

A lift's page, top to bottom: weight; *Sets* | *Reps*; *Rest* | *Pace*; *As many
as you can*: Off, Last set, Every set; *Change one set* (its circles, tap one);
*Swap for…* (Easier and Harder first, then the picker); *Superset with…*;
*Remove*. A tap on the word *Reps* makes it *Seconds* (from 30, by 5), on *Rest*
makes it *Start every*. *Pace* is Off, and + starts it at 4 s, by halves; on, it
says "Ticks need this screen on, or a watch." A set's page is the same without
sets, one set, superset and swap.

- **The two save buttons are the choice**, pinned at the bottom: **Just today**
  and **From now on**. Unchanged: **Done**. No template, following a partner, a
  done set, or the flag (§8) off: **Save**. No switch at the end of the workout.
- What today's lift carries on by itself (a weight on `linear` and the like, reps
  inside the range): one **Save**. Nothing on the page can be kept: only **Just
  today**. A refused button is never offered.
- One line above the buttons, worked out before the tap, only when needed:

| Case | Line |
|---|---|
| Weight, where the plan goes from what is lifted | "Next time's weight goes from what you lift today, either way." |
| `percent_of_max`, `cycle`, a formula | "Next time's weight comes from your programme." With something else changed: "From now on keeps the pace. The weight is just for today." |
| A deload | "This is a lighter week, so the weight is just for today." |
| Reps inside the range | "Reps keep climbing from 10, up to 12." |
| Reps outside it | "From now on: 5 to 9 reps." |
| Reps inside it, `estimated_max` | "Next time's reps are picked from your max." |
| Every set timed, or a pulse | "From now on the weight stays at 225 lb until you change it." (no weight: "it stays at 30 s") |
| A by-hand number's sets cleared | "From now on changes its sets in every workout." |
| Sets or reps a cycle or formula gives | "Next time's sets and reps come from your programme." |
| A phase sets it | as §4 |

At most two, the one about other workouts first. Several things kept beside one
that isn't: "From now on keeps your other changes."


- Removing asks "Remove Squat?" with the same two. A drag says "New order for
  today." with **From now on**. Adding one lift shows "3 sets x 10", which
  opens to its options; that page's own two buttons add it.
- After From now on, for 8 s (until dismissed with a screen reader), clear of the
  bar's circle: "Squat changed from now on.", "Squat removed from now on.",
  "Cable Row replaces Barbell Row from now on.", "Push-Up added from now on.",
  "New order from now on.", with **Just today**. It takes back everything kept:
  the programme edits, by the opposite edits and never an old document,
  leaving today alone. After
  that, one row above End workout, only when something was kept: "Changed from
  now on", listing each with **Just today** beside it.
- Paced sets say "Go" and the last rep to a screen reader, each rep only at 2 s
  or slower. "Tap feel: none" doesn't silence pace buzzes.
- Following a partner, the question about leaving comes before anything is
  written, and only for lifts, order, supersets and number of sets.
- A circle reads "Set 2 of 5, 225 lb x 5, up next" to a screen reader, steppers
  have names, reduced motion has no drain, large text stacks the buttons.

## 7. From assistants' feedback

| Asked for | Doing |
|---|---|
| Starting weights with a programme | `starting_weights`, one Accept |
| The ramp stops short for strong lifters | `five_plus_factor` 1.35 and `max_rungs` 8, filled into the *workout's* rules when it starts (flag on, calibration untouched); `default.json` and stored workouts stay as they are. Only where a workout's rules carry the factor: once a rung is short the factor is dropped and the next is **at most** a step under the lightest failure; nothing loadable between it and a full rung settles from that rung. The walk and the simulator read the workout's own `max_rungs`, not the programme's |
| Come back from recent weights | `recent.weight`: the heaviest main set in the 28 days up to the lift's *last session*, any way it was done, no deloads, rungs or off-measure; `recent.reps`: the most at it; both 0 only if never done. `max_now`: the max after `time_off`. A resumed `linear`/`double`: the greater of its last weight cut once for time off, and what the max gives now |
| A set count for a workout | `workouts[x].settings`, above the lift's own and **below both phase levels** |
| Bands | `equipment: "band"`, treated as bodyweight: no plates, no "+lb"; one lift a band, linked |
| Easier and harder versions | `exercises[x].easier` / `harder`; no self-links or unknown keys |
| 1¼ reps, pulses | `style` |

## 8. Getting it out

An app before 26.52.4 answers Accept itself and drops fields it doesn't know,
and refuses a whole batch holding `band`. So a flag the server sends
(`GetUserResponse.set_options`, on when `MIN_APP_VERSION` is 26.52.4 or later, or
unset as on a local backend; nothing else to switch) holds everything new: the assistants' new words, "From now
on", pace, seconds and intervals by hand, `band`. 26.52.4 *reads* all of it
from the start.

While it is off, `tools/list`, the instructions and the guide are as they were
plus what is on from the start, `tempo` is still taken, and a new word is refused:
"`rep_seconds` isn't available yet". Names, carrying
forward, `replaces`, refusing unknown fields and `starting_weights` (sent as
today's weight changes) don't need the phone and are on from the start. Old
forms keep working after, and the text that says a workout's changes never
reach the programme goes, with "1 x 10+ push-ups", "5 x 5 at 4 s from now on",
a swap and a superset as the examples.

1. The server, flag off. 2. Each store as soon as it approves. 3. Both live:
`MIN_APP_VERSION` 26.52.4, which turns the flag on.

The flag is checked in one place, the core's `Call`, and only for *writing
something new*: accepting a change and keeping what a programme already holds
pass, and neither the fold nor `validate` looks at it. `replaced_by` is written
only with it on; before that the next call waits beside the first, as now.

Tests to have: new events with the new fields stripped lay out the same set
ids; keep then keep, keep then `set_program`, and the reverse; every row of §4;
pacing vectors; a 26.52.3 core reading a flag-off server's events.
