"use server";

import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";

type ServiceInput = { id?: string; name: string; description: string; session_mode: "online" | "in_person" | "both"; duration_minutes: number; buffer_before_minutes: number; buffer_after_minutes: number; price_amount: number | null; currency: string; is_active: boolean; is_publicly_bookable: boolean };
const organizationSlug = "mukalp-healing";

async function authorizedClient() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error("Sign in required");
  const { data: member } = await supabase.from("organization_memberships").select("organization_id,role,is_active,organizations!inner(is_active)").eq("user_id", user.id).eq("organizations.slug", organizationSlug).maybeSingle();
  const org = member?.organizations as unknown as { is_active: boolean } | null;
  if (!member?.is_active || !org?.is_active || !["owner", "admin"].includes(member.role)) throw new Error("You do not have permission to manage services");
  return { supabase, organizationId: member.organization_id };
}

function parseInput(data: FormData): ServiceInput {
  const name = String(data.get("name") ?? "").trim();
  const mode = String(data.get("session_mode") ?? "");
  const currency = String(data.get("currency") ?? "INR").trim().toUpperCase();
  const duration = Number(data.get("duration_minutes"));
  const before = Number(data.get("buffer_before_minutes") ?? 0);
  const after = Number(data.get("buffer_after_minutes") ?? 0);
  const rawPrice = String(data.get("price_amount") ?? "").trim();
  const price = rawPrice === "" ? null : Number(rawPrice);
  if (name.length < 1 || name.length > 120 || !["online", "in_person", "both"].includes(mode) || !Number.isInteger(duration) || duration < 15 || duration > 240 || !Number.isInteger(before) || before < 0 || before > 120 || !Number.isInteger(after) || after < 0 || after > 120 || !/^[A-Z]{3}$/.test(currency) || (price !== null && (!Number.isFinite(price) || price < 0))) throw new Error("Check the service details and try again");
  const id = String(data.get("id") ?? "").trim();
  return { ...(id ? { id } : {}), name, description: String(data.get("description") ?? "").trim(), session_mode: mode as ServiceInput["session_mode"], duration_minutes: duration, buffer_before_minutes: before, buffer_after_minutes: after, price_amount: price, currency, is_active: data.get("is_active") === "on", is_publicly_bookable: data.get("is_publicly_bookable") === "on" };
}

export async function saveService(data: FormData) {
  const input = parseInput(data);
  const { supabase, organizationId } = await authorizedClient();
  const slug = input.name.toLowerCase().normalize("NFKD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 120);
  if (!slug) throw new Error("Enter a valid service name");
  const payload = { ...input, slug, organization_id: organizationId };
  const { error } = input.id ? await supabase.from("services").update(payload).eq("id", input.id).eq("organization_id", organizationId) : await supabase.from("services").insert(payload);
  if (error) throw new Error("Unable to save service. Check the name and try again.");
  revalidatePath("/dashboard/services"); revalidatePath("/services");
}

export async function setServiceActive(data: FormData) {
  const id = String(data.get("id") ?? "").trim();
  if (!id) throw new Error("Service is required");
  const { supabase, organizationId } = await authorizedClient();
  const { error } = await supabase.from("services").update({ is_active: data.get("active") === "true" }).eq("id", id).eq("organization_id", organizationId);
  if (error) throw new Error("Unable to update service status");
  revalidatePath("/dashboard/services"); revalidatePath("/services");
}
