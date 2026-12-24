//! Reading the text of an export: CSV, its column names, numbers, and the
//! many ways the apps write a moment and a length of time. Nothing here
//! knows any one app.

use crate::collections::FastMap;

/// The header's columns, by name (any case).
pub(super) struct Columns(FastMap<String, usize>);

impl Columns {
    pub(super) fn new(header: &[String]) -> Self {
        Columns(
            header
                .iter()
                .enumerate()
                .map(|(i, h)| (h.to_ascii_lowercase(), i))
                .collect(),
        )
    }

    pub(super) fn index(&self, name: &str) -> Option<usize> {
        self.0.get(&name.to_ascii_lowercase()).copied()
    }

    pub(super) fn get<'a>(&self, record: &'a [String], name: &str) -> &'a str {
        self.index(name)
            .and_then(|i| record.get(i))
            .map_or("", |v| v.trim())
    }

    /// Whether the header has `name`.
    pub(super) fn has(&self, name: &str) -> bool {
        self.index(name).is_some()
    }

    /// The first column whose name starts with `prefix` (lowercase), as
    /// `Date (yyyy/mm/dd)` starts with `date`.
    pub(super) fn starting(&self, prefix: &str) -> Option<usize> {
        self.0
            .iter()
            .filter(|(name, _)| name.starts_with(prefix))
            .map(|(_, i)| *i)
            .min()
    }

    /// The first of `names` the header has.
    pub(super) fn first_of<'n>(&self, names: &[&'n str]) -> Option<&'n str> {
        names.iter().copied().find(|n| self.index(n).is_some())
    }
}

pub(super) fn number(text: &str) -> Option<f32> {
    let text = text.trim();
    if text.is_empty() {
        return Some(0.0);
    }
    text.parse::<f32>()
        .ok()
        .or_else(|| text.replace(',', ".").parse::<f32>().ok())
        .filter(|n| n.is_finite())
}

pub(super) const MILE_METRES: f32 = 1609.344;

/// RFC 4180: fields split on `delimiter`, `"` quoting (a doubled one inside
/// is one), quoted fields may hold the delimiter and line breaks.
pub(super) fn parse_csv(text: &str, delimiter: char) -> Vec<Vec<String>> {
    let mut records = Vec::new();
    let mut record = Vec::new();
    let mut field = String::new();
    let mut quoted = false;
    let mut chars = text.chars().peekable();
    while let Some(ch) = chars.next() {
        if quoted {
            match ch {
                '"' if chars.peek() == Some(&'"') => {
                    field.push('"');
                    chars.next();
                }
                '"' => quoted = false,
                _ => field.push(ch),
            }
            continue;
        }
        match ch {
            '"' if field.is_empty() => quoted = true,
            c if c == delimiter => record.push(std::mem::take(&mut field)),
            '\r' => {}
            '\n' => {
                record.push(std::mem::take(&mut field));
                records.push(std::mem::take(&mut record));
            }
            _ => field.push(ch),
        }
    }
    if !field.is_empty() || !record.is_empty() {
        record.push(field);
        records.push(record);
    }
    records
}

/// Days from 1 January 1970 to a date of the proleptic Gregorian calendar.
pub(super) fn days_from_civil(y: i64, m: i64, d: i64) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let mp = (m + 9) % 12;
    let doy = (153 * mp + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

pub(super) fn month(name: &str) -> Option<i64> {
    const MONTHS: [&str; 12] = [
        "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec",
    ];
    let lower = name.to_ascii_lowercase();
    MONTHS
        .iter()
        .position(|m| lower.starts_with(m))
        .map(|i| i as i64 + 1)
}

/// A local date and time as the exports write them, as Unix seconds:
/// `2020-12-30 18:51:52`, `2020-12-30 18:51`, `2020-12-30T18:51:52`
/// (an offset or `Z` after it is used), `01 Aug 2024, 18:23`,
/// `Aug 1, 2024, 6:23 PM`.
pub fn local_time(text: &str, utc_offset: i64) -> Option<i64> {
    let text = text.trim();
    if text.is_empty() {
        return None;
    }
    let (date, time, zone) = split_date_time(text)?;
    let (y, m, d) = parse_date(&date)?;
    if !(1970..=2200).contains(&y) || !(1..=12).contains(&m) || !(1..=31).contains(&d) {
        return None;
    }
    let seconds = parse_time(&time)?;
    let local = days_from_civil(y, m, d) * 86_400 + seconds;
    Some(local - zone.unwrap_or(utc_offset))
}

/// The date part, the time part, and an offset the text gives (seconds
/// east).
pub(super) fn split_date_time(text: &str) -> Option<(String, String, Option<i64>)> {
    // ISO: 2024-08-01T18:23:00Z or +02:00.
    if let Some((date, rest)) = text.split_once('T') {
        if date.len() == 10 && date.as_bytes()[4] == b'-' {
            let (time, zone) = if let Some(t) = rest.strip_suffix('Z') {
                (t.to_string(), Some(0))
            } else if let Some(i) = rest.rfind(['+', '-']).filter(|&i| i >= 5) {
                let (t, z) = rest.split_at(i);
                let sign = if z.starts_with('-') { -1 } else { 1 };
                let z = z[1..].replace(':', "");
                let hours: i64 = z.get(..2)?.parse().ok()?;
                let minutes: i64 = z.get(2..4).unwrap_or("0").parse().ok()?;
                (t.to_string(), Some(sign * (hours * 3600 + minutes * 60)))
            } else {
                (rest.to_string(), None)
            };
            return Some((date.to_string(), time, zone));
        }
    }
    // The time is the last part with a colon; the date is before it.
    let colon = text.find(':')?;
    let time_start = text[..colon]
        .rfind(|c: char| !c.is_ascii_digit())
        .map_or(0, |j| j + 1);
    let date = text[..time_start].trim().trim_end_matches(',').trim();
    let time = text[time_start..].trim();
    Some((date.to_string(), time.to_string(), None))
}

pub(super) fn parse_date(date: &str) -> Option<(i64, i64, i64)> {
    let parts: Vec<&str> = date
        .split(['-', '/', ' ', ',', '.'])
        .filter(|p| !p.is_empty())
        .collect();
    match parts.as_slice() {
        [y, m, d] if y.len() == 4 && y.chars().all(|c| c.is_ascii_digit()) => {
            Some((y.parse().ok()?, m.parse().ok()?, d.parse().ok()?))
        }
        // 01 Aug 2024
        [d, m, y] if d.chars().all(|c| c.is_ascii_digit()) && month(m).is_some() => {
            Some((y.parse().ok()?, month(m)?, d.parse().ok()?))
        }
        // Aug 1 2024
        [m, d, y] if month(m).is_some() => Some((y.parse().ok()?, month(m)?, d.parse().ok()?)),
        _ => None,
    }
}

pub(super) fn parse_time(time: &str) -> Option<i64> {
    let lower = time.to_ascii_lowercase();
    let (clock, pm, am) = if let Some(t) = lower.strip_suffix("pm") {
        (t.trim().to_string(), true, false)
    } else if let Some(t) = lower.strip_suffix("am") {
        (t.trim().to_string(), false, true)
    } else {
        (lower.trim().to_string(), false, false)
    };
    let clock = clock.split('.').next()?;
    let parts: Vec<i64> = clock
        .split(':')
        .map(|p| p.parse().ok())
        .collect::<Option<_>>()?;
    let (mut h, m, s) = match parts.as_slice() {
        [h, m] => (*h, *m, 0),
        [h, m, s] => (*h, *m, *s),
        _ => return None,
    };
    if pm && h < 12 {
        h += 12;
    }
    if am && h == 12 {
        h = 0;
    }
    if !(0..24).contains(&h) || !(0..60).contains(&m) || !(0..61).contains(&s) {
        return None;
    }
    Some(h * 3600 + m * 60 + s)
}

/// The longest a workout is taken to have been: a day.
const LONGEST: i64 = 86_400;

/// A workout's length as Strong writes it: `2h 38m`, `45m`, `1h`,
/// `3600`, `01:02:00`. 0 when it can't be read, or is over a day.
pub(super) fn seconds_of(text: &str) -> i64 {
    let length = written_seconds(text.trim());
    if (0..=LONGEST).contains(&length) {
        length
    } else {
        0
    }
}

/// The seconds `text` says, however many: more than fit are the most that do.
fn written_seconds(text: &str) -> i64 {
    if let Ok(n) = text.parse::<f64>() {
        return n.max(0.0) as i64;
    }
    if text.contains(':') {
        return parse_time(text).unwrap_or(0);
    }
    let mut total: i64 = 0;
    let mut digits = String::new();
    for ch in text.chars() {
        if ch.is_ascii_digit() {
            digits.push(ch);
            continue;
        }
        let each = match ch {
            'h' => 3600,
            'm' => 60,
            's' => 1,
            _ => continue,
        };
        let n: i64 = digits.parse().unwrap_or(0);
        total = total.saturating_add(n.saturating_mul(each));
        digits.clear();
    }
    total
}
