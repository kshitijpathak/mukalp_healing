import { NextResponse } from "next/server";
import { createGoogleCalendarServerController } from "@/lib/calendar/google-calendar-server";
import { CalendarOAuthError } from "@/lib/calendar/google-calendar-oauth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const stateCookieName = "mukalp_google_calendar_oauth_state";
const stateCookiePath = "/api/calendar/google/callback";

export async function GET(request: Request) {
  const url = new URL(request.url);
  const organizationSlug = url.searchParams.get("organizationSlug") ?? "";
  const rawMode = url.searchParams.get("mode") ?? "connect";
  if (rawMode !== "connect" && rawMode !== "reconnect") {
    return NextResponse.json({ error: "Invalid connection action" }, { status: 400 });
  }

  try {
    const { controller, userId } = await createGoogleCalendarServerController();
    const result = await controller.startConnection({
      userId,
      organizationSlug,
      mode: rawMode,
    });
    const response = NextResponse.redirect(result.authorizationUrl);
    response.cookies.set(stateCookieName, result.stateCookie, {
      httpOnly: true,
      secure: process.env.NODE_ENV === "production",
      sameSite: "lax",
      path: stateCookiePath,
      maxAge: 600,
    });
    response.headers.set("Cache-Control", "no-store");
    return response;
  } catch (error) {
    if (error instanceof CalendarOAuthError && error.code === "calendar_practitioner_membership_required") {
      return NextResponse.json({ error: "Active owner or therapist membership required" }, { status: 403 });
    }
    if (error instanceof CalendarOAuthError && error.code === "calendar_connection_not_found") {
      return NextResponse.json({ error: "Calendar connection not found" }, { status: 404 });
    }
    if (error instanceof Error && error.message === "Sign in required") {
      return NextResponse.json({ error: "Sign in required" }, { status: 401 });
    }
    return NextResponse.json({ error: "Unable to start Google Calendar connection" }, { status: 500 });
  }
}
