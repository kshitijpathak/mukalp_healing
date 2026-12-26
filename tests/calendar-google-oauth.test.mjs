import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";
import ts from "typescript";

const oauthSource = await readFile(new URL("../src/lib/calendar/google-calendar-oauth.ts", import.meta.url), "utf8");
const transpiledOAuth = ts.transpileModule(oauthSource, {
  compilerOptions: { module: ts.ModuleKind.ESNext, target: ts.ScriptTarget.ES2022 },
}).outputText;
const oauth = await import(`data:text/javascript;base64,${Buffer.from(transpiledOAuth).toString("base64")}`);
const {
  CalendarOAuthError,
  createGoogleCalendarOAuthController,
  exchangeGoogleAuthorizationCode,
  revokeGoogleRefreshToken,
} = oauth;

const organizationId = "20000000-0000-4000-8000-000000000001";
const therapistId = "10000000-0000-4000-8000-000000000003";
const otherTherapistId = "10000000-0000-4000-8000-000000000004";
const connectionId = "55000000-0000-4000-8000-000000000001";
const scopes = [
  "https://www.googleapis.com/auth/calendar.freebusy",
  "https://www.googleapis.com/auth/calendar.events.owned",
];
const scope = scopes.join(" ");

function harness(overrides = {}) {
  const calls = [];
  const membership = {
    organizationId,
    therapistUserId: therapistId,
    role: "therapist",
    active: true,
  };
  const connection = { id: connectionId, status: "connected" };
  const dependencies = {
    clientId: "google-client-id",
    redirectUri: "http://localhost:3000/api/calendar/google/callback",
    stateSecret: "calendar-state-secret-that-is-long-enough-for-hmac",
    findMembership: async (query) => {
      calls.push(["findMembership", query]);
      if (overrides.membership === null) return null;
      const value = overrides.membership ?? membership;
      if (query.organizationId && query.organizationId !== value.organizationId) return null;
      return value;
    },
    findConnection: async (query) => {
      calls.push(["findConnection", query]);
      if (overrides.connection === null) return null;
      const value = overrides.connection ?? connection;
      if (query.organizationId !== organizationId || query.therapistUserId !== therapistId) return null;
      if (query.connectionId && query.connectionId !== value.id) return null;
      return value;
    },
    exchangeCode: async (code) => {
      calls.push(["exchangeCode", code]);
      return overrides.tokens ?? { refreshToken: "google-refresh-secret", scopes };
    },
    saveConnection: async (input) => {
      calls.push(["saveConnection", input]);
      return connectionId;
    },
    getRefreshToken: async (id) => {
      calls.push(["getRefreshToken", id]);
      return "google-refresh-secret";
    },
    revokeRefreshToken: async (token) => calls.push(["revokeRefreshToken", token]),
    disconnectConnection: async (id) => calls.push(["disconnectConnection", id]),
    now: () => 1_800_000_000_000,
    ...overrides.dependencies,
  };
  return { controller: createGoogleCalendarOAuthController(dependencies), calls };
}

test("OAuth success requests offline Calendar access and stores tokens server-side", async () => {
  const { controller, calls } = harness({ connection: null });
  const started = await controller.startConnection({
    userId: therapistId,
    organizationSlug: "mukalp-healing",
  });
  const authorizationUrl = new URL(started.authorizationUrl);
  assert.equal(authorizationUrl.searchParams.get("access_type"), "offline");
  assert.equal(authorizationUrl.searchParams.get("scope"), scope);
  assert.equal(authorizationUrl.searchParams.get("response_type"), "code");
  assert.equal(authorizationUrl.searchParams.get("prompt"), "consent");
  assert.equal(authorizationUrl.searchParams.has("client_secret"), false);

  const result = await controller.completeCallback({
    stateCookie: started.stateCookie,
    returnedState: authorizationUrl.searchParams.get("state"),
    userId: therapistId,
    code: "mock-authorization-code",
    providerError: null,
  });
  assert.deepEqual(result, { connectionId });
  assert.deepEqual(calls.find(([name]) => name === "saveConnection")[1], {
    organizationId,
    therapistUserId: therapistId,
    calendarId: "primary",
    scopes,
    refreshToken: "google-refresh-secret",
  });
});

test("OAuth callback rejects a mismatched state before exchanging a code", async () => {
  const { controller, calls } = harness({ connection: null });
  const started = await controller.startConnection({
    userId: therapistId,
    organizationSlug: "mukalp-healing",
  });
  await assert.rejects(
    controller.completeCallback({
      stateCookie: started.stateCookie,
      returnedState: "attacker-controlled-state",
      userId: therapistId,
      code: "mock-code",
      providerError: null,
    }),
    (error) => error instanceof CalendarOAuthError && error.code === "oauth_state_mismatch",
  );
  assert.equal(calls.some(([name]) => name === "exchangeCode"), false);
});

test("OAuth callback rejects the connection unless both requested scopes are granted", async () => {
  const { controller } = harness({ tokens: { refreshToken: "google-refresh-secret", scopes: [scopes[0]] } });
  const started = await controller.startConnection({
    userId: therapistId,
    organizationSlug: "mukalp-healing",
  });
  const authorizationUrl = new URL(started.authorizationUrl);
  await assert.rejects(
    controller.completeCallback({
      stateCookie: started.stateCookie,
      returnedState: authorizationUrl.searchParams.get("state"),
      userId: therapistId,
      code: "mock-code",
      providerError: null,
    }),
    (error) => error instanceof CalendarOAuthError && error.code === "google_calendar_scope_missing",
  );
});

test("an active practice owner can connect their own calendar", async () => {
  const { controller } = harness({
    connection: null,
    membership: {
      organizationId,
      therapistUserId: therapistId,
      role: "owner",
      active: true,
    },
  });
  const started = await controller.startConnection({
    userId: therapistId,
    organizationSlug: "mukalp-healing",
  });
  assert.equal(new URL(started.authorizationUrl).searchParams.get("access_type"), "offline");
});

test("reconnect forces consent and preserves an existing Vault token if Google omits a new one", async () => {
  const { controller, calls } = harness({ tokens: { refreshToken: null, scopes } });
  const started = await controller.startConnection({
    userId: therapistId,
    organizationSlug: "mukalp-healing",
    mode: "reconnect",
  });
  const authorizationUrl = new URL(started.authorizationUrl);
  assert.equal(authorizationUrl.searchParams.get("prompt"), "consent");

  await controller.completeCallback({
    stateCookie: started.stateCookie,
    returnedState: authorizationUrl.searchParams.get("state"),
    userId: therapistId,
    code: "mock-reconnect-code",
    providerError: null,
  });
  assert.equal(calls.some(([name, value]) => name === "findConnection" && value.connectionId === connectionId), true);
  assert.equal(calls.find(([name]) => name === "saveConnection")[1].refreshToken, null);
});

test("disconnect revokes the stored Google refresh token before deleting its Vault mapping", async () => {
  const { controller, calls } = harness();
  const result = await controller.disconnect({
    userId: therapistId,
    organizationSlug: "mukalp-healing",
    connectionId,
  });
  assert.deepEqual(result, { disconnected: true });
  assert.deepEqual(calls.slice(-3), [
    ["getRefreshToken", connectionId],
    ["revokeRefreshToken", "google-refresh-secret"],
    ["disconnectConnection", connectionId],
  ]);
});

test("a therapist cannot connect to a different organisation or disconnect another therapist's connection", async () => {
  const { controller, calls } = harness({ membership: null });
  await assert.rejects(
    controller.startConnection({ userId: therapistId, organizationSlug: "another-practice" }),
    (error) => error instanceof CalendarOAuthError && error.code === "calendar_practitioner_membership_required",
  );
  await assert.rejects(
    controller.disconnect({
      userId: otherTherapistId,
      organizationSlug: "mukalp-healing",
      connectionId,
    }),
    (error) => error instanceof CalendarOAuthError && error.code === "calendar_practitioner_membership_required",
  );
  assert.equal(calls.some(([name]) => name === "revokeRefreshToken"), false);
});

test("a therapist-scoped connection lookup hides connection IDs from another tenant", async () => {
  const { controller, calls } = harness({
    dependencies: {
      findMembership: async ({ userId }) => ({
        organizationId: "20000000-0000-4000-8000-000000000002",
        therapistUserId: userId,
        role: "therapist",
        active: true,
      }),
    },
  });
  await assert.rejects(
    controller.disconnect({
      userId: therapistId,
      organizationSlug: "other-practice",
      connectionId,
    }),
    (error) => error instanceof CalendarOAuthError && error.code === "calendar_connection_not_found",
  );
  assert.equal(calls.some(([name]) => name === "getRefreshToken"), false);
});

test("authorization-code exchange and Google revocation use mocked server requests", async () => {
  const requests = [];
  const fetcher = async (url, options) => {
    requests.push([url, options]);
    if (String(url).endsWith("/token")) {
      return Response.json({
        access_token: "access-token-only-in-memory",
        refresh_token: "refresh-token-for-vault",
        token_type: "Bearer",
        scope,
      });
    }
    return new Response(null, { status: 200 });
  };
  const tokens = await exchangeGoogleAuthorizationCode({
    code: "one-time-code",
    clientId: "client-id",
    clientSecret: "client-secret",
    redirectUri: "http://localhost:3000/api/calendar/google/callback",
    fetcher,
  });
  await revokeGoogleRefreshToken(tokens.refreshToken, fetcher);
  assert.deepEqual(tokens, { refreshToken: "refresh-token-for-vault", scopes });
  assert.equal(requests[0][1].body.get("client_secret"), "client-secret");
  assert.equal(requests[1][1].body.get("token"), "refresh-token-for-vault");
});
