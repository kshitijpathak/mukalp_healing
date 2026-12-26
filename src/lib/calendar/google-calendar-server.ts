import "server-only";

import {
  CalendarOAuthError,
  createGoogleCalendarOAuthController,
  exchangeGoogleAuthorizationCode,
  revokeGoogleRefreshToken,
  type TherapistMembership,
} from "@/lib/calendar/google-calendar-oauth";
import { createClient as createUserClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";

function logOAuthStage(
  stage: string,
  status: "started" | "succeeded" | "failed",
  errorCode?: string,
) {
  if (process.env.NODE_ENV !== "development") return;
  console.info(JSON.stringify({ event: "google_calendar_oauth_callback", stage, status, ...(errorCode ? { errorCode } : {}) }));
}

function safeOAuthErrorCode(error: unknown): string {
  if (error instanceof CalendarOAuthError) return error.code;
  if (error instanceof Error && error.message === "Google Calendar OAuth is not configured") {
    return "oauth_configuration_invalid";
  }
  if (error instanceof Error && error.message === "Sign in required") return "authentication_required";
  return "internal_error";
}

export { logOAuthStage, safeOAuthErrorCode };

function getGoogleConfig() {
  const clientId = process.env.GOOGLE_CLIENT_ID;
  const clientSecret = process.env.GOOGLE_CLIENT_SECRET;
  const redirectUri = process.env.GOOGLE_OAUTH_REDIRECT_URI;
  const stateSecret = process.env.GOOGLE_OAUTH_STATE_SECRET;
  if (!clientId || !clientSecret || !redirectUri || !stateSecret || stateSecret.length < 32) {
    throw new Error("Google Calendar OAuth is not configured");
  }
  return { clientId, clientSecret, redirectUri, stateSecret };
}

function normalizeMembership(data: unknown, userId: string): TherapistMembership | null {
  if (!data || typeof data !== "object") return null;
  const membership = data as {
    organization_id?: unknown;
    user_id?: unknown;
    role?: unknown;
    is_active?: unknown;
    organizations?: unknown;
  };
  const organization = membership.organizations as { is_active?: unknown } | null;
  if (
    typeof membership.organization_id !== "string" ||
    membership.user_id !== userId ||
    typeof membership.role !== "string" ||
    typeof membership.is_active !== "boolean" ||
    !organization ||
    organization.is_active !== true
  ) return null;
  return {
    organizationId: membership.organization_id,
    therapistUserId: userId,
    role: membership.role,
    active: membership.is_active,
  };
}

export async function createGoogleCalendarServerController() {
  const userClient = await createUserClient();
  const adminClient = createAdminClient();
  const config = getGoogleConfig();

  async function findMembership(input: {
    userId: string;
    organizationSlug?: string;
    organizationId?: string;
  }): Promise<TherapistMembership | null> {
    let query = userClient
      .from("organization_memberships")
      .select("organization_id,user_id,role,is_active,organizations!inner(is_active,slug)")
      .eq("user_id", input.userId)
      .eq("is_active", true);

    if (input.organizationSlug) query = query.eq("organizations.slug", input.organizationSlug);
    if (input.organizationId) query = query.eq("organization_id", input.organizationId);

    const { data, error } = await query.maybeSingle();
    if (error) return null;
    return normalizeMembership(data, input.userId);
  }

  async function findConnection(input: {
    organizationId: string;
    therapistUserId: string;
    connectionId?: string;
  }) {
    let query = adminClient
      .from("therapist_calendar_connections")
      .select("id,status")
      .eq("organization_id", input.organizationId)
      .eq("therapist_user_id", input.therapistUserId)
      .eq("provider", "google");
    if (input.connectionId) query = query.eq("id", input.connectionId);
    const { data, error } = await query.maybeSingle();
    return error || !data ? null : { id: data.id, status: data.status };
  }

  const { data: { user }, error: userError } = await userClient.auth.getUser();
  if (userError || !user) throw new Error("Sign in required");

  const controller = createGoogleCalendarOAuthController({
    ...config,
    onStage: logOAuthStage,
    findMembership,
    findConnection,
    exchangeCode: (code) => exchangeGoogleAuthorizationCode({
      code,
      clientId: config.clientId,
      clientSecret: config.clientSecret,
      redirectUri: config.redirectUri,
    }),
    saveConnection: async (input) => {
      const { data, error } = await adminClient.rpc("save_google_calendar_connection", {
        p_organization_id: input.organizationId,
        p_therapist_user_id: input.therapistUserId,
        p_calendar_id: input.calendarId,
        p_granted_scopes: input.scopes,
        p_refresh_token: input.refreshToken,
      });
      if (error || typeof data !== "string") throw new CalendarOAuthError("calendar_connection_save_failed");
      return data;
    },
    getRefreshToken: async (connectionId) => {
      const { data, error } = await adminClient.rpc("get_google_calendar_refresh_token", {
        p_connection_id: connectionId,
      });
      if (error) throw new Error("Unable to access the Google Calendar connection");
      return typeof data === "string" ? data : null;
    },
    revokeRefreshToken: revokeGoogleRefreshToken,
    disconnectConnection: async (connectionId) => {
      const { error } = await adminClient.rpc("disconnect_google_calendar_connection", {
        p_connection_id: connectionId,
      });
      if (error) throw new Error("Unable to remove the Google Calendar connection");
    },
  });

  return { controller, userId: user.id };
}
