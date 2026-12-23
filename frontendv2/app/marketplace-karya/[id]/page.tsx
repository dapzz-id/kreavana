import Link from "next/link";
import { notFound } from "next/navigation";
import { apiGet, assetUrl, MarketplaceItem, rupiah } from "@/lib/api";
import Image from "next/image";

export default async function WorkDetail({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^[A-Za-z0-9_-]{1,80}$/.test(id)) notFound();
  const item = await apiGet<MarketplaceItem>(`marketplace/${encodeURIComponent(id)}`);
  if (!item) notFound();
  const image = assetUrl(item.image_url ?? item.media?.[0]?.file_path);
  return <div className="shell detail-page"><Link className="back-link" href="/marketplace-karya">← Kembali ke karya</Link><div className="detail-grid">
    <div className="detail-image">{image ? <Image unoptimized src={image} alt={item.title} width={900} height={900} /> : <span className="image-placeholder">KREAVANA / KARYA</span>}</div>
    <div className="detail-content"><p className="eyebrow">{item.category || "KARYA KREATIF"}</p><h1>{item.title}</h1><p className="detail-author">Karya oleh {item.user?.name || "Kreator Kreavana"}</p><div className="detail-rule" /><div className="detail-price"><span>Harga karya</span><strong>{item.type === "free" ? "Gratis" : rupiah(item.price) || "Hubungi kreator"}</strong></div><h2>Tentang karya</h2><p className="detail-description">{item.description || "Belum ada deskripsi untuk karya ini."}</p></div>
  </div></div>;
}
