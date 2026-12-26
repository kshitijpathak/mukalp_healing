const GOOGLE_AUTHORIZATION_ENDPOINT = "https://accounts.google.com/o/oauth2/v2/auth";
const GOOGLE_CALENDAR_SCOPES = [
  "https://www.googleapis.com/auth/calendar.freebusy",
  "https://www.googleapis.com/auth/calendar.events.owned",
] as const;
const OAUTH_STATE_TTL_MS = 10 * 60 * 1000;

export type CalendarOAuthMode = "connect" | "reconnect";

export type TherapistMembership = {
  organizationId: string;
  therapistUserId: string;
  role: string;
  active: boolean;
};

type ConnectionRef = { id: string; status: string } | null;

type OAuthStatePayload = {
  state: string;
  organizationId: string;
  organizationSlug: string;
  therapistUserId: string;
  connectionId: string | null;
  mode: CalendarOAuthMode;
  expiresAt: number;
};

export type GoogleOAuthTokens = {
  refreshToken: string | null;
  scopes: string[];
};

type OAuthDependencies = {
  clientId: string;
  redirectUri: string;
  stateSecret: string;
  findMembership: (input: {
    userId: string;
    organizationSlug?: string;
    organizationId?: string;
  }) => Promise<TherapistMembership | null>;
  findConnection: (input: {
    organizationId: string;
    therapistUserId: string;
    connectionId?: string;
  }) => Promise<ConnectionRef>;
  exchangeCode: (code: string) => Promise<GoogleOAuthTokens>;
  saveConnection: (input: {
    organizationId: string;
    therapistUserId: string;
    calendarId: string;
    scopes: string[];
    refreshToken: string | null;
  }) => Promise<string>;
  getRefreshToken: (connectionId: string) => Promise<string | null>;
  revokeRefreshToken: (refreshToken: string) => Promise<void>;
  disconnectConnection: (connectionId: string) => Promise<void>;
  onStage?: (stage: string, status: "started" | "succeeded" | "failed", errorCode?: string) => void;
  now?: () => number;
};

export class CalendarOAuthError extends Error {
  readonly code: string;

  constructor(code: string) {
    super(code);
    this.code = code;
    this.name = "CalendarOAuthError";
  }
}

function encodeBase64Url(value: Uint8Array): string {
  let binary = "";
  for (const byte of value) binary += String.fromCharCode(byte);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/u, "");
}

function decodeBase64Url(value: string): Uint8Array {
  const normalized = value.replaceAll("-", "+").replaceAll("_", "/");
  const padded = normalized.padEnd(Math.ceil(normalized.length / 4) * 4, "=");
  const binary = atob(padded);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function toArrayBuffer(value: Uint8Array): ArrayBuffer {
  const buffer = new ArrayBuffer(value.byteLength);
  new Uint8Array(buffer).set(value);
  return buffer;
}

async function getHmacKey(secret: string): Promise<CryptoKey> {
  if (secret.length < 32) throw new CalendarOAuthError("oauth_configuration_invalid");
  return crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign", "verify"],
  );
}

async function signPayload(payload: OAuthStatePayload, secret: string): Promise<string> {
  const encodedPayload = encodeBase64Url(new TextEncoder().encode(JSON.stringify(payload)));
  const key = await getHmacKey(secret);
  const signature = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(encodedPayload));
  return `${encodedPayload}.${encodeBase64Url(new Uint8Array(signature))}`;
}

async function verifyPayload(value: string, secret: string): Promise<OAuthStatePayload | null> {
  const [encodedPayload, encodedSignature, extra] = value.split(".");
  if (!encodedPayload || !encodedSignature || extra !== undefined) return null;
  try {
    const key = await getHmacKey(secret);
    const valid = await crypto.subtle.verify(
      "HMAC",
      key,
      toArrayBuffer(decodeBase64Url(encodedSignature)),
      new TextEncoder().encode(encodedPayload),
    );
    if (!valid) return null;
    const parsed: unknown = JSON.parse(new TextDecoder().decode(decodeBase64Url(encodedPayload)));
    if (!parsed || typeof parsed !== "object") return null;
    const payload = parsed as Partial<OAuthStatePayload>;
    if (
      typeof payload.state !== "string" ||
      typeof payload.organizationId !== "string" ||
      typeof payload.organizationSlug !== "string" ||
      typeof payload.therapistUserId !== "string" ||
      !(payload.connectionId === null || typeof payload.connectionId === "string") ||
      !(payload.mode === "connect" || payload.mode === "reconnect") ||
      typeof payload.expiresAt !== "number"
    ) return null;
    return payload as OAuthStatePayload;
  } catch {
    return null;
  }
}

function randomState(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return [...bytes].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

function canConnectCalendar(
  membership: TherapistMembership | null,
  userId: string,
  organizationId?: string,
): membership is TherapistMembership {
  return Boolean(
    membership &&
    membership.active &&
    (membership.role === "therapist" || membership.role === "owner") &&
    membership.therapistUserId === userId &&
    (!organizationId || membership.organizationId === organizationId),
  );
}

export function createGoogleCalendarOAuthController(deps: OAuthDependencies) {
  const now = deps.now ?? Date.now;
  async function runStage<T>(stage: string, operation: () => Promise<T> | T): Promise<T> {
    deps.onStage?.(stage, "started");
    try {
      const result = await operation();
      deps.onStage?.(stage, "succeeded");
      return result;
    } catch (error) {
      deps.onStage?.(
        stage,
        "failed",
        error instanceof CalendarOAuthError ? error.code : "internal_error",
      );
      throw error;
    }
  }

  return {
    async startConnection(input: {
      userId: string;
      organizationSlug: string;
      mode?: CalendarOAuthMode;
    }) {
      const mode = input.mode ?? "connect";
      if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/u.test(input.organizationSlug)) {
        throw new CalendarOAuthError("organization_invalid");
      }
      const membership = await deps.findMembership({
        userId: input.userId,
        organizationSlug: input.organizationSlug,
      });
      if (!canConnectCalendar(membership, input.userId)) {
        throw new CalendarOAuthError("calendar_practitioner_membership_required");
      }

      const connection = await deps.findConnection({
        organizationId: membership.organizationId,
        therapistUserId: input.userId,
      });
      if (mode === "reconnect" && !connection) {
        throw new CalendarOAuthError("calendar_connection_not_found");
      }

      const payload: OAuthStatePayload = {
        state: randomState(),
        organizationId: membership.organizationId,
        organizationSlug: input.organizationSlug,
        therapistUserId: input.userId,
        connectionId: connection?.id ?? null,
        mode,
        expiresAt: now() + OAUTH_STATE_TTL_MS,
      };
      const stateCookie = await signPayload(payload, deps.stateSecret);
      const authorizationUrl = new URL(GOOGLE_AUTHORIZATION_ENDPOINT);
      authorizationUrl.search = new URLSearchParams({
        client_id: deps.clientId,
        redirect_uri: deps.redirectUri,
        response_type: "code",
        scope: GOOGLE_CALENDAR_SCOPES.join(" "),
        access_type: "offline",
        prompt: "consent",
        state: payload.state,
      }).toString();

      return { authorizationUrl: authorizationUrl.toString(), stateCookie };
    },

    async completeCallback(input: {
      stateCookie: string | null;
      returnedState: string | null;
      userId: string;
      code: string | null;
      providerError: string | null;
    }) {
      const payload = await runStage("state_validation", async () => {
        if (!input.stateCookie || !input.returnedState) {
          throw new CalendarOAuthError("oauth_state_missing");
        }
        const verified = await verifyPayload(input.stateCookie, deps.stateSecret);
        if (!verified || verified.expiresAt <= now() || verified.state !== input.returnedState) {
          throw new CalendarOAuthError("oauth_state_mismatch");
        }
        return verified;
      });

      await runStage("session_validation", () => {
        if (payload.therapistUserId !== input.userId) {
          throw new CalendarOAuthError("oauth_session_mismatch");
        }
        return true;
      });
      await runStage("provider_response_validation", () => {
        if (input.providerError) throw new CalendarOAuthError("google_authorization_denied");
        if (!input.code) throw new CalendarOAuthError("oauth_code_missing");
        return true;
      });

      await runStage("membership_validation", async () => {
        const membership = await deps.findMembership({
          userId: input.userId,
          organizationId: payload.organizationId,
        });
        if (!canConnectCalendar(membership, input.userId, payload.organizationId)) {
          throw new CalendarOAuthError("calendar_practitioner_membership_required");
        }
        return true;
      });

      if (payload.connectionId) {
        await runStage("reconnect_connection_validation", async () => {
          const currentConnection = await deps.findConnection({
            organizationId: payload.organizationId,
            therapistUserId: input.userId,
            connectionId: payload.connectionId as string,
          });
          if (!currentConnection || currentConnection.id !== payload.connectionId) {
            throw new CalendarOAuthError("calendar_connection_changed");
          }
          return true;
        });
      }

      const tokens = await runStage("authorization_code_exchange", () => deps.exchangeCode(input.code as string));
      await runStage("scope_validation", () => {
        if (!GOOGLE_CALENDAR_SCOPES.every((scope) => tokens.scopes.includes(scope))) {
          throw new CalendarOAuthError("google_calendar_scope_missing");
        }
        return true;
      });
      const connectionId = await runStage("vault_persistence", () => deps.saveConnection({
          organizationId: payload.organizationId,
          therapistUserId: input.userId,
          calendarId: "primary",
          scopes: tokens.scopes,
          refreshToken: tokens.refreshToken,
        }));
      return { connectionId };
    },

    async disconnect(input: {
      userId: string;
      organizationSlug: string;
      connectionId: string;
    }) {
      if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/u.test(input.organizationSlug)) {
        throw new CalendarOAuthError("organization_invalid");
      }
      const membership = await deps.findMembership({
        userId: input.userId,
        organizationSlug: input.organizationSlug,
      });
      if (!canConnectCalendar(membership, input.userId)) {
        throw new CalendarOAuthError("calendar_practitioner_membership_required");
      }
      const connection = await deps.findConnection({
        organizationId: membership.organizationId,
        therapistUserId: input.userId,
        connectionId: input.connectionId,
      });
      if (!connection || connection.id !== input.connectionId) {
        throw new CalendarOAuthError("calendar_connection_not_found");
      }

      const refreshToken = await deps.getRefreshToken(connection.id);
      if (refreshToken) await deps.revokeRefreshToken(refreshToken);
      await deps.disconnectConnection(connection.id);
      return { disconnected: true };
    },
  };
}

export async function exchangeGoogleAuthorizationCode(input: {
  code: string;
  clientId: string;
  clientSecret: string;
  redirectUri: string;
  fetcher?: typeof fetch;
}): Promise<GoogleOAuthTokens> {
  const fetcher = input.fetcher ?? fetch;
  const body = new URLSearchParams({
    code: input.code,
    client_id: input.clientId,
    client_secret: input.clientSecret,
    redirect_uri: input.redirectUri,
    grant_type: "authorization_code",
  });
  const response = await fetcher("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body,
    cache: "no-store",
  });
  if (!response.ok) throw new CalendarOAuthError("google_token_exchange_failed");
  const result: unknown = await response.json();
  if (!result || typeof result !== "object") throw new CalendarOAuthError("google_token_response_invalid");
  const tokenResult = result as { access_token?: unknown; refresh_token?: unknown; scope?: unknown; token_type?: unknown };
  if (
    typeof tokenResult.access_token !== "string" ||
    tokenResult.token_type !== "Bearer" ||
    typeof tokenResult.scope !== "string"
  ) throw new CalendarOAuthError("google_token_response_invalid");
  return {
    refreshToken: typeof tokenResult.refresh_token === "string" ? tokenResult.refresh_token : null,
    scopes: tokenResult.scope.split(/\s+/u).filter(Boolean),
  };
}

export async function revokeGoogleRefreshToken(
  refreshToken: string,
  fetcher: typeof fetch = fetch,
): Promise<void> {
  const response = await fetcher("https://oauth2.googleapis.com/revoke", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ token: refreshToken }),
    cache: "no-store",
  });
  if (!response.ok && response.status !== 400) {
    throw new CalendarOAuthError("google_token_revocation_failed");
  }
}
