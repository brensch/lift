import { useEffect, useState } from "react";
import { ConnectError } from "@connectrpc/connect";
import { adminClient } from "@/lib/admin-client";
import { authHeaders } from "@/lib/grpc";
import { type Quote, QuoteStatus } from "@/gen/workout/v1/workout_pb";
import { Button } from "@/components/ui/button";
import { formatWhen } from "@/lib/format";
import { Card, DataTable } from "./parts";

const said = (err: unknown) =>
  err instanceof ConnectError ? err.rawMessage : "That didn't work. Try again.";

const STATE: Record<QuoteStatus, string> = {
  [QuoteStatus.UNSPECIFIED]: "–",
  [QuoteStatus.WAITING]: "Waiting",
  [QuoteStatus.ACCEPTED]: "In",
  [QuoteStatus.DECLINED]: "Declined",
};

/** Motivational quotes people suggested: take one in, or don't. */
export function Quotes({ token }: { token: string }) {
  const [decided, setDecided] = useState(false);
  const [quotes, setQuotes] = useState<Quote[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState<bigint | null>(null);

  useEffect(() => {
    let cancelled = false;
    adminClient
      .listSuggestedQuotes({ decided }, authHeaders(token))
      .then((r) => {
        if (cancelled) return;
        setError(null);
        setQuotes(r.quotes);
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(said(err));
      });
    return () => {
      cancelled = true;
    };
  }, [token, decided]);

  const decide = async (id: bigint, accept: boolean) => {
    setBusy(id);
    setError(null);
    try {
      const r = await adminClient.decideQuote({ quoteId: id, accept }, authHeaders(token));
      const { quote } = r;
      if (quote) setQuotes((all) => (all ?? []).map((q) => (q.id === id ? quote : q)));
    } catch (err) {
      setError(said(err));
    } finally {
      setBusy(null);
    }
  };

  return (
    <Card
      title="Motivational things"
      subtitle="Accepted ones are given to everyone, with the username of whoever wrote it. They get a notification either way."
    >
      <label className="flex items-center gap-2 text-sm text-muted mb-3">
        <input type="checkbox" checked={decided} onChange={(e) => setDecided(e.target.checked)} />
        Show decided
      </label>
      {error && <p className="text-danger text-sm mt-0 mb-3">{error}</p>}
      {quotes === null ? (
        !error && <p className="text-sm text-muted m-0">Loading…</p>
      ) : (
        <DataTable
          head={["When", "Who", "What", "State", ""]}
          wrap={[2]}
          maxHeight="28rem"
          empty={decided ? "Nobody has suggested one yet." : "None waiting."}
          rows={quotes.map((q) => [
            q.createdAtMs > 0n ? formatWhen(Number(q.createdAtMs)) : "From the start",
            q.username,
            q.text,
            STATE[q.status],
            <span key={String(q.id)} className="flex gap-2 justify-end">
              {q.status !== QuoteStatus.ACCEPTED && (
                <Button
                  size="sm"
                  variant="primary"
                  disabled={busy === q.id}
                  onClick={() => void decide(q.id, true)}
                >
                  Accept
                </Button>
              )}
              {q.status !== QuoteStatus.DECLINED && (
                <Button size="sm" disabled={busy === q.id} onClick={() => void decide(q.id, false)}>
                  Decline
                </Button>
              )}
            </span>,
          ])}
        />
      )}
    </Card>
  );
}
