"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createGoogleCalendarServerController } from "@/lib/calendar/google-calendar-server";

export async function disconnectGoogleCalendar(formData: FormData) {
  const connectionId = String(formData.get("connection_id") ?? "");
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/iu.test(connectionId)) {
    redirect("/dashboard/calendar?calendar=error");
  }

  try {
    const { controller, userId } = await createGoogleCalendarServerController();
    await controller.disconnect({
      userId,
      organizationSlug: "mukalp-healing",
      connectionId,
    });
    revalidatePath("/dashboard/calendar");
  } catch {
    redirect("/dashboard/calendar?calendar=error");
  }
  redirect("/dashboard/calendar?calendar=disconnected");
}
