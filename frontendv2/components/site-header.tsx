import Link from "next/link";
import { Brand } from "./brand";

export function SiteHeader() {
  return <header className="site-header">
    <div className="shell header-inner">
      <Brand />
      <nav className="desktop-nav" aria-label="Navigasi utama">
        <Link href="/">Beranda</Link>
        <Link href="/peluang-proyek">Peluang</Link>
        <Link href="/kreator">Kreator</Link>
        <Link href="/marketplace-karya">Marketplace karya</Link>
      </nav>
      <Link className="header-cta" href="/peluang-proyek">Jelajahi peluang <span aria-hidden="true">↗</span></Link>
      <details className="mobile-menu"><summary aria-label="Buka navigasi">☰</summary><nav aria-label="Navigasi mobile"><Link href="/">Beranda</Link><Link href="/peluang-proyek">Peluang</Link><Link href="/kreator">Kreator</Link><Link href="/marketplace-karya">Marketplace karya</Link></nav></details>
    </div>
  </header>;
}
