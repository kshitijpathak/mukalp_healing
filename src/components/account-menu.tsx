"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { LogIn, UserRound } from "lucide-react";
import { logout } from "@/app/login/actions";

export function AccountMenu({ authenticated }: { authenticated: boolean }) {
  const [open, setOpen] = useState(false);
  const menuRef = useRef<HTMLDivElement>(null);
  const triggerRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!open) return;

    function handlePointerDown(event: PointerEvent) {
      if (event.target instanceof Node && !menuRef.current?.contains(event.target)) {
        setOpen(false);
      }
    }

    function handleKeyDown(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setOpen(false);
        triggerRef.current?.focus();
      }
    }

    document.addEventListener("pointerdown", handlePointerDown);
    document.addEventListener("keydown", handleKeyDown);
    return () => {
      document.removeEventListener("pointerdown", handlePointerDown);
      document.removeEventListener("keydown", handleKeyDown);
    };
  }, [open]);

  return <div className="account-menu" ref={menuRef}>
    <button ref={triggerRef} className="account-menu__trigger" type="button" aria-label="Account menu" aria-expanded={open} aria-controls="account-menu-panel" onClick={() => setOpen((value) => !value)}><UserRound size={18} aria-hidden="true" /></button>
    <div id="account-menu-panel" className="account-menu__panel" data-open={open} aria-hidden={!open} inert={!open}>
      {authenticated ? <><Link href="/dashboard" onClick={() => setOpen(false)}>Dashboard</Link><form action={logout}><button type="submit">Sign Out</button></form></> : <Link href="/login" onClick={() => setOpen(false)}><LogIn size={15} aria-hidden="true" /> Therapist Login</Link>}
    </div>
  </div>;
}
