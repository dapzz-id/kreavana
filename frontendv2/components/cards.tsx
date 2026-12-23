import Link from "next/link";
import Image from "next/image";
import { assetUrl, Creator, MarketplaceItem, Opportunity, rupiah } from "@/lib/api";

function CardImage({ src, label }: { src?: string | null; label: string }) {
  const safe = assetUrl(src);
  return <div className="card-image">{safe ? <Image unoptimized src={safe} alt={label} width={800} height={650} /> : <span className="image-placeholder" aria-hidden="true"><svg viewBox="0 0 120 120" fill="none"><path d="M9 91 50 14l61 77H9Z" stroke="currentColor" strokeWidth="1.5"/><path d="M19 79h82M28 67h63M38 54h43" stroke="currentColor" strokeWidth="1.5"/></svg></span>}</div>;
}

export function MarketplaceCard({ item }: { item: MarketplaceItem }) {
  return <Link className="work-card" href={`/marketplace-karya/${encodeURIComponent(String(item.id))}`}>
    <CardImage src={item.image_url ?? item.media?.[0]?.file_path} label={item.title} />
    <div className="card-meta"><span>{item.category || "Karya kreatif"}</span><span>↗</span></div>
    <h3>{item.title}</h3><div className="card-bottom"><span>{item.user?.name || "Kreator Kreavana"}</span><strong>{item.type === "free" ? "Gratis" : rupiah(item.price) || "Lihat detail"}</strong></div>
  </Link>;
}

export function CreatorCard({ creator }: { creator: Creator }) {
  return <article className="work-card creator-card">
    <CardImage src={creator.cover_url ?? creator.avatar_url} label={creator.name} />
    <div className="card-meta"><span>{creator.category || creator.sub_role?.replaceAll("_", " ") || "Kreator"}</span><span>@{creator.username || creator.id}</span></div>
    <h3>{creator.name}</h3><div className="card-bottom"><span>{creator.location || "Lokasi belum tersedia"}</span><strong>{rupiah(creator.starting_price) || "Harga belum tersedia"}</strong></div>
  </article>;
}

export function OpportunityCard({ opportunity }: { opportunity: Opportunity }) {
  return <Link className="opportunity-card" href={`/peluang-proyek/${encodeURIComponent(String(opportunity.id))}`}>
    <div className="opportunity-top"><span className="eyebrow">{opportunity.type === "location" ? "Lokasi" : "Proyek"}</span><span aria-hidden="true">↗</span></div>
    <h3>{opportunity.title}</h3><p>{opportunity.description || "Buka detail untuk melihat informasi peluang ini."}</p>
    <div className="opportunity-bottom"><span>{opportunity.location || "Lokasi belum tersedia"}</span><strong>{opportunity.budget_range || "Detail anggaran"}</strong></div>
  </Link>;
}
