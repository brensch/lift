<!-- The words down to "How it works" are the store listing's and the
website's: store/listing.yaml. Change them there first. -->

<img src="marketing/icon.png" width="96" alt="">

# Schlift

**AI Gym Workout Log.** Before you know it you'll be huge.

[App Store](https://apps.apple.com/us/app/schlift/id6761754276) ·
[Google Play](https://play.google.com/store/apps/details?id=com.brensch.schlift) ·
[schlift.com](https://schlift.com)

Free, no ads.

<p>
  <img src="store/screenshots/raw/store_solo.png" width="24%" alt="A workout under way in Schlift">
  <img src="store/screenshots/raw/store_home.png" width="24%" alt="Home: the next workout, and which muscles have recovered">
  <img src="store/screenshots/raw/store_progress.png" width="24%" alt="Progress charts">
  <img src="store/screenshots/raw/store_workouts.png" width="24%" alt="Saved workouts">
</p>

## Why Schlift?

Most apps hide features behind paywalls: no history/sweet charts, a limited
number of saved workouts, a cap on how huge you are allowed to be, etc etc. My
favourite workout app fell to this fate so I built one myself.

While building it I realised no matter how nice you make the UI for configuring
workouts it will always be more annoying than just asking an LLM to build the
workout for me. So now you can do that in Schlift, plus all the other stuff
greedy capitalists put behind pay walls.

It's also great if you don't want to use an LLM, i put a bunch of my favourite
workouts in there for you to enjoy (if you're into squatting since that's
pretty much all I do).

## If that wasn't enough reason to use it, it also has:

- **Form guides** - 200+ built in exercises with form guides. You can add your own too.
- **Plate calculator** - works out what goes on each side of the bar so you don't have to do maths between sets
- **Import** - bring your history over from Hevy, Strong or StrongLifts
- **Achievements** - unlock dopamine by unlocking achievements
- **Timers** - rest and workout timers, so you know how long you've been yapping
- **Group workouts** - good for tracking who is yapping and who should do their bench press next
- **Live status** - see your rest time in your notification bar while you scroll instagram
- **Motivation** - sometimes you need motivation. These motivations probably won't help but they're there so that's nice
- **Watch apps** - heartrate monitoring and an accompanying app for Apple Watch and Wear OS that works really well (it was really hard to get that to work tbh so please use the watch app)
- **Your data** - full ownership of it. Export everything I know about you from the app, or request I delete the server copy. The EU would be proud.

## Here's what my four satisfied customers have said:

> Wow this app isn't actually crap. Good job Brend
>
> — Steph

> This app is so nice, I'm so proud of you cutie
>
> — Alyssa

> Brendan. Now I can finally become as huge as you are.
>
> — Rishabh

> How do I use my phone?
>
> — Kenneth

## How it works

**The same Rust core runs on your phone and on the server.** It's one library,
[`core/`](core/), and it holds every rule: what to lift next, when the weight
goes up, how long to rest. The app has it built in, so your phone runs your whole
workout with no signal. The server has it built in too, for the website and your
AI.

Schlift never stores "your squat is 230 lb". It stores what happened, as a list
of events, and the core works everything else out from that list. This is event
sourcing. Your phone sends the server its events, and with the same events and
the same core, both end up with the same account.

```mermaid
flowchart LR
    subgraph phone["📱 Your phone"]
        direction TB
        pevents[("Events<br/>1. started Legs<br/>2. squat, 5 reps at 230 lb<br/>3. …")]
        pcore{{"<b>Rust core</b><br/>every rule"}}
        paccount["Your account<br/>for the app"]
        pevents --> pcore --> paccount
    end

    subgraph server["☁️ Server"]
        direction TB
        sevents[("The same events<br/>1. started Legs<br/>2. squat, 5 reps at 230 lb<br/>3. …")]
        score{{"<b>Rust core</b><br/>every rule"}}
        saccount["The same account<br/>for the website and your AI"]
        sevents --> score --> saccount
    end

    phone <== "events" ==> server

    classDef core fill:#ff5a00,stroke:#ff5a00,color:#000
    class pcore,score core
```

1. **A tap becomes an event.** Finishing a set, changing a setting and saving a
   programme each record one small fact, with an id the phone made and the time
   you tapped. It's saved on the phone before the screen changes.
2. **The core turns events into your account.** It replays them in order. It
   never reads a clock or rolls a dice, so the same events always make exactly
   the same account, on any device.
3. **The server puts them in order.** The phone sends its events when it can and
   keeps each one until the server says it has it. Sending one twice does
   nothing, because the server knows its id. Then your other devices get it too.

Why bother:

- **Offline just works.** Events wait on the phone and go up later. Nothing is
  overwritten, since adding to a list can't clobber anything.
- **History doesn't change under you.** An event holds what was decided at the
  time, including the weights a workout was planned with. New rules in an update
  change your next workout, not your old ones.
- **A mistake can be put right.** Throwing a workout away is one more event, and
  everything worked out from it goes too.
- **It's easy to check.** The tests make up people, train them for a while,
  replay their events and expect the very same account at the end.

The whole story is in
[`docs/architecture/local-first.md`](docs/architecture/local-first.md).

## What's in here

| | |
|---|---|
| [`core/`](core/) | The Rust core: every rule. The same code runs on the phone and on the server |
| [`app/`](app/) | The phone app (Flutter), and the watch apps in `app/android/wear` (Wear OS) and `app/ios/SchliftWatch` (Apple Watch). A watch only talks to its phone |
| [`src/`](src/) | The server (Rust, gRPC): keeps the events, runs group workouts, and lets an AI in over MCP |
| [`proto/`](proto/workout/v1/) | The messages they all speak |
| [`web/`](web/) | [schlift.com](https://schlift.com) (React) |
| [`templates/`](templates/) | The built-in workouts |

## Working on it

```bash
make setup       # get a new machine ready
make dev         # a local server, and the app with hot reload
make fmt         # then make lint-check and make test, before a pull request
```

- [`docs/architecture/`](docs/architecture/) - how it all works
- [`docs/makefile.md`](docs/makefile.md) - every `make` target
- [`docs/releasing.md`](docs/releasing.md) - getting it onto the stores
- [`AGENTS.md`](AGENTS.md) - the rules that are easy to get wrong
