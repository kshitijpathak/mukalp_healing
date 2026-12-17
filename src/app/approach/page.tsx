import type { Metadata } from "next";
import { PageShell } from "@/components/page-shell";

export const metadata: Metadata = {
  title: "Our Approach",
  description: "Understand the values that shape the counselling experience at Mukalp Healing.",
  alternates: { canonical: "/approach" },
};

const principles = [
  ["Start with listening", "Understanding what brings you to counselling begins with hearing your experience in your own words."],
  ["Make space for reflection", "Time and space to consider your experiences can help clarify what you want to explore."],
  ["Move at a considered pace", "The process should be responsive to the person and the conversation, rather than a fixed formula."],
  ["Review what is useful", "You and the therapist can reflect on what feels helpful and what may need to change."],
];

export default function ApproachPage() {
  return (
    <PageShell eyebrow="OUR APPROACH" title="There is no one-size-fits-all journey." intro="The experience of counselling is personal. Mukalp's intention is to offer a respectful space where an individual's needs, preferences and circumstances can guide the conversation.">
      <div className="content-block">{principles.map(([title, description], index) => <section className="content-block" key={title}><p className="eyebrow">0{index + 1}</p><h2>{title}</h2><p>{description}</p></section>)}</div>
      <div className="content-tile"><h2>Questions are welcome</h2><p>It is reasonable to ask about the therapist's qualifications, the approach used, session format, fees, confidentiality and whether the service is suitable for you before deciding to book.</p></div>
    </PageShell>
  );
}
