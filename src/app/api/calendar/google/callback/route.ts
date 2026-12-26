import { cookies } from "next/headers";
import { NextResponse } from "next/server";
import { createGoogleCalendarServerController, logOAuthStage, safeOAuthErrorCode } from "@/lib/calendar/google-calendar-server";

export const runtime = "nodejs";
export const dynamic = "force-dynamic";

const stateCookieName = "mukalp_google_calendar_oauth_state";
const stateCookiePath = "/api/calendar/google/callback";

function dashboardRedirect(request: Request, result: "connected" | "error") {
  const destination = new URL("/dashboard/calendar", request.url);
  destination.searchParams.set("calendar", result);
  const response = NextResponse.redirect(destination, { status: 303 });
  response.headers.set("Cache-Control", "no-store");
  return response;
}

export async function GET(request: Request) {
  const url = new URL(request.url);
  const cookieStore = await cookies();
  const stateCookie = cookieStore.get(stateCookieName)?.value ?? null;
  cookieStore.set(stateCookieName, "", {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: stateCookiePath,
    maxAge: 0,
  });

  try {
    logOAuthStage("server_setup", "started");
    let controller: Awaited<ReturnType<typeof createGoogleCalendarServerController>>["controller"];
    let userId: string;
    try {
      const server = await createGoogleCalendarServerController();
      controller = server.controller;
      userId = server.userId;
      logOAuthStage("server_setup", "succeeded");
    } catch (error) {
      logOAuthStage("server_setup", "failed", safeOAuthErrorCode(error));
      throw error;
    }
    await controller.completeCallback({
      stateCookie,
      returnedState: url.searchParams.get("state"),
      userId,
      code: url.searchParams.get("code"),
      providerError: url.searchParams.get("error"),
    });
    return dashboardRedirect(request, "connected");
  } catch (error) {
    logOAuthStage("callback", "failed", safeOAuthErrorCode(error));
    return dashboardRedirect(request, "error");
  }
}
