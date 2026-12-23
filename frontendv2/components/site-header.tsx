import Link from "next/link";
import { Brand } from "./brand";

export function SiteHeader() {
  return <header className="site-header">
    <div className="shell header-inner">
      <Brand />
      <nav className="desktop-nav" aria-label="Navigasi utama">
        <Link href="/kreator">Temukan kreator</Link>
        <Link href="/peluang-proyek">Peluang proyek</Link>
        <Link href="/marketplace-karya">Karya pilihan</Link>
      </nav>
      <Link className="header-cta" href="/kreator">Jelajahi platform <span aria-hidden="true">↗</span></Link>
    </div>
  </header>;
}
