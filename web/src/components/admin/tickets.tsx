import { useEffect, useState } from "react";
import { ConnectError } from "@connectrpc/connect";
import { adminClient } from "@/lib/admin-client";
import { authHeaders } from "@/lib/grpc";
import type { AdminTicket } from "@/gen/workout/v1/analytics_pb";
import { Button } from "@/components/ui/button";
import { formatWhen } from "@/lib/format";
import { Card, DataTable } from "./parts";

const said = (err: unknown) =>
  err instanceof ConnectError ? err.rawMessage : "That didn't work. Try again.";

/** Bugs and feature requests: read one, reply, close it. */
export function Tickets({ token }: { token: string }) {
  const [closed, setClosed] = useState(false);
  const [tickets, setTickets] = useState<AdminTicket[] | null>(null);
  const [openId, setOpenId] = useState<bigint | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    adminClient
      .listTickets({ closed }, authHeaders(token))
      .then((r) => {
        if (cancelled) return;
        setError(null);
        setTickets(r.tickets);
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(said(err));
      });
    return () => {
      cancelled = true;
    };
  }, [token, closed]);

  const shown = tickets ?? [];
  const open = shown.find((t) => t.ticket?.id === openId);

  return (
    <Card
      title="Bugs and feature requests"
      subtitle="Click one to reply or close it. Whoever sent it gets a notification."
    >
      <label className="flex items-center gap-2 text-sm text-muted mb-3">
        <input type="checkbox" checked={closed} onChange={(e) => setClosed(e.target.checked)} />
        Show closed
      </label>
      {error && <p className="text-danger text-sm mt-0 mb-3">{error}</p>}
      {tickets === null ? (
        !error && <p className="text-sm text-muted m-0">Loading…</p>
      ) : (
        <DataTable
          head={["#", "When", "Who", "What", "State"]}
          numeric={[0]}
          wrap={[3]}
          maxHeight="24rem"
          empty={closed ? "Nobody has sent anything yet." : "Nothing open."}
          activeRow={shown.findIndex((t) => t.ticket?.id === openId)}
          onRowClick={(i) => setOpenId(shown[i].ticket?.id ?? null)}
          rows={shown.map((t) => [
            String(t.ticket?.id),
            formatWhen(Number(t.ticket?.createdAtMs)),
            t.username,
            t.ticket?.title,
            t.ticket?.closedAtMs ? "Closed" : t.ticket?.replies.length ? "Answered" : "Open",
          ])}
        />
      )}
      {open && (
        <TicketDetail
          key={String(openId)}
          token={token}
          ticket={open}
          onAnswered={(next) =>
            setTickets(shown.map((t) => (t.ticket?.id === next.ticket?.id ? next : t)))
          }
        />
      )}
    </Card>
  );
}

function TicketDetail({
  token,
  ticket: row,
  onAnswered,
}: {
  token: string;
  ticket: AdminTicket;
  onAnswered: (ticket: AdminTicket) => void;
}) {
  const [body, setBody] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [photo, setPhoto] = useState<string | null>(null);
  const [logs, setLogs] = useState<string | null>(null);
  const ticket = row.ticket;
  const id = ticket?.id ?? 0n;

  useEffect(() => {
    let url: string | null = null;
    let cancelled = false;
    adminClient
      .getTicketFiles({ ticketId: id }, authHeaders(token))
      .then((r) => {
        if (cancelled) return;
        setLogs(r.logs);
        if (r.photo.length > 0) {
          url = URL.createObjectURL(new Blob([new Uint8Array(r.photo)], { type: "image/jpeg" }));
          setPhoto(url);
        }
      })
      .catch((err: unknown) => {
        if (!cancelled) setError(said(err));
      });
    return () => {
      cancelled = true;
      if (url) URL.revokeObjectURL(url);
    };
  }, [token, id]);

  if (!ticket) return null;
  const isClosed = ticket.closedAtMs > 0n;

  const answer = async (close: boolean) => {
    setBusy(true);
    setError(null);
    try {
      const r = await adminClient.answerTicket({ ticketId: id, body, close }, authHeaders(token));
      setBody("");
      if (r.ticket) onAnswered(r.ticket);
    } catch (err) {
      setError(said(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="mt-4 pt-4 border-t border-border flex flex-col gap-3 text-sm">
      <div>
        <p className="font-bold text-base m-0">
          #{String(id)} {ticket.title}
        </p>
        <p className="text-muted m-0">
          {row.username} · {row.platform} {row.appVersion}
        </p>
      </div>
      {ticket.body && <p className="whitespace-pre-wrap m-0">{ticket.body}</p>}
      {photo && (
        <a href={photo} target="_blank" rel="noreferrer" className="self-start">
          <img src={photo} alt="Sent with the ticket" className="max-h-80 rounded-md" />
        </a>
      )}
      {logs && (
        <details>
          <summary className="cursor-pointer text-muted">The app&apos;s log</summary>
          <pre className="max-h-80 overflow-auto text-xs whitespace-pre-wrap">{logs}</pre>
        </details>
      )}
      {ticket.replies.map((reply, i) => (
        <div key={i} className="border-l-2 border-primary pl-3">
          <p className="text-muted text-xs m-0">You · {formatWhen(Number(reply.atMs))}</p>
          <p className="whitespace-pre-wrap m-0">{reply.body}</p>
        </div>
      ))}
      <textarea
        value={body}
        onChange={(e) => setBody(e.target.value)}
        maxLength={1000}
        rows={3}
        aria-label="Reply"
        placeholder={`Say something to ${row.username}`}
        className="w-full rounded-md border border-border bg-background text-text p-2"
      />
      {error && <p className="text-danger m-0">{error}</p>}
      <div className="flex flex-wrap gap-2">
        <Button size="sm" disabled={busy || !body.trim()} onClick={() => void answer(isClosed)}>
          Reply
        </Button>
        {isClosed ? (
          <Button size="sm" disabled={busy} onClick={() => void answer(false)}>
            Open again
          </Button>
        ) : (
          <Button size="sm" variant="primary" disabled={busy} onClick={() => void answer(true)}>
            {body.trim() ? "Reply and close" : "Close"}
          </Button>
        )}
      </div>
    </div>
  );
}
