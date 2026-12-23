import Link from "next/link";
import { Brand } from "./brand";

export function SiteFooter() {
  return <footer className="site-footer"><div className="shell footer-grid">
    <div><Brand /><p>Ruang temu bagi karya, talenta, dan peluang kreatif di Indonesia.</p></div>
    <div className="footer-links"><span>Jelajahi</span><Link href="/kreator">Kreator</Link><Link href="/peluang-proyek">Peluang proyek</Link><Link href="/marketplace-karya">Marketplace karya</Link></div>
    <div className="footer-note"><span>Dirancang untuk kolaborasi yang berarti.</span><small>© {new Date().getFullYear()} Kreavana</small></div>
  </div></footer>;
}
