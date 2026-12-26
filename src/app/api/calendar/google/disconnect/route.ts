import { NextResponse } from "next/server";
import { createGoogleCalendarServerController } from "@/lib/calendar/google-calendar-server";
import { CalendarOAuthError } from "@/lib/calendar/google-calendar-oauth";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/iu;

export async function POST(request: Request) {
  const origin = request.headers.get("origin");
  if (!origin || origin !== new URL(request.url).origin) {
    return NextResponse.json({ error: "Invalid request origin" }, { status: 403 });
  }

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ error: "Invalid request body" }, { status: 400 });
  }
  if (!body || typeof body !== "object") {
    return NextResponse.json({ error: "Invalid request body" }, { status: 400 });
  }
  const input = body as { organizationSlug?: unknown; connectionId?: unknown };
  if (
    typeof input.organizationSlug !== "string" ||
    typeof input.connectionId !== "string" ||
    !uuidPattern.test(input.connectionId)
  ) return NextResponse.json({ error: "A valid organisation and connection are required" }, { status: 400 });

  try {
    const { controller, userId } = await createGoogleCalendarServerController();
    await controller.disconnect({
      userId,
      organizationSlug: input.organizationSlug,
      connectionId: input.connectionId,
    });
    return NextResponse.json({ disconnected: true }, { headers: { "Cache-Control": "no-store" } });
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
    return NextResponse.json({ error: "Unable to disconnect Google Calendar" }, { status: 502 });
  }
}
