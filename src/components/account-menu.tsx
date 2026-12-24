"use client";

import Link from "next/link";
import { useState } from "react";
import { LogIn, UserRound } from "lucide-react";
import { logout } from "@/app/login/actions";

export function AccountMenu({ authenticated }: { authenticated: boolean }) {
  const [open, setOpen] = useState(false);
  return <div className="account-menu" onMouseEnter={() => setOpen(true)} onMouseLeave={() => setOpen(false)}>
    <button className="account-menu__trigger" type="button" aria-label="Account menu" aria-expanded={open} onClick={() => setOpen((value) => !value)} onFocus={() => setOpen(true)} onKeyDown={(event) => { if (event.key === "Escape") setOpen(false); }}><UserRound size={18} aria-hidden="true" /></button>
    {open && <div className="account-menu__panel">{authenticated ? <><Link href="/dashboard" onClick={() => setOpen(false)}>Dashboard</Link><form action={logout}><button type="submit">Sign out</button></form></> : <Link href="/login" onClick={() => setOpen(false)}><LogIn size={15} aria-hidden="true" /> Therapist Login</Link>}</div>}
  </div>;
}
