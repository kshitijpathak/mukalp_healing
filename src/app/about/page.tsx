import Image from "next/image";
import type { Metadata } from "next";
import { PageShell } from "@/components/page-shell";

export const metadata: Metadata = {
  title: "About Mukalp Healing",
  description: "Learn about Mukalp Healing Space and its founding therapist, Namita Dhariwal.",
  alternates: { canonical: "/about" },
};

export default function AboutPage() {
  return (
    <PageShell eyebrow="ABOUT MUKALP" title="A practice built around the person." intro="Mukalp Healing Space is an independent counselling and wellbeing practice for individuals. It is a place to learn about the practice, explore available sessions and decide what feels right for you.">
      <div className="content-block content-grid">
        <div className="content-tile"><h2>What Mukalp stands for</h2><p>The name represents a space for reflection, understanding and personal growth. The practice aims to make it easier to take a considered first step towards exploring support.</p></div>
        <div className="content-tile"><h2>Who is behind it</h2><p>Namita Dhariwal is the founding therapist behind Mukalp Healing. Her professional profile, qualifications and approach will be presented here with verified details.</p></div>
      </div>
      <div className="content-block">
        <Image src="/images/about/Namita_Dhariwal.JPG" alt="Namita Dhariwal, founding therapist at Mukalp Healing" width={900} height={1100} sizes="(max-width: 700px) 100vw, 760px" style={{ width: "100%", height: "auto", borderRadius: 22 }} />
      </div>
      <div className="content-block"><h2>Our intention</h2><p>We believe that a first step should feel clear and respectful. That means explaining the available formats, sharing practical information before a booking and giving people room to make an informed choice.</p></div>
      <div className="content-tile"><h2>Professional information</h2><p>Qualifications, certifications, professional memberships, experience and languages will be published only after the practice confirms the exact details.</p></div>
    </PageShell>
  );
}
