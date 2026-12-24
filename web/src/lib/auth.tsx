import { useState, useEffect, useCallback, useRef, type ReactNode } from "react";
import { Code, ConnectError } from "@connectrpc/connect";
import { CeremonyError, reportingFailure } from "./auth-failure";
import { authClient, authHeaders, reportFailure } from "./grpc";
import { AuthContext, type User } from "./auth-context";

const TOKEN_KEY = "schlift_session_token";
const USER_KEY = "schlift_user";

function loadSession(): User | null {
  // The build, writing the page out: nobody is signed in.
  if (typeof window === "undefined") return null;
  const token = localStorage.getItem(TOKEN_KEY);
  const raw = localStorage.getItem(USER_KEY);
  if (!token || !raw) return null;
  try {
    const parsed = JSON.parse(raw);
    return { ...parsed, sessionToken: token };
  } catch {
    return null;
  }
}

function saveSession(user: User) {
  localStorage.setItem(TOKEN_KEY, user.sessionToken);
  localStorage.setItem(USER_KEY, JSON.stringify({ userId: user.userId, username: user.username }));
}

function clearSession() {
  localStorage.removeItem(TOKEN_KEY);
  localStorage.removeItem(USER_KEY);
}

function toBase64Url(input: ArrayBuffer | Uint8Array | null): string | null {
  if (!input) return null;

  const bytes = input instanceof Uint8Array ? input : new Uint8Array(input);
  let binary = "";
  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }

  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function serializeAssertion(credential: PublicKeyCredential) {
  const response = credential.response;
  if (!(response instanceof AuthenticatorAssertionResponse)) {
    throw new Error("Unexpected passkey response type.");
  }

  return {
    id: credential.id,
    rawId: toBase64Url(credential.rawId),
    type: credential.type,
    authenticatorAttachment: credential.authenticatorAttachment ?? null,
    clientExtensionResults: credential.getClientExtensionResults(),
    response: {
      clientDataJSON: toBase64Url(response.clientDataJSON),
      authenticatorData: toBase64Url(response.authenticatorData),
      signature: toBase64Url(response.signature),
      userHandle: toBase64Url(response.userHandle),
    },
  };
}

type RequestParser = {
  parseRequestOptionsFromJSON?: (opts: unknown) => CredentialRequestOptions["publicKey"];
};

/** The browser's half of signing in: its prompt, and the passkey picked. */
async function askForPasskey(optionsJson: string): Promise<PublicKeyCredential> {
  const parser = (window.PublicKeyCredential ?? {}) as unknown as RequestParser;
  if (!parser.parseRequestOptionsFromJSON) {
    throw new CeremonyError("Passkeys are not supported in this browser.", "UNSUPPORTED");
  }
  const options = JSON.parse(optionsJson) as { publicKey?: unknown };
  const publicKey = parser.parseRequestOptionsFromJSON(options.publicKey ?? options);

  // The server hints mediation: "conditional" (autofill UI), but that
  // only works with an <input autocomplete="webauthn"> and otherwise
  // pends forever with no visible prompt. This flow starts from an
  // explicit button press, so always use the modal ceremony.
  const credential = await navigator.credentials.get({ publicKey });
  if (!credential) {
    throw new CeremonyError("No passkey response was returned.", "NO_CREDENTIAL");
  }
  if (!(credential instanceof PublicKeyCredential)) {
    throw new CeremonyError("Unexpected passkey credential type.", "PLATFORM_ERROR");
  }
  return credential;
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(loadSession);
  const [loading, setLoading] = useState(() => !!loadSession());
  const loginRequestRef = useRef<Promise<User> | null>(null);

  // Validate existing session on mount
  useEffect(() => {
    const existing = loadSession();
    if (!existing) return;

    authClient
      .listPasskeys({}, authHeaders(existing.sessionToken))
      .then(() => {
        setUser(existing);
      })
      .catch((err) => {
        // Only a rejected session signs out; an outage or a deploy keeps it.
        if (err instanceof ConnectError && err.code === Code.Unauthenticated) {
          clearSession();
          setUser(null);
        } else {
          setUser(existing);
        }
      })
      .finally(() => setLoading(false));
  }, []);

  const login = useCallback(async () => {
    if (loginRequestRef.current) {
      return loginRequestRef.current;
    }

    const loginPromise = (async () => {
      // Step 1: LoginStart via gRPC
      const startResp = await authClient.loginStart({});

      // Step 2: Browser passkey ceremony
      let credential: PublicKeyCredential;
      try {
        credential = await reportingFailure(
          (reason) => reportFailure(startResp.challengeId, reason),
          () => askForPasskey(startResp.optionsJson),
        );
      } catch (err) {
        if (err instanceof DOMException && err.name === "NotAllowedError") {
          throw new Error("Passkey prompt was cancelled or timed out.", {
            cause: err,
          });
        }
        throw err;
      }

      const credentialJson = serializeAssertion(credential);

      // Step 3: LoginFinish via gRPC
      const finishResp = await authClient.loginFinish({
        challengeId: startResp.challengeId,
        credentialJson: JSON.stringify(credentialJson),
      });

      const newUser: User = {
        userId: finishResp.userId,
        username: finishResp.username,
        sessionToken: finishResp.sessionToken,
      };
      saveSession(newUser);
      setUser(newUser);
      return newUser;
    })();

    loginRequestRef.current = loginPromise;

    try {
      return await loginPromise;
    } finally {
      if (loginRequestRef.current === loginPromise) {
        loginRequestRef.current = null;
      }
    }
  }, []);

  const devLogin: ((username: string) => Promise<User>) | undefined = import.meta.env.DEV
    ? async (username: string) => {
        const { performDevLogin } = await import("./auth-dev");
        const newUser = await performDevLogin(username);
        saveSession(newUser);
        setUser(newUser);
        return newUser;
      }
    : undefined;

  const logout = useCallback(async () => {
    if (user) {
      try {
        await authClient.logout({}, authHeaders(user.sessionToken));
      } catch {
        // ignore — clearing local state regardless
      }
    }
    clearSession();
    setUser(null);
  }, [user]);

  return (
    <AuthContext.Provider value={{ user, loading, login, devLogin, logout }}>
      {children}
    </AuthContext.Provider>
  );
}
