# Muscles, exercises and muscle groups

An exercise says which **small muscles** it works. Sets are counted for each
of those. A **muscle group** is only the person's way of looking at them.

> **Switched on by the server, account by account.** An account counts this
> way from the moment an event of its own says so: an empty
> `MuscleGroupsOrdered`, which the server writes into every account once it is
> switched (`ServerDb::switch_to_small_muscles`), and into each new one as it
> signs up. That event is all a phone or the server folds by, so both always
> have the same account, and a phone keeps no setting: offline, signed out or
> with two accounts on it, each account says for itself. Until it is there,
> nothing of the kinds below is written (`Account::too_new_for`), the
> programme's own `muscles` count the sets, and only the 235 exercises it had
> are offered.
>
> **The switch is `SMALL_MUSCLES=1`** (`deploy/servers/production/schlift.env`).
> It does nothing while `MIN_APP_VERSION` lets in an app from before
> `SMALL_MUSCLES_FROM` (`src/server/support.rs`): such an app would drop what
> it can't read, and has no words for an exercise it lacks. So the two are
> raised together, once both stores have that version. It can't be taken back:
> before the first account is told, the database keeps that it was switched
> (`small-muscles` in `ledger_rewrites`), and from then on the server counts
> so and lets in nothing before `SMALL_MUSCLES_FROM`, whatever its settings
> say; it logs an error if they disagree
> (`server::settle_small_muscles`). No build from before can be put back on
> that database either (`deploy/puller/release.sh`).
>
> **Nothing is rewritten, and nobody waits.** The server answers first and
> tells the accounts after. One that can't be written in time is logged and
> left for the next start; it goes on counting the old way, soundly, until
> then. [How to rehearse it, and to see it finished](../releasing.md#switching-on-small-muscles).
>
> **A body with a letter.** A body was "m" or "f" before it was a number from F
> to M. Until an account is switched, a phone writes the nearest letter beside
> the number, for a second device whose app knows no other. As the account's
> first word of small muscles folds, the letter goes and the number stays.
> Events already stored keep theirs, which is read for good: "m" with no
> number is 1, anything else is its number (`BodyFigureConfig::from_f_to_m`).
>
> **What a phone did before it heard is all there.** A programme it sends from
> before the switch is read as the changes it makes to the one it was made
> from, and those are laid on the account (`Account::set_from_before`).
> A programme of the old schema that holds a field added since is refused: what
> one may hold is a list, `fields_before.txt` (`program/fields.rs`).
> Two phones can also leave a name of something gone: one deletes a lift or a
> scheme, the other plans with it. The fold brings it back as the log last had
> it, or drops the name (`core/src/account/mend.rs`), so the programme they
> make together is always one that can be edited. A lift the log never had is
> a newer app's: its name stays.
> `core/tests/api/builds.rs` puts the switch at the start, in the middle and at
> the end of every test's events (see [testing](testing.md)).
> `schlift ledger small-muscles <copy>` tells a copy of real accounts and says
> what changes in each, writing nothing; `schlift ledger switch <copy>` makes
> the switch on it.

## The files

| File | Holds |
|---|---|
| `core/programs/muscle_parts.json` | The 92 small muscles: id, plain and anatomical name, region, whether it is deep, `size`, `recovery_hours` |
| `core/programs/muscle_groups.json` | The 20 standard groups, every muscle an exercise works in one of them: id, names, muscles, whether they aim for it to begin with (`on_home`), and which of its muscles are only `helpers` |
| `core/programs/search.json` | The lifts most people do, most first (what a list without a word begins with), what else people type for one, and each movement with every kind of equipment (`ways`: what is offered in an exercise's place; `instead`: the lifts with an order of their own) |
| `core/programs/fields_before.txt` | Every field a programme of the old schema may hold, as the apps let in read it (26.52.10): never added to |
| `core/programs/exercises.json` | The built-in exercises, each with `trains` (muscle id to 1, 0.5 or 0.25 of a set), its settings, words and other names. A variation names its base (`variation_of`) and says only what differs |

Ids and keys are permanent: they are stored. Tests hold the lists
(`core/tests/testdata/muscle_part_ids.txt`, `exercise_keys.txt`); one is
added, never renamed or removed. `exercise_muscles.txt` holds what every
exercise works, whole, so a change to a base shows each variation it moves,
and `plan_weeks.txt` what a week of each ready-made plan comes to.
`UPDATE_CATALOGUE=1 cargo test -p schlift-core` writes them again. Where an
amount isn't what was reviewed for the first 235,
`group_credit_differences.json` has the reason.

## What is stored

- **Programme** (`schlift.program/v3`): the person's own exercises whole, and
  of a built-in one only the fields they changed. Correcting the app's
  exercise corrects everyone's who hadn't changed it. No groups. `recovery`
  may hold a person's own hours for a muscle.
- **`ExerciseEdited`**: the fields one change to an exercise names, laid on
  the exercise as it is by then; `trains` is replaced whole.
  `OwnExerciseRemoved` takes away one of the person's own.
- **`MuscleGroupEdited`, `MuscleGroupRemoved`, `MuscleGroupsOrdered`**: the
  same of groups. A group of the person's own has an id that starts `my_`, so
  it is never one of the app's or a muscle's. An edit to a group that has gone
  does nothing.
- How a lift is done (its `settings`) is the programme's too: a change to one
  also records a `ProgramSet`, the version to go back to. What an exercise
  *is* makes no version.

Nothing is recorded about muscles when a set is done. Volume, recovery and
completion are worked out from the sets each time, so putting an exercise's
muscles right changes what past weeks show, and nothing else: no workout, no
weight, and no achievement already earned (weeks up to eight
after an account was switched are met if either way of counting meets them:
`COUNTED_BOTH_WAYS_MS` in `core/src/gym_stats.rs`).

An account from before is read as one that counts this way
(`core/src/program/before.rs`) as it folds; its events stay as they are. A
group of the person's own becomes a group of real muscles, an exercise whose
groups they had changed gives each group's amount to the group's main muscles,
and hours they had set for a group go onto its muscles, the longer winning
where two groups share one.

## Completion

A group's target is sets a week: its own, or the programme's (10 to 20).

- A muscle is `min(1, sets this week / the target's low end)` complete.
- A group is the average of its muscles, each weighing its `size`.

So more of one muscle never makes up for another, and missing a big muscle
costs more than missing a small one. With a target of 10:

| Ten sets of | Group | Muscles | Completion |
|---|---|---|---|
| Cable external rotation | Back (size 70) | infraspinatus 12 and teres minor 3, whole | 15 / 70 = **21%** |
| Barbell row | Back | lats 26, middle traps 11 and rhomboids 8 whole; infraspinatus 12, lower traps 7, teres major 3 and teres minor 3 half | (45 + 12.5) / 70 = **82%** |
| Seated calf raise | Calves (size 78) | soleus 41 whole, the two gastrocnemius heads 24 and 13 a quarter | (41 + 9.25) / 78 = **64%** |
| Calf raise | Calves | all three whole | **100%** |

A set counts for a *group*, where one number is needed for an exercise, what
the group's most worked muscle gets.

**A week is met at 75%** (`WEEK_MET`), by the whole number everyone is shown
(`muscles::percent_done`), for the muscle streak and its
achievements only, over the standard groups that start on Home, but for
Adductors, at the standard target. Squats, lunges and hinges work only the
adductor magnus, 56% of that group, so asking for it would make hip adduction
a condition of every streak. A bar still fills to 100%. All of it would ask for whole
sets of every small muscle in the group: ten sets of rows, a good week for a
back, are 82%. At 80%, a push/pull/legs week done once (75%) and three full
body days (76%) wouldn't count for the back, which they work about as much
as a week can (98 and 90% as sets were counted before).

### Sizes

One unit is about 10 cm³ of one side. They only weigh a group's muscles
against each other; none is a measurement of the person.

- **Arms, shoulders, chest and lats**: Holzbaur, Murray, Gold and Delp 2007,
  *J Biomech* 40:742–749, Table 2 (young adults of both sexes).
- **Legs and glutes**: Handsfield and others 2014 (*J Biomech*), the eight
  young women, as set out in Montefiori and others 2020, *PLoS ONE*
  15(12):e0242973, Table 2.
- **Judgement**, with no measurement behind the number: the trunk (abs,
  obliques, spinal erectors, quadratus lumborum, serratus, intercostals), the
  neck, every part of the trapezius, the rhomboids, pec minor, gluteus
  minimus, the deep hip muscles, psoas, pectineus, popliteus, the toe muscles
  and the fibularis pair, the pelvic floor; and how the pecs, deltoids,
  triceps and biceps are split into their heads.

The two sources are of different people and aren't rescaled to each other, so
an arm muscle against a leg muscle is rough. No standard group mixes them.

### Groups that overlap

A muscle may be in any number of groups, and shows its own sets in each. The
suggestion must not aim at it twice: a workout is worth what it would add to
the completion of the groups on Home (`MuscleGroups::worth`), and each muscle
adds in one group only, the one it would move the most. Groups that share no
muscle just add up.

### The groups few lifts are for

Hip flexors, Shoulder stabilisers, Neck, and Shins & feet
(`muscles::FEW_LIFTS`) hold the muscles that have no place in the other
sixteen, by what they do:

- **Hip flexors** lift the thigh: psoas, iliacus, sartorius and the TFL, which
  works against the glutes rather than with them.
- **Shoulder stabilisers** hold the blade to the ribs and the arm in its
  socket: serratus anterior, subscapularis, coracobrachialis. None drives a
  press or a pull, so they aren't the back's or the biceps'.
- **Neck**, and **Shins & feet**: what moves the head, and the ankle and toes
  but for the calves.

They start off Home, so they are in no percentage, streak or suggestion until
someone aims for them. Four muscles are in none, as no exercise works them:
intercostals, serratus posterior inferior, popliteus, pelvic floor.

A group added later reaches everyone as their account is folded again, after
the groups they have and off Home. One of their own that is called the same
stays theirs (its id starts `my_`), beside the app's.

### Naming a group for an exercise

Saying `quads` for an exercise (the app's tick, an assistant's `trains.quads`)
means the group's main muscles: all it holds, but for a standard one's
`helpers`, small muscles few of its lifts work hard. What is stored is the
muscles. A later change to the group changes no exercise.

## Recovery

Each muscle has its own hours (`recovery_hours`, or the programme's own for
it). Its clock starts at a workout that gave it at least
`recovery.min_sets` counted sets (2), so a set or two of help doesn't put a
muscle to rest. A group shows as resting until half of it, by size, has
recovered. A workout is left out of the suggestion on the
same terms: while over half, by size, of what its first lift works whole is
still recovering. Middle traps and rhomboids tired from face pulls (42% of a
row's) leave the lats to row with; pull-ups (76%) don't.

## The calls

The app and an assistant make the same change with the same words: small
`edits` (`core/programs/GUIDE.md`), read by one function
(`program::edit::apply_all`). The app's are made at once by `EditProgram`; an
assistant's (`set_program`) wait for Accept, and are laid on what is there by
then.

| Screen | Call |
|---|---|
| Finding an exercise | `ListExercises` with `light` once, then `SearchExercises` as words are typed or a filter tapped (`query`, `muscle`, `region`, `equipment`, `family`). `near` says nothing had every word. With `short_of`, what gives the most of the missing sets is first. Words that are only a muscle or a group rank by how much each works it |
| An exercise's page | `GetExercise`: its words, `trains`, the groups it counts for, its variations |
| What to do in its place | `GetExercise`'s `other_ways`: the plainest with each other kind of equipment, then its family; what does less than half of its main work last, what does none of it never |
| What a group is short of | `GetMuscleGroup`'s `short_of`: its muscles by size and sets missing, to send back to `SearchExercises` |
| Making or changing one | `EditProgram` with `check` for the effect as they edit, then without. `twin` on an exercise of their own is the app's of the same name |
| Sorting what an import brought | `ListExercises`: `may_be` on each `unsorted` one, then `SortExercise` |
| Reading the programme's document | `GetProgramVersion` with no id: what it holds itself. `GetProgram`'s lists all 1000 exercises, for editors |
| Folding their own into the app's | `SortExercise` |
| Muscles and groups | `ListMuscles`: the muscles, the person's groups, the standard ones |
| A group's page | `GetMuscleGroup`: completion, each muscle's sets and recovery, and the exercises that gave them |
| Changing groups | `EditProgram`: `muscle_groups[...]`, and `move` for their order |
| Home and the figure | `GetHome`: `groups` and `muscles`, with `level` for the figure's colour (full at the top of the programme's target, the same for every muscle) |
| A change waiting | `GetChanges`: its kind, what is before and after, similar exercises, whether past weeks change, and a `problem` with its code when it can't be made now |

Assistants have the same through `list_exercises`, `get_muscles`,
`set_program`, `simulate_program` and `sort_lift` (`src/mcp/tools.rs`).
