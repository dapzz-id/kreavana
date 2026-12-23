"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { Brand } from "./brand";

export function SiteHeader() {
  const pathname = usePathname();
  const router = useRouter();
  const [accountName, setAccountName] = useState<string | null>(null);
  const current = (href: string) => href === "/" ? pathname === "/" : pathname.startsWith(href);

  useEffect(() => {
    let active = true;
    async function readSession() {
      try {
        const response = await fetch("/api/auth/session", { cache: "no-store" });
        const result = response.ok ? await response.json() as { user?: { name?: string } } : null;
        if (active) setAccountName(result?.user?.name || null);
      } catch { if (active) setAccountName(null); }
    }
    readSession();
    return () => { active = false; };
  }, [pathname]);

  async function logout() {
    await fetch("/api/auth/logout", { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" }).catch(() => {});
    setAccountName(null);
    router.replace("/");
    router.refresh();
  }

  return <header className="site-header">
    <div className="shell header-inner">
      <Brand />
      <nav className="desktop-nav" aria-label="Navigasi utama">
        <Link href="/" aria-current={current("/") ? "page" : undefined}>Beranda</Link>
        <Link href="/peluang-proyek" aria-current={current("/peluang-proyek") ? "page" : undefined}>Peluang</Link>
        <Link href="/kreator" aria-current={current("/kreator") ? "page" : undefined}>Kreator</Link>
        <Link href="/marketplace-karya" aria-current={current("/marketplace-karya") ? "page" : undefined}>Marketplace karya</Link>
      </nav>
      <div className="auth-nav">{accountName ? <><Link className="auth-login-link" href="/dashboard">Dashboard</Link><span className="auth-account-name">{accountName}</span><button className="auth-logout-link" type="button" onClick={logout}>Keluar</button></> : <><Link className="auth-login-link" href="/masuk">Masuk</Link><Link className="auth-register-link" href="/daftar">Daftar Gratis <span aria-hidden="true">↗</span></Link></>}</div>
      <details className="mobile-menu"><summary aria-label="Buka navigasi">☰</summary><nav aria-label="Navigasi mobile"><Link href="/" aria-current={current("/") ? "page" : undefined}>Beranda</Link><Link href="/peluang-proyek" aria-current={current("/peluang-proyek") ? "page" : undefined}>Peluang</Link><Link href="/kreator" aria-current={current("/kreator") ? "page" : undefined}>Kreator</Link><Link href="/marketplace-karya" aria-current={current("/marketplace-karya") ? "page" : undefined}>Marketplace karya</Link>{accountName ? <><Link href="/dashboard">Dashboard</Link><button type="button" onClick={logout}>Keluar</button></> : <><Link href="/masuk">Masuk</Link><Link href="/daftar">Daftar Gratis</Link></>}</nav></details>
    </div>
  </header>;
}
