import Link from "next/link";

export default function NotFound() {
  return (
    <main className="content-page">
      <section className="page-intro">
        <p className="eyebrow">404 · PAGE NOT FOUND</p>
        <h1>This page seems to have wandered.</h1>
        <p className="page-intro__text">The address may have changed, or the page may no longer be available.</p>
        <p style={{ marginTop: 28 }}><Link className="button" href="/">Return to the homepage</Link></p>
      </section>
    </main>
  );
}
