export function hasPracticeRole(role: string | null, active: boolean): boolean {
  return active && (role === "owner" || role === "admin" || role === "therapist");
}
