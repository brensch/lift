//! The admin page's answer about assistants: the calls to the MCP tools
//! added up by tool, by person, by day and by assistant.

use super::*;
use crate::db::{Connected, Outcome, UsedTool};
use std::collections::{BTreeMap, HashMap, HashSet};

pub(super) const DAY_MS: i64 = 86_400_000;

fn count(calls: &[&UsedTool], of: impl Fn(&UsedTool) -> bool) -> i64 {
    calls.iter().filter(|c| of(c)).count() as i64
}

/// The middle and the largest of `values`.
fn median_and_most(mut values: Vec<i64>) -> (i64, i64) {
    values.sort_unstable();
    let median = values.get(values.len() / 2).copied().unwrap_or(0);
    (median, values.last().copied().unwrap_or(0))
}

fn people(calls: &[&UsedTool]) -> i64 {
    let names: HashSet<&str> = calls.iter().map(|c| c.username.as_str()).collect();
    names.len() as i64
}

fn epoch_day(call: &UsedTool) -> i64 {
    call.called_at_ms.div_euclid(DAY_MS)
}

/// `calls` added up, as `tool`'s.
fn tool_use(tool: &str, calls: &[&UsedTool]) -> ToolUse {
    let (median_duration_ms, slowest_duration_ms) =
        median_and_most(calls.iter().map(|c| c.duration_ms).collect());
    let answered = calls
        .iter()
        .filter(|c| matches!(c.outcome, Outcome::Answered | Outcome::Sent));
    let (median_answer_bytes, _) = median_and_most(answered.map(|c| c.answer_bytes).collect());
    ToolUse {
        tool: tool.to_string(),
        calls: calls.len() as i64,
        people: people(calls),
        refused: count(calls, |c| c.outcome == Outcome::Refused),
        failed: count(calls, |c| c.outcome == Outcome::Failed),
        changes_sent: count(calls, |c| c.outcome == Outcome::Sent),
        for_friends: count(calls, |c| c.for_friend),
        median_duration_ms,
        slowest_duration_ms,
        median_answer_bytes,
        last_called_at_ms: calls.iter().map(|c| c.called_at_ms).max().unwrap_or(0),
    }
}

/// `calls` by what `key` says of each.
fn by<'a, K: Ord>(
    calls: &[&'a UsedTool],
    key: impl Fn(&'a UsedTool) -> K,
) -> BTreeMap<K, Vec<&'a UsedTool>> {
    let mut groups: BTreeMap<K, Vec<&UsedTool>> = BTreeMap::new();
    for call in calls {
        groups.entry(key(call)).or_default().push(call);
    }
    groups
}

/// Each tool's calls added up, the most called first.
fn by_tool(calls: &[&UsedTool]) -> Vec<ToolUse> {
    let mut tools: Vec<ToolUse> = by(calls, |c| c.tool.as_str())
        .into_iter()
        .map(|(tool, calls)| tool_use(tool, &calls))
        .collect();
    tools.sort_by_key(|t| std::cmp::Reverse(t.calls));
    tools
}

/// The answer for a window of `days` holding `calls`, with everyone's
/// assistants `connected` now.
pub(super) fn assistant_stats(
    days: i32,
    calls: &[UsedTool],
    connected: &[Connected],
) -> GetAssistantStatsResponse {
    let calls: Vec<&UsedTool> = calls.iter().collect();

    let mut by_user = by(&calls, |c| c.username.as_str());
    let mut theirs: HashMap<&str, Vec<ConnectedAssistant>> = HashMap::new();
    for c in connected {
        by_user.entry(&c.username).or_default();
        theirs
            .entry(&c.username)
            .or_default()
            .push(ConnectedAssistant {
                client_name: c.client_name.clone(),
                connected_at: c.created_at,
                last_used_at: c.last_used_at,
            });
    }
    let mut users: Vec<AssistantUser> = by_user
        .into_iter()
        .map(|(username, calls)| AssistantUser {
            username: username.to_string(),
            connected: theirs.remove(username).unwrap_or_default(),
            total: Some(tool_use("", &calls)),
            tools: by_tool(&calls),
            days_used: by(&calls, epoch_day).len() as i32,
        })
        .collect();
    users.sort_by_key(|u| std::cmp::Reverse(u.total.as_ref().map_or(0, |t| t.calls)));

    let mut by_client = by(&calls, |c| c.client_name.as_str());
    let mut holders: HashMap<&str, HashSet<&str>> = HashMap::new();
    for c in connected {
        by_client.entry(&c.client_name).or_default();
        holders
            .entry(&c.client_name)
            .or_default()
            .insert(&c.username);
    }
    let mut assistants: Vec<AssistantUse> = by_client
        .into_iter()
        .map(|(client_name, calls)| AssistantUse {
            client_name: client_name.to_string(),
            connected: holders.get(client_name).map_or(0, |h| h.len() as i64),
            people: people(&calls),
            calls: calls.len() as i64,
        })
        .collect();
    assistants.sort_by_key(|a| std::cmp::Reverse((a.calls, a.connected)));

    GetAssistantStatsResponse {
        days,
        total: Some(tool_use("", &calls)),
        tools: by_tool(&calls),
        users,
        daily: by(&calls, epoch_day)
            .into_iter()
            .map(|(epoch_day, calls)| AssistantDay {
                epoch_day,
                calls: calls.len() as i64,
                people: people(&calls),
            })
            .collect(),
        assistants,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn call(username: &str, tool: &str, outcome: Outcome, ms: i64, at_ms: i64) -> UsedTool {
        UsedTool {
            username: username.into(),
            client_name: "Claude".into(),
            tool: tool.into(),
            outcome,
            for_friend: false,
            duration_ms: ms,
            answer_bytes: ms * 10,
            called_at_ms: at_ms,
        }
    }

    fn connected(username: &str, client_name: &str) -> Connected {
        Connected {
            username: username.into(),
            client_name: client_name.into(),
            created_at: 1,
            last_used_at: 2,
        }
    }

    #[test]
    fn calls_add_up_by_tool_person_day_and_assistant() {
        let calls = [
            call("ann", "get_history", Outcome::Answered, 10, 5),
            call("ann", "get_history", Outcome::Refused, 90, DAY_MS + 5),
            call("ann", "set_program", Outcome::Sent, 30, DAY_MS + 6),
            call("bob", "get_history", Outcome::Failed, 20, DAY_MS + 7),
        ];
        let theirs = [connected("ann", "Claude"), connected("cat", "ChatGPT")];
        let got = assistant_stats(30, &calls, &theirs);

        let total = got.total.unwrap();
        assert_eq!((total.calls, total.people), (4, 2));
        assert_eq!((total.refused, total.failed, total.changes_sent), (1, 1, 1));
        let history = &got.tools[0];
        assert_eq!((history.tool.as_str(), history.calls), ("get_history", 3));
        assert_eq!(
            (history.median_duration_ms, history.slowest_duration_ms),
            (20, 90)
        );
        assert_eq!(history.median_answer_bytes, 100, "only of answers");
        assert_eq!(history.last_called_at_ms, DAY_MS + 7);

        let users: Vec<_> = got
            .users
            .iter()
            .map(|u| {
                let calls = u.total.as_ref().unwrap().calls;
                (u.username.as_str(), calls, u.days_used, u.connected.len())
            })
            .collect();
        // cat has one connected that hasn't called; bob's was disconnected.
        assert_eq!(
            users,
            [("ann", 3, 2, 1), ("bob", 1, 1, 0), ("cat", 0, 0, 1)]
        );
        assert_eq!(got.users[0].tools.len(), 2);

        let daily: Vec<_> = got
            .daily
            .iter()
            .map(|d| (d.epoch_day, d.calls, d.people))
            .collect();
        assert_eq!(daily, [(0, 1, 1), (1, 3, 2)]);
        let assistants: Vec<_> = got
            .assistants
            .iter()
            .map(|a| (a.client_name.as_str(), a.connected, a.people, a.calls))
            .collect();
        assert_eq!(assistants, [("Claude", 1, 2, 4), ("ChatGPT", 1, 0, 0)]);
    }
}
