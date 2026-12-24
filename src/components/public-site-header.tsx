import Image from "next/image";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { hasPracticeRole } from "@/lib/auth";
import { AccountMenu } from "@/components/account-menu";

const links = [
  { href: "/about", label: "About" },
  { href: "/services", label: "Services" },
  { href: "/approach", label: "Our approach" },
  { href: "/faqs", label: "FAQs" },
  { href: "/contact", label: "Contact" },
];

export async function PublicSiteHeader() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  let authenticatedMember = false;
  if (user) {
    const { data: membership } = await supabase.from("organization_memberships").select("role,is_active,organizations!inner(is_active)").eq("user_id", user.id).eq("organizations.slug", "mukalp-healing").maybeSingle();
    const organization = membership?.organizations as unknown as { is_active: boolean } | null;
    authenticatedMember = Boolean(membership && hasPracticeRole(membership.role, membership.is_active) && organization?.is_active);
  }
  return (
    <header className="site-header">
      <div className="site-header__inner">
        <Link href="/" className="brand-link" aria-label="Mukalp Healing home">
          <Image
            src="/Namita_Logos_2.png"
            alt="Mukalp Healing Space"
            width={220}
            height={170}
            priority
            className="brand-link__logo"
          />
        </Link>
        <nav className="desktop-nav" aria-label="Main navigation">
          {links.map((link) => (
            <Link key={link.href} href={link.href}>{link.label}</Link>
          ))}
        </nav>
        <AccountMenu authenticated={authenticatedMember} />
        <details className="mobile-nav">
          <summary aria-label="Open navigation menu"><span /><span /></summary>
          <nav aria-label="Mobile navigation">
            {links.map((link) => (
              <Link key={link.href} href={link.href}>{link.label}</Link>
            ))}
            <Link href="/book">Book a session</Link>
          </nav>
        </details>
      </div>
    </header>
  );
}
