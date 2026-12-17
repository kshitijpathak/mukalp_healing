import Link from "next/link";
import type { Metadata } from "next";
import { ArrowUpRight } from "lucide-react";
import { PageShell } from "@/components/page-shell";

export const metadata: Metadata = {
  title: "Contact Mukalp Healing",
  description: "Find the next step for enquiries and counselling session bookings with Mukalp Healing.",
  alternates: { canonical: "/contact" },
};

export default function ContactPage() {
  return (
    <PageShell eyebrow="CONTACT" title="A first step can be simple." intro="For current session options and appointment availability, start with the Mukalp booking page.">
      <div className="content-grid">
        <div className="content-tile"><p className="eyebrow">APPOINTMENTS</p><h2>Book a session</h2><p>Review the available online and in-person appointment options, session details and booking policies.</p><Link className="text-link" href="/book">Continue to booking <ArrowUpRight size={15} /></Link></div>
        <div className="content-tile"><p className="eyebrow">BEFORE YOU DECIDE</p><h2>Understand the practice</h2><p>Read about the practice, available formats and what to consider before confirming an appointment.</p><Link className="text-link" href="/about">About Mukalp <ArrowUpRight size={15} /></Link></div>
      </div>
    </PageShell>
  );
}
