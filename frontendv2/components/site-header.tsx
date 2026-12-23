"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { Brand } from "./brand";

export function SiteHeader() {
  const pathname = usePathname();
  const current = (href: string) => href === "/" ? pathname === "/" : pathname.startsWith(href);
  return <header className="site-header">
    <div className="shell header-inner">
      <Brand />
      <nav className="desktop-nav" aria-label="Navigasi utama">
        <Link href="/" aria-current={current("/") ? "page" : undefined}>Beranda</Link>
        <Link href="/peluang-proyek" aria-current={current("/peluang-proyek") ? "page" : undefined}>Peluang</Link>
        <Link href="/kreator" aria-current={current("/kreator") ? "page" : undefined}>Kreator</Link>
        <Link href="/marketplace-karya" aria-current={current("/marketplace-karya") ? "page" : undefined}>Marketplace karya</Link>
      </nav>
      <Link className="header-cta" href="/peluang-proyek">Jelajahi peluang <span aria-hidden="true">↗</span></Link>
      <details className="mobile-menu"><summary aria-label="Buka navigasi">☰</summary><nav aria-label="Navigasi mobile"><Link href="/" aria-current={current("/") ? "page" : undefined}>Beranda</Link><Link href="/peluang-proyek" aria-current={current("/peluang-proyek") ? "page" : undefined}>Peluang</Link><Link href="/kreator" aria-current={current("/kreator") ? "page" : undefined}>Kreator</Link><Link href="/marketplace-karya" aria-current={current("/marketplace-karya") ? "page" : undefined}>Marketplace karya</Link></nav></details>
    </div>
  </header>;
}
