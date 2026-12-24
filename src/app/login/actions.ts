"use server";

import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { hasPracticeRole } from "@/lib/auth";

export async function login(formData: FormData) {
  const email = String(formData.get("email") ?? "").trim();
  const password = String(formData.get("password") ?? "");
  if (!email || !password) redirect("/login?error=credentials");
  const supabase = await createClient();
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });
  if (error || !data.user) redirect("/login?error=credentials");
  const { data: membership } = await supabase.from("organization_memberships").select("role,is_active,organizations!inner(is_active)").eq("user_id", data.user.id).eq("organizations.slug", "mukalp-healing").maybeSingle();
  const organization = membership?.organizations as unknown as { is_active: boolean } | null;
  if (!membership || !hasPracticeRole(membership.role, membership.is_active) || !organization?.is_active) {
    await supabase.auth.signOut();
    redirect("/login?error=access");
  }
  redirect("/dashboard");
}

export async function logout() {
  const supabase = await createClient();
  await supabase.auth.signOut();
  redirect("/login");
}
