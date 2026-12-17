import Link from "next/link";
import { siteConfig } from "@/lib/site";

export function PublicSiteFooter() {
  return (
    <footer className="site-footer">
      <div className="site-footer__top">
        <div className="site-footer__brand">
          <p className="eyebrow">MUKALP HEALING SPACE</p>
          <p className="footer-statement">A space to return to yourself.</p>
          <p className="muted">Thoughtful counselling and space for self-understanding, at your pace.</p>
        </div>
        <div>
          <p className="footer-heading">Explore</p>
          <div className="footer-links">
            <Link href="/about">About Mukalp</Link>
            <Link href="/services">Services</Link>
            <Link href="/approach">Our approach</Link>
            <Link href="/faqs">FAQs</Link>
            <Link href="/contact">Contact</Link>
          </div>
        </div>
        <div>
          <p className="footer-heading">Take the first step</p>
          <p className="muted">Explore session options and current booking availability.</p>
          <Link className="text-link" href="/book">Book a session ↗</Link>
        </div>
      </div>
      <div className="site-footer__bottom">
        <span>© {new Date().getFullYear()} {siteConfig.name}. All rights reserved.</span>
        <span>Private, personal and human-centred.</span>
      </div>
      <p className="site-disclaimer">
        This website and its booking channel are not emergency or crisis services. If you or
        someone else is in immediate danger, contact local emergency services.
      </p>
    </footer>
  );
}
