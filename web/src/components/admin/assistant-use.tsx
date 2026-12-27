import { useEffect, useState } from "react";
import { adminClient } from "@/lib/admin-client";
import { authHeaders } from "@/lib/grpc";
import type {
  AssistantDay,
  GetAssistantStatsResponse,
  ToolUse,
} from "@/gen/workout/v1/analytics_pb";
import { ChartCard } from "@/components/charts/chart-card";
import { ColumnChart } from "@/components/charts/column-chart";
import { StatTile } from "@/components/charts/stat-tile";
import { SERIES_3 } from "@/components/charts/chart-utils";
import { formatNumber } from "@/lib/format";
import { ago, DAY_MS, formatMs, shortDay } from "./days";
import { Card, DataTable } from "./parts";

/** Every UTC day in the window, oldest first: a day with no call is a gap. */
function fillDays(daily: AssistantDay[], days: number) {
  const byDay = new Map(daily.map((d) => [Number(d.epochDay), d]));
  const today = Math.floor(Date.now() / DAY_MS);
  return Array.from({ length: days }, (_, i) => {
    const epochDay = today - days + 1 + i;
    const d = byDay.get(epochDay);
    return {
      day: shortDay(epochDay),
      calls: Number(d?.calls ?? 0),
      people: Number(d?.people ?? 0),
    };
  });
}

function count(n: bigint | number): string {
  return Number(n) === 0 ? "–" : formatNumber(Number(n), 0);
}

function size(bytes: number): string {
  if (bytes === 0) return "–";
  return bytes < 1000 ? `${bytes} B` : `${formatNumber(bytes / 1000)} KB`;
}

const TOOL_HEAD = [
  "Tool",
  "Calls",
  "Changes sent",
  "Refused",
  "Failed",
  "For gym bros",
  "Usual time",
  "Slowest",
  "Usual answer",
  "Last",
];

function toolRow(t: ToolUse): string[] {
  return [
    t.tool,
    count(t.calls),
    count(t.changesSent),
    count(t.refused),
    count(t.failed),
    count(t.forFriends),
    formatMs(Number(t.medianDurationMs)),
    formatMs(Number(t.slowestDurationMs)),
    size(Number(t.medianAnswerBytes)),
    ago(Number(t.lastCalledAtMs)),
  ];
}

/**
 * Who uses the MCP tools and how it goes: every call the server answered,
 * by person, tool, day and assistant. Picking a person shows their tools.
 */
export function AssistantUse({ token, days }: { token: string; days: number }) {
  const [stats, setStats] = useState<GetAssistantStatsResponse | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [picked, setPicked] = useState("");

  useEffect(() => {
    let cancelled = false;
    adminClient
      .getAssistantStats({ days }, authHeaders(token))
      .then((res) => {
        if (cancelled) return;
        setError(null);
        setStats(res);
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(err instanceof Error ? err.message : "Couldn't load assistants");
      });
    return () => {
      cancelled = true;
    };
  }, [token, days]);

  if (error) return <p className="text-sm text-danger m-0">{error}</p>;
  if (!stats) return <p className="text-muted py-8 text-center">Loading assistants…</p>;

  const window = `last ${stats.days} days`;
  const total = stats.total;
  const calls = Number(total?.calls ?? 0);
  const refused = Number(total?.refused ?? 0);
  const failed = Number(total?.failed ?? 0);
  const connected = stats.users.filter((u) => u.connected.length > 0).length;
  const daily = fillDays(stats.daily, stats.days);
  const person = stats.users.find((u) => u.username === picked);

  return (
    <>
      <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
        <StatTile
          label="Assistant calls"
          value={formatNumber(calls, 0)}
          sub={`tools called, ${window}`}
        />
        <StatTile
          label="People using one"
          value={formatNumber(Number(total?.people ?? 0), 0)}
          sub={`${formatNumber(connected, 0)} have one connected`}
        />
        <StatTile
          label="Changes sent"
          value={formatNumber(Number(total?.changesSent ?? 0), 0)}
          sub="put to someone to accept"
        />
        <StatTile
          label="Went wrong"
          value={calls > 0 ? `${formatNumber(((refused + failed) / calls) * 100)}%` : "–"}
          sub={`${formatNumber(refused, 0)} refused, ${formatNumber(failed, 0)} failed`}
        />
      </div>

      <Card
        title="Who uses assistants"
        subtitle={`Everyone with an assistant connected, or a call in the ${window}. Pick one to see their tools.`}
      >
        <DataTable
          maxHeight="26rem"
          empty="Nobody has connected an assistant."
          head={[
            "User",
            "Assistants",
            "Calls",
            "Days",
            "Changes sent",
            "Refused",
            "Failed",
            "Favourite tool",
            "Last used",
          ]}
          numeric={[2, 3, 4, 5, 6]}
          rows={stats.users.map((u) => [
            u.username,
            [...new Set(u.connected.map((c) => c.clientName))].join(", ") || "disconnected",
            count(u.total?.calls ?? 0),
            count(u.daysUsed),
            count(u.total?.changesSent ?? 0),
            count(u.total?.refused ?? 0),
            count(u.total?.failed ?? 0),
            u.tools[0]?.tool ?? "–",
            ago(
              Math.max(
                Number(u.total?.lastCalledAtMs ?? 0),
                ...u.connected.map((c) => Number(c.lastUsedAt) * 1000),
              ),
            ),
          ])}
          onRowClick={(i) => {
            const { username } = stats.users[i];
            setPicked(username === picked ? "" : username);
          }}
          activeRow={stats.users.findIndex((u) => u.username === picked)}
        />
      </Card>

      <Card
        title={person ? `${person.username}'s tools` : "Tools"}
        subtitle={
          person
            ? `What their assistants called, ${window}. Pick them again for everyone's.`
            : `What everyone's assistants called, ${window}. Refused: the assistant was told why. Failed: our fault.`
        }
      >
        <DataTable
          maxHeight="26rem"
          head={TOOL_HEAD}
          numeric={[1, 2, 3, 4, 5, 6, 7, 8]}
          rows={(person ?? stats).tools.map(toolRow)}
        />
      </Card>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <ChartCard
          title="Assistant calls per day"
          subtitle="Tools called, by UTC day"
          table={{
            head: ["Day", "Calls", "People"],
            rows: daily.map((d) => [d.day, String(d.calls), String(d.people)]),
            numeric: [1, 2],
          }}
        >
          <ColumnChart
            data={daily.map((d) => ({ label: d.day, value: d.calls }))}
            color={SERIES_3}
            yFormat={(v) => formatNumber(v, 0)}
            tooltipValue={(c) => `${formatNumber(c.value, 0)} ${c.value === 1 ? "call" : "calls"}`}
          />
        </ChartCard>
        <Card title="Which assistants" subtitle={`Connected now, and used in the ${window}.`}>
          <DataTable
            maxHeight="17rem"
            empty="Nobody has connected an assistant."
            head={["Assistant", "Connected", "Used by", "Calls"]}
            numeric={[1, 2, 3]}
            rows={stats.assistants.map((a) => [
              a.clientName,
              count(a.connected),
              count(a.people),
              count(a.calls),
            ])}
          />
        </Card>
      </div>
    </>
  );
}
