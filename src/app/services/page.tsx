import Link from "next/link";
import type { Metadata } from "next";
import { ArrowUpRight } from "lucide-react";
import { PageShell } from "@/components/page-shell";

export const metadata: Metadata = {
  title: "Counselling Sessions",
  description: "Explore individual counselling sessions with Mukalp Healing, available online and in person.",
  alternates: { canonical: "/services" },
};

export default function ServicesPage() {
  return (
    <PageShell eyebrow="SESSIONS" title="A format that fits your circumstances." intro="Mukalp Healing offers individual counselling through online and in-person session formats. You can explore the options and current availability through the booking page.">
      <div className="content-grid">
        <article className="content-tile"><p className="eyebrow">ONLINE</p><h2>Online sessions</h2><p>Connect remotely from a private space that works for you. Before booking, consider whether you have a quiet, confidential place and a reliable connection.</p><Link className="text-link" href="/book">Explore availability <ArrowUpRight size={15} /></Link></article>
        <article className="content-tile"><p className="eyebrow">IN PERSON</p><h2>In-person sessions</h2><p>Meet in person, subject to the practice's confirmed location and available appointment times. Location details should be checked before making a booking.</p><Link className="text-link" href="/book">Explore availability <ArrowUpRight size={15} /></Link></article>
      </div>
      <div className="content-block" style={{ marginTop: 44 }}><h2>Before you book</h2><p>Session duration, fees, suitability and current availability are shown through the booking process. Please review the details and booking policies before confirming an appointment.</p></div>
    </PageShell>
  );
}
