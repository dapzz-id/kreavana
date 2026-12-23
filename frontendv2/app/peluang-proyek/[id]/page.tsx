import Link from "next/link";
import { notFound } from "next/navigation";
import { apiGet, Opportunity } from "@/lib/api";
import { requireAccount } from "@/lib/auth-server";

export default async function OpportunityDetail({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^[A-Za-z0-9_-]{1,80}$/.test(id)) notFound();
  await requireAccount(`/peluang-proyek/${encodeURIComponent(id)}`, true);
  const item = await apiGet<Opportunity>(`opportunities/${encodeURIComponent(id)}`);
  if (!item) notFound();
  return <div className="shell detail-page"><Link className="back-link" href="/peluang-proyek">← Kembali ke peluang</Link><div className="opportunity-detail"><div><p className="eyebrow">PELUANG / {item.type === "location" ? "LOKASI" : "PROYEK"}</p><h1>{item.title}</h1><p className="detail-author">Oleh {item.poster?.name || "Pengguna Kreavana"}</p><div className="detail-rule"/><h2>Tentang peluang</h2><p className="detail-description">{item.description || "Belum ada deskripsi untuk peluang ini."}</p></div><aside className="detail-aside"><span>RINGKASAN PELUANG</span><div><small>Lokasi</small><strong>{item.location || "Belum tersedia"}</strong></div><div><small>Anggaran</small><strong>{item.budget_range || "Belum tersedia"}</strong></div><div><small>Jenis</small><strong>{item.type === "location" ? "Lokasi" : "Proyek"}</strong></div></aside></div></div>;
}
