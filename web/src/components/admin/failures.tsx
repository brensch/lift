import { useEffect, useState } from "react";
import { adminClient } from "@/lib/admin-client";
import { authHeaders } from "@/lib/grpc";
import type { FailureLog, FailureStat } from "@/gen/workout/v1/analytics_pb";
import { Select } from "@/components/ui/select";
import {
  failureKind,
  failurePlace,
  failurePlatforms,
  failuresOf,
  failureVersions,
} from "@/lib/failures";
import { formatNumber, formatWhen } from "@/lib/format";
import { Card, DataTable } from "./parts";

const said = (err: unknown) => (err instanceof Error ? err.message : "Couldn't load failures");

function NewMark() {
  return (
    <span className="ml-2 rounded bg-danger px-1.5 py-0.5 text-[0.65rem] font-bold uppercase tracking-wider text-background">
      New
    </span>
  );
}

/** What goes wrong in the app, a version at a time; picking one shows what the log said. */
export function Failures({ token, days }: { token: string; days: number }) {
  const [failures, setFailures] = useState<FailureStat[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [version, setVersion] = useState<string | null>(null);
  const [withExpected, setWithExpected] = useState(false);
  const [picked, setPicked] = useState<FailureStat | null>(null);

  useEffect(() => {
    let cancelled = false;
    adminClient
      .getFailures({ days }, authHeaders(token))
      .then((res) => {
        if (cancelled) return;
        setError(null);
        setPicked(null);
        setFailures(res.failures);
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(said(err));
      });
    return () => {
      cancelled = true;
    };
  }, [token, days]);

  const all = failures ?? [];
  const versions = failureVersions(all);
  const shown = version !== null && versions.includes(version) ? version : (versions[0] ?? "");
  const rows = failuresOf(all, shown, withExpected);
  const hidden = failuresOf(all, shown, true).length - rows.length;

  return (
    <Card
      title="What fails in the app"
      subtitle={`Warnings and errors from people's phones, last ${days} days. New means no earlier version had it. Pick one to read the log.`}
    >
      <div className="flex flex-wrap items-center gap-x-4 gap-y-2 mb-3">
        {versions.length > 0 && (
          <Select
            ariaLabel="Version"
            value={shown}
            onChange={(v) => {
              setVersion(v);
              setPicked(null);
            }}
            options={versions.map((v, i) => ({
              value: v,
              label: `${v || "Unknown version"}${i === 0 ? " (newest)" : ""}`,
            }))}
          />
        )}
        <label className="flex items-center gap-2 text-sm text-muted">
          <input
            type="checkbox"
            checked={withExpected}
            onChange={(e) => setWithExpected(e.target.checked)}
          />
          Show the expected ones too: no signal, a prompt closed, a permission not given
          {hidden > 0 && ` (${hidden} hidden)`}
        </label>
      </div>
      {error && <p className="text-danger text-sm mt-0 mb-3">{error}</p>}
      {failures === null ? (
        !error && <p className="text-sm text-muted m-0">Loading…</p>
      ) : (
        <DataTable
          head={["What", "Error", "People", "Times", "First seen", "Last seen", "Phones"]}
          numeric={[2, 3]}
          wrap={[1]}
          maxHeight="26rem"
          empty={
            versions.length === 0
              ? "Nothing has failed in this window."
              : "Only expected failures in this version."
          }
          activeRow={picked ? rows.indexOf(picked) : -1}
          onRowClick={(i) => setPicked(rows[i] === picked ? null : rows[i])}
          rows={rows.map((f) => [
            <span key="what">
              {f.tag}: {f.message}
              {f.isNew && <NewMark />}
            </span>,
            <span key="error" className="break-all">
              {failureKind(f.kind)}
              {f.file && <span className="block text-xs">{failurePlace(f)}</span>}
            </span>,
            formatNumber(Number(f.people), 0),
            formatNumber(Number(f.count), 0),
            formatWhen(Number(f.firstAtMs)),
            formatWhen(Number(f.lastAtMs)),
            failurePlatforms(f.platforms),
          ])}
        />
      )}
      {picked && <Logs key={rows.indexOf(picked)} token={token} of={picked} />}
    </Card>
  );
}

/** The latest log lines of one failure, as the phones sent them. */
function Logs({ token, of }: { token: string; of: FailureStat }) {
  const [logs, setLogs] = useState<FailureLog[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    const { appVersion, tag, message, kind, file, line } = of;
    adminClient
      .getFailureLogs({ appVersion, tag, message, kind, file, line }, authHeaders(token))
      .then((res) => {
        if (!cancelled) setLogs(res.logs);
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(said(err));
      });
    return () => {
      cancelled = true;
    };
  }, [token, of]);

  return (
    <div className="mt-4 pt-4 border-t border-border flex flex-col gap-3 text-sm">
      <p className="font-bold text-base m-0">
        {of.tag}: {of.message}
      </p>
      {error && <p className="text-danger m-0">{error}</p>}
      {!logs && !error && <p className="text-muted m-0">Loading…</p>}
      {logs?.length === 0 && (
        <p className="text-muted m-0">The log lines are gone: they are kept for 30 days.</p>
      )}
      {logs?.map((l, i) => (
        <details key={i} open={i === 0}>
          <summary className="cursor-pointer text-muted">
            {l.username} · {failurePlatforms([l.platform])} · {formatWhen(Number(l.atMs))}
            {l.count > 1n && ` · ${formatNumber(Number(l.count), 0)} times that day`}
          </summary>
          <pre className="mt-1 mb-0 max-h-80 overflow-auto text-xs whitespace-pre-wrap break-words">
            {l.log}
          </pre>
        </details>
      ))}
    </div>
  );
}
