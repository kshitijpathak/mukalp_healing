import Image from "next/image";
import Link from "next/link";
import { ArrowUpRight, MoveUpRight } from "lucide-react";
import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Counselling and Wellbeing for Individuals",
  description: "Explore Mukalp Healing, a counselling and wellbeing practice offering online and in-person sessions for individuals.",
  alternates: { canonical: "/" },
};

const supportOptions = [
  { number: "01", title: "A space to talk", description: "A thoughtful place to pause, put words to what is happening and explore what matters to you." },
  { number: "02", title: "Room to reflect", description: "Make time to notice your experiences, perspectives and the patterns you may want to understand." },
  { number: "03", title: "Support at your pace", description: "Explore a way of working that feels appropriate to your needs, preferences and circumstances." },
];
const steps = [
  { number: "01", title: "Explore", text: "Read about the practice and the available session formats." },
  { number: "02", title: "Choose", text: "Consider whether an online or in-person session suits you." },
  { number: "03", title: "Connect", text: "Use the booking page to view the current appointment options." },
];

export default function HomePage() {
  return (
    <main>
      <section className="hero">
        <div className="hero__inner">
          <div className="hero__copy">
            <p className="eyebrow">MUKALP HEALING SPACE</p>
            <h1>A space to <em>return</em> to yourself.</h1>
            <p className="hero__lead">Thoughtful counselling for individuals, with online and in-person sessions. A place to pause, understand your experiences and take your next step at your pace.</p>
            <div className="hero__actions">
              <Link className="button" href="/book">Explore sessions <ArrowUpRight size={17} aria-hidden="true" /></Link>
              <Link className="button button--outline" href="/about">Discover Mukalp</Link>
            </div>
            <p className="hero__note">Personal. Considered. Grounded in the individual.</p>
          </div>
          <div className="hero-art" aria-hidden="true">
            <div className="hero-art__glow" />
            <div className="hero-art__ring" />
            <div className="hero-art__ring hero-art__ring--two" />
            <div className="hero-art__orb" />
            <svg className="hero-art__line" viewBox="0 0 600 520" fill="none">
              <path d="M73 352 C85 202 178 103 287 146 C360 174 359 273 300 285 C234 298 219 218 280 145 C339 75 398 94 443 143 C483 185 519 173 515 107" />
              <path d="M74 352 C145 244 194 230 231 291 C270 355 302 388 355 321 C411 250 448 263 498 342" />
            </svg>
            <div className="hero-art__caption">Make room for what matters.</div>
          </div>
        </div>
        <span className="scroll-cue">A little space to begin</span>
      </section>

      <section className="intro-band">
        <div className="section intro-band__inner">
          <div className="intro-mark" aria-hidden="true">M.</div>
          <div>
            <p className="eyebrow">A NOTE ABOUT MUKALP</p>
            <h2>There is room for your story here.</h2>
            <p className="section-copy">Mukalp is a counselling and wellbeing practice shaped around the person, not a one-size-fits-all idea of what progress should look like. The intention is to offer a considered space for individual reflection and support.</p>
            <Link className="text-link" href="/approach">Get to know our approach <MoveUpRight size={15} /></Link>
          </div>
        </div>
      </section>

      <section className="section">
        <div className="section__heading">
          <p className="eyebrow">A PLACE TO BEGIN</p>
          <h2>Support that starts with listening.</h2>
          <p>Every person arrives with a different experience. The first step is making space to understand what you are looking for.</p>
        </div>
        <div className="cards-grid">
          {supportOptions.map((option) => (
            <article className="info-card" key={option.number}>
              <span className="info-card__number">{option.number}</span><h3>{option.title}</h3><p>{option.description}</p>
            </article>
          ))}
        </div>
      </section>

      <section className="founder-band">
        <div className="section founder-band__inner">
          <div className="founder-photo-wrap">
            <Image className="founder-photo" src="/images/about/Namita_Dhariwal.JPG" alt="Namita Dhariwal, founding therapist at Mukalp Healing" width={720} height={900} sizes="(max-width: 680px) 300px, 390px" />
          </div>
          <div>
            <p className="eyebrow">THE PERSON BEHIND THE PRACTICE</p>
            <h2>Meet Namita Dhariwal.</h2>
            <p>Mukalp Healing was founded by Namita Dhariwal. The practice brings together a personal, thoughtful approach to counselling and a belief in making space for self-understanding.</p>
            <p>Learn more about the person and values behind Mukalp, and explore whether the practice feels like a good place to begin.</p>
            <Link className="text-link" href="/about">Meet Namita <MoveUpRight size={15} /></Link>
          </div>
        </div>
      </section>

      <section className="section">
        <div className="section__heading"><p className="eyebrow">HOW TO GET STARTED</p><h2>Three small steps.</h2><p>Finding out more does not need to feel complicated.</p></div>
        <div className="steps-grid">
          {steps.map((step) => <article className="step" key={step.number}><span className="step__number">{step.number}</span><h3>{step.title}</h3><p>{step.text}</p></article>)}
        </div>
      </section>

      <section className="section section--narrow">
        <div className="cta-panel">
          <p className="eyebrow">WHEN YOU FEEL READY</p><h2>You can begin with a conversation.</h2>
          <p>Explore the current booking options for online and in-person sessions. Take the next step in the way that feels right for you.</p>
          <Link className="button" href="/book">Visit the booking page <ArrowUpRight size={17} aria-hidden="true" /></Link>
        </div>
      </section>
    </main>
  );
}
