//! Finding an exercise by what someone calls it: the one search the app and
//! an assistant both use.
//!
//! Every word asked for must be there, in any order: in its name, the other
//! names it goes by, what loads it or a muscle it works. The gym's
//! abbreviations are read out first ("db" is dumbbell), a body's everyday
//! words are the muscles they mean ("butt"), one of several and doing are as
//! one ("rows", "rowing"), and it doesn't matter where the spaces are ("lat
//! pull down"). What is called just that comes first, then what is mainly for
//! it by name (or has it in its name and is a lift most people do), then the
//! rest ([`rank`]); within each, those that work the
//! muscle asked for most, the person's own, then the lifts most people do
//! (`programs/search.json`), then the exercises others are variations of,
//! then the shorter names: asked for nothing, that is the order of the whole
//! list. Only when nothing has the words is one wrong letter a word let
//! through; and when still nothing has them all, those with the most of them
//! are given, marked as near.

use std::cell::Cell;
use std::collections::{BTreeMap, HashMap};
use std::sync::OnceLock;

use serde::Deserialize;

use super::catalogue::{self, Muscle};
use super::{ExerciseDef, Kit, Program};
use crate::muscles::{MuscleGroup, MuscleGroups, FEW_LIFTS};

/// What to look for: all of it that is said.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Search {
    pub words: String,
    /// Works this for half a set or more: a muscle's id, or a group's.
    pub muscle: String,
    /// Loaded by one of these; none said: by anything.
    pub equipment: Vec<Kit>,
    /// Works a muscle of this part of the body for half a set or more.
    pub region: String,
    /// Is a variation of this exercise, or is it.
    pub family: String,
    /// Works one of these muscles (by id) for half a set or more: what gives
    /// the most of the sets each is missing first.
    pub short_of: Vec<(String, f32)>,
}

/// An exercise found.
#[derive(Clone, Debug)]
pub struct Found<'a> {
    pub exercise: &'a ExerciseDef,
    /// How many of the app's are variations of it.
    pub variations: usize,
    /// It doesn't have every word asked for: nothing does.
    pub near: bool,
}

/// What is said short, and what it is.
const SHORT: &[(&str, &str)] = &[
    ("db", "dumbbell"),
    ("dbs", "dumbbell"),
    ("bb", "barbell"),
    ("kb", "kettlebell"),
    ("bw", "bodyweight"),
    ("rdl", "romanian deadlift"),
    ("sldl", "stiff leg deadlift"),
    ("dl", "deadlift"),
    ("ohp", "overhead press"),
    ("trx", "suspension"),
    ("tyre", "tire"),
    ("tyres", "tire"),
    ("bp", "bench press"),
    ("cgbp", "close grip bench press"),
    ("ghr", "glute ham raise"),
    ("bss", "bulgarian split squat"),
    ("tri", "tricep"),
    ("tris", "tricep"),
    ("bi", "bicep"),
    ("bis", "bicep"),
    ("pullup", "pull up"),
    ("pullups", "pull up"),
    ("pushup", "push up"),
    ("pushups", "push up"),
    ("chinup", "chin up"),
    ("chinups", "chin up"),
    ("situp", "sit up"),
    ("situps", "sit up"),
    ("pushdowns", "pushdown"),
    ("flye", "fly"),
    ("flyes", "fly"),
    ("flies", "fly"),
    ("flys", "fly"),
];

/// What people call a part of the body, and the muscle's own word: only to
/// look by, never shown.
const BODY: &[(&str, &str)] = &[
    ("butt", "glute"),
    ("bum", "glute"),
    ("booty", "glute"),
    ("ass", "glute"),
    ("arse", "glute"),
    ("hammies", "hamstring"),
    ("hammy", "hamstring"),
    ("hams", "hamstring"),
    ("abs", "abdominis"),
    ("sixpack", "abdominis"),
    ("tummy", "abdominis"),
    ("stomach", "abdominis"),
    ("pecs", "chest"),
    ("boobs", "chest"),
    ("guns", "bicep"),
    ("thigh", "quad"),
    ("thighs", "quad"),
];

/// Two words that are one thing, the same way.
const TOGETHER: [(&str, &str); 5] = [
    ("inner thigh", "adductor"),
    ("lower back", "erector"),
    ("upper back", "rhomboid"),
    ("six pack", "abdominis"),
    ("6 pack", "abdominis"),
];

/// Words that say nothing of which exercise is meant.
const FILLER: [&str; 6] = [
    "exercise",
    "exercises",
    "workout",
    "workouts",
    "training",
    "for",
];

/// What the search knows that isn't a word of any exercise.
#[derive(Deserialize)]
struct Known {
    /// The lifts most people do, most first.
    common: Vec<String>,
    /// What else people type for one, by its key: only looked by.
    said: HashMap<String, Vec<String>>,
    /// What a muscle is looked by in place of its name, by id: what it was
    /// called before, where the name now says where it is in words many
    /// exercises have ("knee", "shoulder").
    muscles: HashMap<String, Vec<String>>,
    /// One movement with each kind of equipment, the plainest of each, what
    /// to offer first first.
    ways: Vec<Vec<String>>,
    /// Lifts with an order of their own, before any row of `ways`.
    instead: Vec<Instead>,
}

#[derive(Deserialize)]
struct Instead {
    of: Vec<String>,
    offer: Vec<String>,
}

/// What a muscle is looked by, but for its anatomical name.
pub(super) fn muscle_words(m: &Muscle) -> Vec<&str> {
    match known().muscles.get(&m.id) {
        Some(words) => words.iter().map(String::as_str).collect(),
        None => vec![&m.name],
    }
}

fn known() -> &'static Known {
    static KNOWN: OnceLock<Known> = OnceLock::new();
    KNOWN.get_or_init(|| {
        serde_json::from_str(include_str!("../../programs/search.json")).expect("search.json reads")
    })
}

/// Where a lift is among those most people do; after them all when it isn't.
fn how_common(e: &ExerciseDef) -> usize {
    static PLACES: OnceLock<HashMap<&'static str, usize>> = OnceLock::new();
    let places = PLACES.get_or_init(|| {
        let all = known().common.iter().enumerate();
        all.map(|(n, key)| (key.as_str(), n)).collect()
    });
    let place = places.get(e.key.as_str()).filter(|_| e.builtin);
    place.copied().unwrap_or(usize::MAX)
}

/// [`words`] to look by: doing it as it ("rowing"), one side however it is
/// said ("1 arm", "one-arm").
fn terms(text: &str) -> Vec<String> {
    let plain = |word: String| match word.as_str() {
        "1" | "one" => "single".to_string(),
        "calve" => "calf".to_string(),
        // Nothing one does.
        "hamstring" => word,
        _ => match word.strip_suffix("ing") {
            Some(doing) if doing.len() > 2 && doing.contains(['a', 'e', 'i', 'o', 'u']) => {
                let twice = doing
                    .as_bytes()
                    .windows(2)
                    .last()
                    .is_some_and(|w| w[0] == w[1] && !matches!(w[0], b's' | b'l'));
                doing[..doing.len() - usize::from(twice)].to_string()
            }
            _ => word,
        },
    };
    words(text).into_iter().map(plain).collect()
}

/// Lowercase words, abbreviations read out, one of several as one.
pub(crate) fn words(text: &str) -> Vec<String> {
    let lower = text.to_lowercase();
    let split = lower
        .split(|c: char| !c.is_alphanumeric())
        .filter(|w| !w.is_empty());
    let mut out = Vec::new();
    for word in split {
        match SHORT.iter().find(|(short, _)| *short == word) {
            Some((_, long)) => out.extend(long.split(' ').map(String::from)),
            None => out.push(singular(word)),
        }
    }
    out
}

fn singular(word: &str) -> String {
    let one = word.strip_suffix('s').filter(|w| {
        w.chars().count() > 1 && !w.ends_with('s') && !w.ends_with('u') && !w.ends_with('i')
    });
    one.unwrap_or(word).to_string()
}

/// The most of what someone typed or sent that is looked for. Far more than
/// any exercise's name; each word is held against every word of a thousand.
const MOST_ASKED: (usize, usize) = (200, 12);

/// [`terms`] of what someone asks for: the first of them.
fn asked_words(text: &str) -> Vec<String> {
    let (letters, most) = MOST_ASKED;
    let text: String = text.chars().take(letters).collect();
    let text = text.to_lowercase();
    let own = |word: &str| match BODY.iter().find(|(said, _)| *said == word) {
        Some((_, muscle)) => (*muscle).to_string(),
        // "rdls"
        None => {
            let one = word.strip_suffix('s').unwrap_or(word);
            let short = SHORT.iter().any(|(said, _)| *said == one);
            (if short { one } else { word }).to_string()
        }
    };
    let mut said: Vec<&str> = text
        .split(|c: char| !c.is_alphanumeric())
        .filter(|word| !word.is_empty())
        .collect();
    if said.iter().any(|word| !FILLER.contains(word)) {
        said.retain(|word| !FILLER.contains(word));
    }
    let mut said = said.join(" ");
    for (words, muscle) in TOGETHER {
        said = said.replace(words, muscle);
    }
    let said: Vec<String> = said.split(' ').map(own).collect();
    let mut asked = terms(&said.join(" "));
    asked.truncate(most);
    asked
}

/// The words an exercise is found by, each list one text with a space
/// between: there are a thousand of these held.
struct Text {
    name: String,
    /// What stands for a word of its name: the groups and muscles it is
    /// mainly for, and "bench" of a press for the chest.
    main: String,
    /// The parts of the body those are: what "legs" alone asks for.
    regions: String,
    /// Its other names, one a line.
    aliases: String,
    also: String,
}

impl Text {
    fn of(e: &ExerciseDef) -> Text {
        let mut names = vec![terms(&e.short_name)];
        let said = known().said.get(&e.key).filter(|_| e.builtin);
        names.extend(e.also_called.iter().map(|name| terms(name)));
        // As it is typed: "outer thigh" is the quads.
        names.extend(said.into_iter().flatten().map(|name| asked_words(name)));
        let mut also: Vec<String> = names.iter().flatten().cloned().collect();
        also.extend(terms(e.shown_as().word()));
        let (mut main, mut regions) = (Vec::new(), Vec::new());
        let named = catalogue::standard_groups().iter();
        let named = named.filter(|g| !FEW_LIFTS.contains(&g.id.as_str()));
        let groups: Vec<String> = named
            .clone()
            .flat_map(|g| terms(&g.name))
            .collect();
        for (id, amount) in e.trains.iter().filter(|(_, amount)| **amount >= 0.5) {
            if let Some(m) = catalogue::muscle(id) {
                let mut of = terms(&muscle_words(m).join(" "));
                of.extend(terms(&m.anatomical_name));
                also.extend(of.iter().cloned());
                if *amount >= 1.0 {
                    // "Traps" is the group, not the middle of the trapezius.
                    of.retain(|w| !groups.iter().any(|g| w.starts_with(g.as_str())));
                    main.extend(of);
                    regions.extend(terms(m.region.key()));
                }
            }
        }
        let name = terms(&e.name);
        for g in named {
            let credit = g.credit(&e.trains);
            if credit >= 0.5 {
                also.extend(terms(&g.name));
            }
            if credit >= 1.0 {
                main.extend(terms(&g.name));
            }
            // "Incline bench": any press for the chest is called that.
            if g.id == "chest" && credit >= 1.0 && name.iter().any(|w| w == "press") {
                main.push("bench".into());
            }
        }
        // A word that says which part, not what.
        main.retain(|w| !PARTS.contains(&w.as_str()));
        for list in [&mut also, &mut main, &mut regions] {
            list.sort();
            list.dedup();
        }
        let aliases: Vec<String> = names.iter().map(|name| name.join(" ")).collect();
        Text {
            name: name.join(" "),
            main: main.join(" "),
            regions: regions.join(" "),
            aliases: aliases.join("\n"),
            also: also.join(" "),
        }
    }
}

/// Words of a muscle's name that an exercise's name uses otherwise.
const PARTS: [&str; 14] = [
    "front", "side", "rear", "upper", "lower", "middle", "outer", "inner", "deep", "long", "short",
    "head", "part", "group",
];

/// The app's exercises' words, worked out once.
fn texts() -> &'static HashMap<&'static str, Text> {
    static TEXTS: OnceLock<HashMap<&'static str, Text>> = OnceLock::new();
    TEXTS.get_or_init(|| {
        let all = catalogue::exercises().iter();
        all.map(|e| (e.key.as_str(), Text::of(e))).collect()
    })
}

/// How many of the app's exercises are variations of each.
pub fn variations() -> &'static BTreeMap<&'static str, usize> {
    static COUNTS: OnceLock<BTreeMap<&'static str, usize>> = OnceLock::new();
    COUNTS.get_or_init(|| {
        let mut out = BTreeMap::new();
        for e in catalogue::exercises() {
            if let Some(base) = catalogue::variation_of(&e.key) {
                *out.entry(base).or_insert(0) += 1;
            }
        }
        out
    })
}

/// Whether `a` is `b`, give or take one letter wrong, missing or extra:
/// for words of four letters or more.
fn nearly(a: &str, b: &str) -> bool {
    let (a, b): (Vec<char>, Vec<char>) = (a.chars().collect(), b.chars().collect());
    if a.len().min(b.len()) < 4 || a.len().abs_diff(b.len()) > 1 {
        return false;
    }
    let same = a.iter().zip(&b).take_while(|(x, y)| x == y).count();
    let (x, y) = (&a[same..], &b[same..]);
    let swapped = x.len() > 1 && x.len() == y.len() && x[0] == y[1] && x[1] == y[0];
    match x.len().cmp(&y.len()) {
        std::cmp::Ordering::Equal => {
            x.is_empty() || x[1..] == y[1..] || (swapped && x[2..] == y[2..])
        }
        std::cmp::Ordering::Less => *x == y[1..],
        std::cmp::Ordering::Greater => x[1..] == *y,
    }
}

/// Whether `said` is there, wherever its spaces are, and if so whether it is
/// all of it.
fn runs_on(said: &str, there: &str) -> Option<bool> {
    let close = |text: &str| text.replace(' ', "");
    let there = close(there);
    (said.len() > 2 && there.starts_with(said)).then(|| there == said)
}

/// How well `text` answers `asked`: lower is better, None not at all. What
/// is called just that; what is also called that; what is called that and
/// more; then all of it in its name, or what it is mainly for; in another of
/// its names; and anywhere.
fn rank(asked: &[String], text: &Text, typo: bool) -> Option<u8> {
    let is = |word: &str, there: &str| there.starts_with(word) || (typo && nearly(word, there));
    // "Pulldown" is a word of "Lat Pull Down" too.
    let has = |word: &str, name: &str| {
        let words: Vec<&str> = name.split(' ').collect();
        words.iter().any(|t| is(word, t))
            || word.len() > 4
                && words.windows(2).any(|pair| {
                    let (first, rest) = (pair[0], word.strip_prefix(pair[0]));
                    !first.is_empty()
                        && rest.is_some_and(|r| !r.is_empty() && pair[1].starts_with(r))
                })
    };
    // "Lat" isn't the start of "lateral".
    let main = |word: &str| {
        let mut of = text.main.split(' ');
        of.any(|t| t == word || word.len() > 3 && is(word, t))
    };
    let named = |asked: &[String], name: &str| {
        let length = name.split(' ').count();
        let begins =
            asked.len() <= length && asked.iter().zip(name.split(' ')).all(|(w, t)| is(w, t));
        // "Sled" isn't all of "Sledge".
        let whole = asked.len() == length
            && (typo || asked.iter().zip(name.split(' ')).all(|(w, t)| w == t));
        begins.then_some(whole)
    };
    let close = asked.concat();
    let whole = |name: &str| match (named(asked, name), runs_on(&close, name)) {
        (None, None) => None,
        (a, b) => Some(a == Some(true) || b == Some(true)),
    };
    let aliases = || text.aliases.split('\n').filter(|name| !name.is_empty());
    let name = whole(&text.name);
    if name == Some(true) {
        return Some(0);
    }
    if aliases().any(|alias| whole(alias) == Some(true)) {
        return Some(1);
    }
    let part = asked.len() == 1 && text.regions.split(' ').any(|part| part == asked[0]);
    // "Sled" begins "Sled Pull", but is only letters of "Sledgehammer".
    let begins = || {
        let mut so_far = String::new();
        text.name.split(' ').any(|t| {
            so_far += t;
            so_far == close
        })
    };
    if name.is_some() && begins() || part || asked.iter().all(|w| main(w)) {
        return Some(2);
    }
    // As said, or with two of its words as one ("pull down").
    let mut ways = vec![asked.to_vec()];
    ways.extend((1..asked.len()).map(|n| {
        let mut way = asked.to_vec();
        let second = way.remove(n);
        way[n - 1] += &second;
        way
    }));
    let all = |fits: &dyn Fn(&str) -> bool| ways.iter().any(|way| way.iter().all(|w| fits(w)));
    if name.is_some() || all(&|w| has(w, &text.name) || main(w)) {
        return Some(3);
    }
    if aliases().any(|alias| all(&|w| has(w, alias))) {
        return Some(4);
    }
    let also = |w: &str| text.also.split(' ').any(|t| is(w, t));
    all(&|w| has(w, &text.name) || also(w)).then_some(5)
}

/// A muscle, a group or a few muscles ("rotator cuff"), as someone asks for
/// what works them by name alone.
enum Named<'a> {
    Group(&'a MuscleGroup),
    Muscles(Vec<&'static Muscle>),
}

impl Named<'_> {
    /// How much of a set `trains` is for it: the most any of it gets.
    fn amount(&self, trains: &BTreeMap<String, f32>) -> f32 {
        match self {
            Named::Group(g) => g.credit(trains),
            Named::Muscles(all) => {
                let each = all.iter().filter_map(|m| trains.get(&m.id));
                each.copied().fold(0.0, f32::max)
            }
        }
    }
}

/// Several muscles said by the one word their names end with.
const KINDS: [&str; 3] = ["oblique", "delt", "neck"];

/// What of the body `asked` is all of, if it is.
fn muscles_asked<'a>(asked: &[String], groups: &'a MuscleGroups) -> Option<Named<'a>> {
    if asked.is_empty() {
        return None;
    }
    let is = |name: &str| asked_words(name) == asked;
    if let Some(g) = groups.iter().find(|g| is(&g.name) || is(&g.id)) {
        return Some(Named::Group(g));
    }
    // "Rotator cuff, back" is one of the rotator cuff, "Psoas (hip flexor)"
    // a hip flexor.
    let parts = |name: &str| {
        let ends = name.split([',', '(', ')']).map(str::trim);
        let whole = asked.len() > 1 || KINDS.contains(&asked[0].as_str());
        ends.filter(|part| !part.is_empty()).any(|part| {
            let words = asked_words(part);
            let one = words == asked;
            let ends = whole && KINDS.contains(&asked[asked.len() - 1].as_str());
            one && !PARTS.contains(&part) || ends && words.ends_with(asked)
        })
    };
    let muscles = catalogue::muscles().iter().filter(|m| {
        let mut names = muscle_words(m);
        names.extend([m.name.as_str(), &m.anatomical_name]);
        names.into_iter().any(|name| is(name) || parts(name))
    });
    let muscles: Vec<&Muscle> = muscles.collect();
    (!muscles.is_empty()).then_some(Named::Muscles(muscles))
}

/// How much of an exercise's main work another does, 0 to 1: of the muscles
/// it works most, by size, the share the other works as much.
fn keeps(of: &ExerciseDef, other: &ExerciseDef) -> f32 {
    let most = of.trains.values().copied().fold(0.0, f32::max);
    let (mut kept, mut all) = (0.0, 0.0);
    for (id, _) in of.trains.iter().filter(|(_, n)| **n >= most) {
        let size = catalogue::muscle(id).map_or(1.0, |m| m.size as f32);
        let does = other.trains.get(id).copied().unwrap_or(0.0);
        kept += size * (does / most).min(1.0);
        all += size;
    }
    // One that works no muscle has nothing to lose.
    if all > 0.0 {
        kept / all
    } else {
        1.0
    }
}

/// What to do in place of an exercise, by key: what is written for it, or
/// the plainest way to do it with each other kind of equipment
/// (`programs/search.json`), of the movement it is or else the one it
/// varies; then the rest of its family, what most people do first. What
/// keeps less than half of its main work is last, and what keeps none isn't
/// offered, unless it is written for that very lift. One of the person's own
/// has what it is most like.
pub fn other_ways(program: &Program, key: &str) -> Vec<String> {
    let Some(e) = program.exercise(key) else {
        return Vec::new();
    };
    if !e.builtin {
        return like_it(program, e);
    }
    let base = catalogue::variation_of(key).unwrap_or(key);
    let rows = &known().ways;
    // Its own row before one it is only among: a machine dip is offered for
    // the close grip bench press too.
    let led = |key: &str| rows.iter().find(|row| row[0] == key);
    let among = |key: &str| rows.iter().find(|row| row.iter().any(|k| k == key));
    let instead = known()
        .instead
        .iter()
        .find(|i| i.of.iter().any(|k| k == key));
    let own = instead.map(|i| &i.offer).or_else(|| led(key));
    let row = own
        .or_else(|| among(key))
        .or_else(|| led(base))
        .or_else(|| among(base));
    let family = catalogue::exercises()
        .iter()
        .filter(|o| o.key == base || catalogue::variation_of(&o.key) == Some(base));
    let mut rest: Vec<&ExerciseDef> = family.collect();
    // With no row, what is done with something else is what is wanted.
    let same = |o: &ExerciseDef| row.is_none() && o.shown_as() == e.shown_as();
    rest.sort_by_key(|o| (same(o), how_common(o), o.name.split(' ').count()));
    let row = row.into_iter().flatten();
    let row = row.filter_map(|k| catalogue::exercise(k));
    let mut had = std::collections::HashSet::from([key]);
    let mut out = Vec::new();
    let mut last = Vec::new();
    for o in row.chain(rest) {
        if !had.insert(o.key.as_str()) {
            continue;
        }
        let written = own.is_some_and(|row| row.contains(&o.key));
        match keeps(e, o) {
            _ if written => out.push(o.key.clone()),
            kept if kept >= 0.5 => out.push(o.key.clone()),
            kept if kept > 0.0 => last.push(o.key.clone()),
            _ => {}
        }
    }
    out.append(&mut last);
    out
}

/// How many are named for one of their own.
const LIKE_THEIRS: usize = 12;

/// The app's exercises most like one of the person's own, that count the
/// same thing; none where nothing is much like it.
fn like_it(program: &Program, own: &ExerciseDef) -> Vec<String> {
    let mut scored: Vec<(f32, usize, &str)> = program
        .all_exercises()
        .into_iter()
        .filter(|e| e.key != own.key && e.measure == own.measure)
        .map(|e| (alike(&own.trains, &e.trains), how_common(e), e.key.as_str()))
        .filter(|(alike, ..)| *alike >= 0.6)
        .collect();
    scored.sort_by(|a, b| b.0.total_cmp(&a.0).then(a.1.cmp(&b.1)));
    let most = scored.into_iter().take(LIKE_THEIRS);
    most.map(|(_, _, key)| key.to_string()).collect()
}

/// Of the sets missing, how much one set of an exercise gives: its share
/// for each muscle by that one's size and the sets it is missing.
fn fills(short_of: &[(String, f32)], trains: &BTreeMap<String, f32>) -> f32 {
    let each = short_of.iter().filter_map(|(id, missing)| {
        let size = catalogue::muscle(id)?.size as f32;
        Some(trains.get(id)? * size * missing.max(0.0))
    });
    each.sum()
}

/// Whether `text` has the word `w`, or one a letter away.
fn has_word(w: &str, text: &Text) -> bool {
    let mut all = text.name.split(' ').chain(text.also.split(' '));
    all.any(|t| t == w || t.starts_with(w) && w.len() > 3 || nearly(w, t))
        || text.main.split(' ').any(|t| t.starts_with(w))
}

/// Words that say what loads an exercise.
pub(crate) const LOADING: [&str; 7] = [
    "barbell",
    "dumbbell",
    "machine",
    "cable",
    "bodyweight",
    "band",
    "kettlebell",
];

/// What of `among` (an id and a name each) someone who said `said` may have
/// meant, nearest first: "did you mean lats or teres_major?"; None when
/// nothing is like it.
pub fn did_you_mean<'a>(
    said: &str,
    among: impl Iterator<Item = (&'a str, &'a str)>,
) -> Option<String> {
    let asked = asked_words(&said.replace('_', " "));
    let close = asked.concat();
    let like = |a: &str, b: &str| a == b || nearly(a, b) || a.len() > 3 && b.starts_with(a);
    let mut scored: Vec<(f32, &str)> = Vec::new();
    for (id, name) in among {
        let of = |text: &str| {
            let theirs = terms(&text.replace('_', " "));
            if !close.is_empty() && theirs.concat() == close {
                return 1.0;
            }
            let shared = asked.iter().filter(|w| theirs.iter().any(|t| like(w, t)));
            2.0 * shared.count() as f32 / (asked.len() + theirs.len()).max(1) as f32
        };
        let score = of(id).max(of(name));
        if score >= 0.5 && !scored.iter().any(|(_, had)| *had == id) {
            scored.push((score, id));
        }
    }
    // Among equals, the one that begins most like what was said.
    let begins = |id: &str| {
        said.bytes()
            .zip(id.bytes())
            .take_while(|(a, b)| a == b)
            .count()
    };
    let place = |id: &str| (std::cmp::Reverse(begins(id)), id.len());
    scored.sort_by(|a, b| {
        b.0.total_cmp(&a.0)
            .then_with(|| place(a.1).cmp(&place(b.1)))
    });
    let ids: Vec<&str> = scored.into_iter().take(3).map(|(_, id)| id).collect();
    let (last, first) = ids.split_last()?;
    Some(if first.is_empty() {
        format!("did you mean {last}?")
    } else {
        format!("did you mean {} or {last}?", first.join(", "))
    })
}

/// [`did_you_mean`] of the exercises there are.
pub fn exercise_meant(program: &Program, said: &str) -> Option<String> {
    let all = program.all_exercises();
    did_you_mean(said, all.iter().map(|e| (e.key.as_str(), e.name.as_str())))
}

/// Every exercise `search` finds among `program`'s, best first.
pub fn search<'a>(program: &'a Program, groups: &MuscleGroups, search: &Search) -> Vec<Found<'a>> {
    let asked = asked_words(&search.words);
    let group = groups.get(&search.muscle);
    let family = if search.family.is_empty() {
        ""
    } else {
        catalogue::variation_of(&search.family).unwrap_or(&search.family)
    };
    let fits = |e: &&ExerciseDef| {
        let works = search.muscle.is_empty()
            || match group {
                Some(g) => g.credit(&e.trains) >= 0.5,
                None => e.trains.get(&search.muscle).is_some_and(|n| *n >= 0.5),
            };
        let in_family = family.is_empty()
            || e.builtin && (e.key == family || catalogue::variation_of(&e.key) == Some(family));
        let in_region = search.region.is_empty()
            || e.trains.iter().any(|(id, n)| {
                let region = catalogue::muscle(id).map(|m| m.region.key());
                *n >= 0.5 && region == Some(search.region.as_str())
            });
        let fills_it = search.short_of.is_empty()
            || search
                .short_of
                .iter()
                .any(|(id, _)| e.trains.get(id).is_some_and(|n| *n >= 0.5));
        works
            && fills_it
            && in_region
            && in_family
            && (search.equipment.is_empty() || search.equipment.contains(&e.shown_as()))
    };
    let all: Vec<&ExerciseDef> = program.all_exercises().into_iter().filter(fits).collect();
    let by = |rank_of: &dyn Fn(&Text) -> Option<u8>| -> Vec<(u8, &'a ExerciseDef)> {
        let of = |e: &ExerciseDef| {
            let apps = catalogue::exercise(&e.key).filter(|apps| std::ptr::eq(*apps, e));
            match apps.and_then(|_| texts().get(e.key.as_str())) {
                Some(text) => rank_of(text),
                None => rank_of(&Text::of(e)),
            }
        };
        let found = all.iter().filter_map(|e| Some((of(e)?, *e)));
        found.collect()
    };
    let mut found = by(&|text| rank(&asked, text, false));
    if found.is_empty() {
        found = by(&|text| rank(&asked, text, true));
    }
    let near = found.is_empty() && asked.len() > 1;
    if near {
        // Each word is worth more the fewer have it, and what only says how
        // it is loaded little; those with much less than the best has are
        // left out.
        let held = by(&|_| Some(0));
        let worth: Vec<f32> = asked
            .iter()
            .map(|w| {
                let n = by(&|text| has_word(w, text).then_some(0)).len();
                let rare = (held.len() as f32 / n.max(1) as f32).ln();
                if LOADING.contains(&w.as_str()) {
                    rare / 4.0
                } else {
                    rare
                }
            })
            .collect();
        let of = |text: &Text| -> f32 {
            let has = asked.iter().zip(&worth);
            has.filter(|(w, _)| has_word(w, text)).map(|(_, n)| n).sum()
        };
        let best = Cell::new(0.0f32);
        by(&|text| {
            best.set(best.get().max(of(text)));
            None
        });
        let best = best.get();
        // One small word of many is no evidence.
        let enough = best > 0.0 && best >= 0.25 * worth.iter().sum::<f32>();
        found = by(&|text| {
            let share = of(text) / best.max(f32::MIN_POSITIVE);
            (enough && share >= 0.8).then_some(((1.0 - share) * 100.0) as u8)
        });
    }
    // All that was typed is a muscle: what works it, most first, before what
    // only has the words in its name.
    let body = muscles_asked(&asked, groups).filter(|_| !near);
    let for_it = |e: &ExerciseDef| body.as_ref().map_or(0.0, |body| body.amount(&e.trains));
    if body.is_some() {
        let mut held: std::collections::HashSet<&str> =
            found.iter().map(|(_, e)| e.key.as_str()).collect();
        for e in &all {
            if for_it(e) >= 0.5 && held.insert(&e.key) {
                found.push((2, e));
            }
        }
    }
    // Of the sets missing, how much each gives beside what the best does:
    // two thirds of it is as good, and what most people do is first; the
    // rest by tenths.
    let most = found
        .iter()
        .map(|(_, e)| fills(&search.short_of, &e.trains));
    let most = most.fold(0.0, f32::max);
    let filled = |e: &ExerciseDef| -> i32 {
        if most <= 0.0 {
            return 0;
        }
        let share = fills(&search.short_of, &e.trains) / most;
        if share * 3.0 >= 2.0 {
            return -10;
        }
        -((share * 10.0).ceil() as i32)
    };
    // How much of a set it is for the muscle asked for, most first.
    let amount = |e: &ExerciseDef| -> i32 {
        let sets = match group {
            _ if body.is_some() => for_it(e),
            _ if search.muscle.is_empty() => 0.0,
            Some(g) => g.credit(&e.trains),
            None => e.trains.get(&search.muscle).copied().unwrap_or(0.0),
        };
        -(sets * 100.0) as i32
    };
    found.sort_by_cached_key(|(rank, e)| {
        let place = match (e.builtin, catalogue::variation_of(&e.key)) {
            (false, _) => 0,
            (true, None) => 1,
            (true, Some(_)) => 2,
        };
        // The plainer first: fewer words.
        let length = e.name.split_whitespace().count();
        let mut within = 0;
        // The bench dip before the dip negative: one most people do, or of
        // their own, needn't begin with what was typed.
        let known = place == 0 || how_common(e) < usize::MAX;
        let rank = match rank {
            2.. if body.is_some() => {
                if for_it(e) >= 0.5 {
                    2
                } else {
                    rank + 2
                }
            }
            2 | 3 if !near => {
                within = if known { *rank } else { rank + 2 };
                2
            }
            _ => *rank,
        };
        (
            rank,
            filled(e),
            amount(e),
            within,
            place > 0,
            how_common(e),
            place,
            length,
            e.name.to_lowercase(),
        )
    });
    found
        .into_iter()
        .map(|(_, e)| Found {
            exercise: e,
            variations: variations().get(e.key.as_str()).copied().unwrap_or(0),
            near,
        })
        .collect()
}

/// The exercises `draft` may well be again, to look at before making
/// another: loaded and counted as it is, the same movement by a word of the
/// name (not what loads it), and working about what it does. Half the name
/// alike asks less of the muscles than one word such as "walk", which
/// movements far apart share. One that says no muscles yet goes by its name.
pub fn similar<'a>(program: &'a Program, draft: &ExerciseDef, most: usize) -> Vec<&'a ExerciseDef> {
    let asked = asked_words(&draft.name);
    let moves: Vec<&String> = asked
        .iter()
        .filter(|w| !LOADING.contains(&w.as_str()))
        .collect();
    let mut scored: Vec<(f32, &ExerciseDef)> = program
        .all_exercises()
        .into_iter()
        .filter(|e| e.key != draft.key)
        .filter(|e| e.equipment == draft.equipment && e.measure == draft.measure)
        .filter_map(|e| {
            let theirs = terms(&e.name);
            let shared = moves.iter().filter(|w| theirs.contains(w)).count();
            let of_name = 2.0 * shared as f32 / (moves.len() + theirs.len()).max(1) as f32;
            let alike = alike(&draft.trains, &e.trains);
            let is_like = if draft.trains.is_empty() {
                of_name >= 0.5
            } else {
                shared > 0 && alike >= if of_name >= 0.5 { 0.6 } else { 0.8 }
            };
            is_like.then_some((alike + of_name, e))
        })
        .collect();
    scored.sort_by(|a, b| b.0.total_cmp(&a.0).then_with(|| a.1.name.cmp(&b.1.name)));
    scored.into_iter().take(most).map(|(_, e)| e).collect()
}

/// How much of what two exercises work is the same: 1 for all of it.
fn alike(a: &BTreeMap<String, f32>, b: &BTreeMap<String, f32>) -> f32 {
    let mut keys: Vec<&String> = a.keys().chain(b.keys()).collect();
    keys.sort();
    keys.dedup();
    let (mut shared, mut all) = (0.0, 0.0);
    for k in keys {
        let of = |t: &BTreeMap<String, f32>| t.get(k).copied().unwrap_or(0.0);
        shared += of(a).min(of(b));
        all += of(a).max(of(b));
    }
    if all > 0.0 {
        shared / all
    } else {
        0.0
    }
}

#[cfg(test)]
mod tests;
