import Link from "next/link";
import type { Metadata } from "next";
import { PageShell } from "@/components/page-shell";

export const metadata: Metadata = {
  title: "Frequently Asked Questions",
  description: "Answers to common questions about exploring and booking counselling with Mukalp Healing.",
  alternates: { canonical: "/faqs" },
};

const faqs = [
  { q: "Who can enquire about sessions?", a: "The practice is designed for individuals who would like to explore counselling. If you are unsure whether the service is appropriate for your circumstances, raise that question before booking." },
  { q: "Are sessions available online and in person?", a: "Mukalp plans to offer both online and in-person sessions. In-person location and appointment availability should be confirmed through the booking process." },
  { q: "How do I get started?", a: "Visit the booking page to review the current session options and availability. The current booking process is hosted on Tealfeed." },
  { q: "What should I check before confirming a booking?", a: "Review the session format, duration, fee, availability and cancellation or rescheduling policy shown during booking. You can ask practical questions before confirming." },
  { q: "Is the website an emergency service?", a: "No. The website and booking channel are not monitored as emergency or crisis services. If you or someone else is in immediate danger, contact local emergency services." },
];

export default function FAQsPage() {
  return (
    <PageShell eyebrow="HELPFUL INFORMATION" title="Questions before you begin." intro="A few practical answers to help you understand the practice and decide on your next step.">
      <div className="faq-list">{faqs.map((faq) => <details className="faq-item" key={faq.q}><summary>{faq.q}</summary><p>{faq.a}</p></details>)}</div>
      <p style={{ marginTop: 35 }}>Still have a practical question? Visit the <Link className="text-link" href="/contact">contact page</Link>.</p>
    </PageShell>
  );
}
