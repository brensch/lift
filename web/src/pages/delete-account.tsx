import { useState } from "react";
import { Button } from "@/components/ui/button";
import { ConfirmDialog } from "@/components/ui/confirm-dialog";
import { authClient, authHeaders } from "@/lib/grpc";
import { useAuth } from "@/lib/use-auth";

export function DeleteAccountPage() {
  const { user, login, logout } = useAuth();
  const [status, setStatus] = useState<{
    text: string;
    type: "info" | "ok" | "error";
  } | null>(null);
  const [loading, setLoading] = useState(false);
  const [confirming, setConfirming] = useState(false);
  // Once the account is gone the button must not be usable again: a second
  // click would only ask a deleted account for its passkey.
  const [deleted, setDeleted] = useState(false);

  async function handleDelete() {
    setConfirming(false);
    setLoading(true);
    setStatus(null);

    try {
      // Always re-prove the passkey right before this irreversible action,
      // even when already signed in: the server requires a recently-proved
      // login, so a held session token alone can't delete the account.
      setStatus({ text: "Confirm with your passkey…", type: "info" });
      const proven = await login();
      // The re-proof must be the account the page named — a passkey for a
      // different account must not delete it by surprise.
      if (user && proven.userId !== user.userId) {
        throw new Error("That passkey is for a different account.");
      }
      const token = proven.sessionToken;

      setStatus({ text: "Deleting your account data...", type: "info" });

      const resp = await authClient.deleteAccount({}, authHeaders(token));

      // Clear local session since account is gone
      await logout();

      setDeleted(true);
      setStatus({
        text: `Account deleted (user id: ${resp.deletedUserId})`,
        type: "ok",
      });
    } catch (err) {
      setStatus({
        text: err instanceof Error ? err.message : "Delete request failed",
        type: "error",
      });
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="max-w-2xl mx-auto px-5 py-12 flex flex-col items-start gap-5 leading-relaxed">
      <h1 className="m-0 text-2xl font-bold text-text">Delete account</h1>
      {!deleted && (
        <p className="m-0 text-text">
          {user
            ? `Signed in as ${user.username}. You'll confirm with your passkey, then your account is permanently deleted.`
            : "You'll authenticate with a passkey to prove account ownership, then your data will be deleted."}
        </p>
      )}
      <p className="m-0 text-danger-text font-semibold">
        This action permanently deletes your account, passkeys, workout history, heart-rate data,
        and active sessions.
      </p>
      <Button
        variant="primary"
        onClick={() => setConfirming(true)}
        disabled={loading || deleted}
        className="disabled:opacity-60 disabled:cursor-not-allowed disabled:hover:translate-y-0"
      >
        {deleted
          ? "Account deleted"
          : loading
            ? "Processing..."
            : user
              ? "Delete my account"
              : "Authenticate & delete my account"}
      </Button>
      {status && (
        <p
          className={`m-0 font-semibold ${
            status.type === "ok"
              ? "text-ok"
              : status.type === "error"
                ? "text-danger"
                : "text-muted"
          }`}
        >
          {status.text}
        </p>
      )}
      <p className="m-0 text-sm text-muted">
        If passkeys are unsupported, open this page in a modern browser with WebAuthn support.
      </p>

      <ConfirmDialog
        open={confirming}
        title={user ? `Delete ${user.username}?` : "Delete your account?"}
        confirmLabel={user ? "Delete permanently" : "Authenticate & delete"}
        onConfirm={handleDelete}
        onCancel={() => setConfirming(false)}
      >
        <p className="m-0">
          This permanently deletes the account, its passkeys, workout history and heart-rate data.
          It cannot be undone.
        </p>
        {!user && (
          <p className="m-0 mt-2">
            You'll be asked for your passkey first, to prove the account is yours.
          </p>
        )}
      </ConfirmDialog>
    </div>
  );
}
