import { requirePracticeMember } from "@/lib/practice-session";
import { disconnectGoogleCalendar } from "./actions";

export const metadata = { title: "Google Calendar connection", robots: { index: false, follow: false } };

export default async function CalendarSettingsPage({
  searchParams,
}: {
  searchParams: Promise<{ calendar?: string }>;
}) {
  const { supabase, role, organizationId, user } = await requirePracticeMember();
  const { calendar } = await searchParams;
  const mayConnect = role === "owner" || role === "therapist";
  const { data: connection } = mayConnect
    ? await supabase
        .from("therapist_calendar_connections")
        .select("id,status,last_successful_sync_at")
        .eq("organization_id", organizationId)
        .eq("therapist_user_id", user.id)
        .eq("provider", "google")
        .maybeSingle()
    : { data: null };

  let statusMessage: string | null = null;
  if (calendar === "connected") statusMessage = "Google Calendar is connected to your primary calendar.";
  if (calendar === "disconnected") statusMessage = "Google Calendar was disconnected and its saved refresh token was removed.";
  if (calendar === "error") statusMessage = "The calendar connection could not be completed. Try again or reconnect.";

  return (
    <main className="service-admin">
      <div className="service-admin__inner">
        <header className="service-heading">
          <div>
            <p className="eyebrow">Practice workspace</p>
            <h1>Google Calendar</h1>
            <p>Connect your calendar to prepare for appointment availability and event synchronisation.</p>
          </div>
        </header>
        {statusMessage && <p role="status" className="service-empty">{statusMessage}</p>}
        {!mayConnect ? (
          <section className="service-item">
            <h2>Therapist-owned connection</h2>
            <p>Each therapist connects and disconnects their own Google Calendar.</p>
          </section>
        ) : (
          <section className="service-item" aria-labelledby="calendar-connection-title">
            <div className="service-item__top">
              <span className={`service-status${connection?.status === "connected" ? "" : " service-status--off"}`}>
                {connection?.status === "connected" ? "Connected" : connection?.status === "reauthorization_required" ? "Reconnect needed" : "Not connected"}
              </span>
              <span className="service-visibility">Primary calendar</span>
            </div>
            <h2 id="calendar-connection-title">Your connection</h2>
            <p>Access is limited to Calendar events. Refresh credentials stay on the server in Supabase Vault.</p>
            {connection?.last_successful_sync_at && (
              <p>
                Last successful sync: <time dateTime={connection.last_successful_sync_at}>
                  {new Date(connection.last_successful_sync_at).toISOString().replace("T", " ").replace(".000Z", " UTC")}
                </time>
              </p>
            )}
            <div className="service-item__actions">
              {!connection || connection.status === "disconnected" ? (
                <a className="button" href="/api/calendar/google/connect?organizationSlug=mukalp-healing">Connect Google Calendar</a>
              ) : (
                <>
                  <a className="button" href="/api/calendar/google/connect?organizationSlug=mukalp-healing&amp;mode=reconnect">Reconnect Google Calendar</a>
                  <form action={disconnectGoogleCalendar}>
                    <input type="hidden" name="connection_id" value={connection.id} />
                    <button className="button button--quiet" type="submit">Disconnect</button>
                  </form>
                </>
              )}
            </div>
            <p className="service-empty">Calendar event synchronisation is not active yet.</p>
          </section>
        )}
      </div>
    </main>
  );
}
