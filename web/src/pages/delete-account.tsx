import { useState } from "react";
import { FlatSection } from "@/components/flat";
import { WobblyText } from "@/components/wobbly-text";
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
    // As the app lays a page out: full-width sections split by hairlines.
    <div className="pb-16">
      <FlatSection className="pt-10 pb-6 space-y-3">
        <h1 className="font-display text-3xl font-extrabold tracking-tight m-0">
          <WobblyText text="DELETE ACCOUNT" seed={91} />
        </h1>
        {!deleted && (
          <p className="m-0 text-lg leading-snug text-text">
            {user
              ? `Signed in as ${user.username}. You'll confirm with your passkey, then your account is permanently deleted.`
              : "You'll authenticate with a passkey to prove account ownership, then your data will be deleted."}
          </p>
        )}
      </FlatSection>

      {/* The warning, a full-width band. */}
      <div className="-mt-px bg-danger-bg border-y border-danger-border">
        <div className="max-w-xl mx-auto px-5 py-4">
          <p className="text-danger-text font-semibold text-[0.95rem] leading-relaxed m-0">
            This action permanently deletes your account, passkeys, workout history, heart-rate
            data, and active sessions.
          </p>
        </div>
      </div>

      <FlatSection className="space-y-4">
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
      </FlatSection>

      <FlatSection>
        <p className="m-0 text-sm text-muted">
          If passkeys are unsupported, open this page in a modern browser with WebAuthn support.
        </p>
      </FlatSection>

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
