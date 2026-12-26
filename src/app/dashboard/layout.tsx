import Link from "next/link";
import { requirePracticeMember } from "@/lib/practice-session";
import { logout } from "@/app/login/actions";

const nav = [
  { label: "Overview", href: "/dashboard", roles: ["owner", "admin", "therapist"] },
  { label: "Services", href: "/dashboard/services", roles: ["owner", "admin"] },
  { label: "Packages", roles: ["owner", "admin"] },
  { label: "Availability", roles: ["owner", "admin", "therapist"] },
  { label: "Calendar", href: "/dashboard/calendar", roles: ["owner", "admin", "therapist"] },
  { label: "Appointments", roles: ["owner", "admin", "therapist"] },
  { label: "Settings", roles: ["owner", "admin"] },
];

export default async function DashboardLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const { role } = await requirePracticeMember();
  return <div className="dashboard-shell"><aside className="dashboard-sidebar"><Link className="dashboard-brand" href="/dashboard">Mukalp <span>Practice space</span></Link><nav aria-label="Practice navigation">{nav.filter((item) => item.roles.includes(role)).map((item) => item.href ? <Link key={item.label} href={item.href}>{item.label}</Link> : <span className="dashboard-nav-disabled" key={item.label} aria-disabled="true">{item.label}<small>Coming soon</small></span>)}</nav><div className="dashboard-sidebar__bottom"><span className="dashboard-role">{role}</span><form action={logout}><button type="submit">Sign out</button></form></div></aside><div className="dashboard-content">{children}</div></div>;
}
