# Programmes 2.0: settings in layers, phases over time

**Status: building.** Replaces classes, named progressions and per-lift
`params` with one bag of settings set at a few levels, and adds phases.
A 2.0 release: stored programmes are rewritten (`core/src/rewrite.rs`) and
`MIN_APP_VERSION` goes to 26.51.0 (the release that carries it) with it. The design was reviewed by four
panels; the explainer is the artifact "Layered programmes".

## The model

1. A programme is a list of workouts, each listing its lifts (or supersets)
   with sets, reps, rest, warmups and how they progress.
2. A lift has its usual settings; a phase can change them, and a workout can
   do it differently ("1×20 at 50% of max here"), which wins over both.
3. Each lift has one max: a lift progresses from its last session done the
   same way (same progression, reps and set layout), and a lift set to a
   percent of max follows the max instead.
4. Phases ("Volume 4 weeks, Strength 3, Deload 1") run in order and repeat,
   counting only calendar weeks you trained, so a missed week pauses them; a
   deload scales everything down and doesn't count toward progress.

## Settings

One bag, every field optional, the same at every level:

```json
{ "sets": 3, "reps": [6, 10], "rest_seconds": 180, "warmups": true,
  "progression": { "kind": "double", "increment_lb": 0, "rep_step": 1 },
  "scheme": "straight" }
```

- `reps`: a number (`5`) or a range (`[6, 10]`).
- `progression`: inline, no names. Kinds: `estimated_max`, `fixed
  {weight_lb}`, `linear {increment_lb, deload_after_fails, deload_factor}`,
  `double {increment_lb, rep_step}`, `cycle {steps: [{sets, reps,
  fraction}]}`, `formula {...}`, `percent_of_max {fraction}`. Reps and sets
  come from the settings; `linear` and `fixed` use the low end of `reps`.
  A cycle step's sets/reps and a formula's outputs win over the settings.
- `scheme`: a name in `schemes` (`straight` built in).

Levels, each field from the first that sets it:

1. the lift in this workout (`workouts[x].lifts.<key>`): "different here"
2. the running phase, for this lift (`phases[p].lifts.<key>`)
3. the running phase, for every lift (`phases[p].settings`)
4. the lift's usual settings (`exercises[key].settings`)
5. the programme's `defaults` (every field set)

A running phase's `scale` (a deload's ×0.6) multiplies the planned weight
last, whatever level set the rest.

## Progression

- One max per lift, walked from every session.
- A **track** is a lift plus its resolved progression kind, rep range and
  scheme. Linear, double, cycle and formula read their own track's last
  session; a new or resumed track starts from what the max gives at its reps
  (a resumed one from the higher of that and its own last weight).
- A **percent of max** session raises the max only on more than it asked
  (reps past the target, or a reps-left answer); a full hit holds it; a miss
  below 80% of max holds it; no estimate reads more than 12 reps.
- A session planned at a phase scale below 1 moves neither the max nor any
  track, but counts as having done the lift (time off).
- Hand-set numbers (`OverrideSet`) are laid out by the lift's scheme.
- Validation refuses percent of max work nobody can do (90% × 10).

## Phases and time

- `phases: [{id, name, weeks, scale?, settings, lifts}]`, in order, repeating.
- `PhaseStarted {phase_id, utc_offset_seconds, resume?}` anchors the
  position: written when phases start, on "start this phase now", and on
  "deload now" (a detour with `resume: {phase_id, weeks_done}`). The offset
  is stored so every reader counts the same weeks.
- A week is a calendar week, Monday first, in the stored offset, with at
  least one workout started in it; weeks with none pause the phase. Which
  phase and week is computed when asked (`now_ms`), never in the fold.
- "Deload now" uses the programme's first phase with a scale below 1, or
  `deload` (`{weeks: 1, scale: 0.6}`) when it has none; it replaces the next
  scheduled deload and returns after its weeks, or two calendar weeks at
  most.
- Each decision records `phase_id` and `scale`.

## In the app

- One settings sheet for the programme, a phase, a lift and a lift in a
  workout: inherited values grey, a dot and Reset where set here; from a
  workout, "Different in this workout".
- Programme page: a strip of phases sized by weeks with a "you are here"
  pin; tap a phase for its settings, start it now. Workouts below.
- Home: "Strength · week 2 of 3" inside the suggestion. A lift a phase
  changed carries the phase's tag in the workout; tapping it explains
  ("3×3 from Strength, usually 5×5") and offers Deload now.

## Left out

Nested blocks, weeks inside phases, a 5/3/1 training max, GZCLP stages,
"80% of another workout's weight", tempo as a setting, repeat-a-phase,
holding a week, automatic deload suggestions.
