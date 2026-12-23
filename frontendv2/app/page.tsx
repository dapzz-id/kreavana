import Link from "next/link";
import { CreatorCard, MarketplaceCard, OpportunityCard } from "@/components/cards";
import { apiGet, asPage, Creator, MarketplaceItem, Opportunity, Page } from "@/lib/api";

export default async function Home() {
  const [creatorsResponse, worksResponse, opportunities] = await Promise.all([
    apiGet<Creator[]>("creators/recommendations", { per_page: 3, page: 1 }),
    apiGet<Page<MarketplaceItem>>("marketplace", { per_page: 3, page: 1 }),
    apiGet<Opportunity[]>("opportunities", { limit: 3 })
  ]);
  const creators = creatorsResponse ?? [];
  const works = asPage(worksResponse).data;
  return <>
    <section className="hero"><div className="shell hero-grid">
      <div className="hero-copy"><p className="eyebrow hero-kicker"><span className="line" /> PLATFORM EKOSISTEM KREATIF</p>
        <h1>Ide besar lahir dari <em>pertemuan</em> yang tepat.</h1>
        <p className="hero-description">Kreavana mempertemukan talenta kreatif, karya orisinal, dan peluang kolaborasi dalam satu ruang yang dirancang untuk bergerak maju.</p>
        <div className="hero-actions"><Link className="button button-light" href="/kreator">Temukan kreator <span>↗</span></Link><Link className="text-link light-link" href="/peluang-proyek">Lihat peluang proyek <span>→</span></Link></div>
        <div className="hero-footnote"><span>01 / 03</span><span>Karya bertemu kesempatan.</span></div>
      </div>
      <div className="hero-visual"><div className="hero-art"><div className="hero-art-caption"><span>RUANG KREATIF INDONESIA</span><span>EST. 2025</span></div><div className="hero-art-figure" aria-hidden="true"><svg viewBox="0 0 500 550" fill="none"><path d="M53 472V78h170l204 394H53Z" fill="#E4D7BE"/><path d="M183 78h244v394H183V78Z" fill="#C5AA7E"/><path d="M226 78 53 472M427 78 253 472" stroke="#2E4F46" strokeWidth="3"/><path d="M111 472V175m71 297V78m71 394V78m72 394V78" stroke="#2E4F46" strokeWidth="2"/><circle cx="255" cy="276" r="88" fill="#365C50"/><path d="M211 276h88m-44-44v88" stroke="#E5DCC8" strokeWidth="2"/></svg></div><div className="hero-visual-label"><span>KREAVANA / 001</span><strong>Membuka kemungkinan<br/>baru bersama.</strong></div></div></div>
    </div></section>
    <section className="intro-strip"><div className="shell intro-inner"><span>SEBUAH EKOSISTEM, BANYAK KEMUNGKINAN</span><p>Temukan orang yang tepat. Bangun hal yang penting.</p><span className="asterisk">✳</span></div></section>
    <section className="section shell"><div className="section-heading"><div><p className="eyebrow">01 / TALENTA</p><h2>Orang di balik<br/><em>karya hebat.</em></h2></div><div className="section-heading-aside"><p>Kenali talenta kreatif dengan sudut pandang, keahlian, dan pengalaman yang berbeda.</p><Link className="text-link" href="/kreator">Jelajahi semua kreator <span>↗</span></Link></div></div>
      {creators.length ? <div className="card-grid">{creators.map((creator) => <CreatorCard key={creator.id} creator={creator} />)}</div> : <div className="empty-state">Belum ada kreator untuk ditampilkan saat ini.</div>}
    </section>
    <section className="section section-cream"><div className="shell"><div className="section-heading"><div><p className="eyebrow">02 / PELUANG</p><h2>Langkah berikutnya<br/><em>dimulai di sini.</em></h2></div><div className="section-heading-aside"><p>Proyek dan kolaborasi yang membuka jalan bagi ide baru.</p><Link className="text-link" href="/peluang-proyek">Lihat semua peluang <span>↗</span></Link></div></div>
      {opportunities?.length ? <div className="opportunity-grid">{opportunities.map((item) => <OpportunityCard key={item.id} opportunity={item} />)}</div> : <div className="empty-state">Belum ada peluang proyek yang tersedia.</div>}
    </div></section>
    <section className="section shell"><div className="section-heading"><div><p className="eyebrow">03 / KARYA</p><h2>Dibuat dengan niat.<br/><em>Layak ditemukan.</em></h2></div><div className="section-heading-aside"><p>Jelajahi karya orisinal yang lahir dari eksplorasi dan keahlian.</p><Link className="text-link" href="/marketplace-karya">Jelajahi marketplace <span>↗</span></Link></div></div>
      {works.length ? <div className="card-grid">{works.map((item) => <MarketplaceCard key={item.id} item={item} />)}</div> : <div className="empty-state">Belum ada karya yang tersedia.</div>}
    </section>
    <section className="closing-banner"><div className="shell closing-inner"><span className="eyebrow">MARI MEMULAI</span><h2>Setiap kolaborasi<br/>punya <em>cerita pertama.</em></h2><Link className="button button-light" href="/kreator">Mulai jelajahi <span>↗</span></Link></div></section>
  </>;
}
