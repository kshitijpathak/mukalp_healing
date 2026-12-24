import type { Metadata } from "next";
import { login } from "./actions";

export const metadata: Metadata = { title: "Therapist login", robots: { index: false, follow: false } };

export default async function LoginPage({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const { error } = await searchParams;
  return <main className="auth-page"><section className="auth-card" aria-labelledby="login-title">
    <p className="eyebrow">Mukalp Healing Space</p><h1 id="login-title">Welcome back</h1>
    <p className="auth-copy">Sign in to your practice workspace.</p>
    {error && <p className="auth-error" role="alert">{error === "access" ? "This account is not an active practice member." : "Email or password was not accepted."}</p>}
    <form action={login} className="auth-form">
      <label htmlFor="email">Email</label><input id="email" name="email" type="email" autoComplete="username" required />
      <label htmlFor="password">Password</label><input id="password" name="password" type="password" autoComplete="current-password" required />
      <button className="button auth-submit" type="submit">Sign in</button>
    </form>
  </section></main>;
}
