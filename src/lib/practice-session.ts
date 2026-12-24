import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { hasPracticeRole } from "@/lib/auth";

export async function requirePracticeMember() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: membership } = await supabase.from("organization_memberships").select("organization_id,role,is_active,organizations!inner(is_active)").eq("user_id", user.id).eq("organizations.slug", "mukalp-healing").maybeSingle();
  const organization = membership?.organizations as unknown as { is_active: boolean } | null;
  if (!membership || !hasPracticeRole(membership.role, membership.is_active) || !organization?.is_active) {
    await supabase.auth.signOut();
    redirect("/login?error=access");
  }
  return { supabase, user, role: membership.role, organizationId: membership.organization_id };
}
