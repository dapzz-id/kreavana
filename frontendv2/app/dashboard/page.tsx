import Link from "next/link";
import { accountGet, requireAccount } from "@/lib/auth-server";
import { canExploreOpportunities, performerRole, roleLabel } from "@/lib/dashboard-role";
import { notFound } from "next/navigation";
import { PerformerDashboard } from "./performer-dashboard";

type OpportunityPreview = { id: string | number; title: string; location?: string | null; budget_range?: string | null };
type DashboardOverview = { summary?: Record<string, string | number | null>; recommended_opportunities?: OpportunityPreview[]; project_needs?: unknown[]; incoming_proposals?: unknown[]; running_contracts?: unknown[]; activity_feed?: unknown[] };

const metricLabels: Record<string, string> = {
  active_needs: "Kebutuhan aktif", proposals_count: "Proposal masuk", running_projects: "Proyek berjalan",
  total_projects: "Total proyek", active_projects: "Proyek aktif", favorites: "Kreator diikuti",
  estimated_expenses: "Estimasi pengeluaran", total_payments: "Total pembayaran", pending_payments: "Pembayaran tertunda",
  monthly_income: "Pendapatan", partners_count: "Mitra industri", events_count: "Kegiatan & event", showcases_count: "Karya peserta",
};

export const metadata = { title: "Dashboard" };

export default async function DashboardPage() {
  const account = await requireAccount("/dashboard");
  const discipline = performerRole(account);
  if (discipline) {
    if (!account.permissions?.includes("view_dashboard")) notFound();
    return <PerformerDashboard account={account} discipline={discipline} />;
  }
  const overview = await accountGet<DashboardOverview>("client-dashboard/overview");
  const summary = overview?.summary || {};
  const role = String(account.role || "user").toLowerCase();
  const priority = role === "creator" ? ["total_projects", "proposals_count", "running_projects", "monthly_income"] : ["active_needs", "proposals_count", "running_projects", "estimated_expenses"];
  const metricKeys = [...priority, ...Object.keys(metricLabels)].filter((key, index, keys) => keys.indexOf(key) === index);
  const metrics = metricKeys.filter((key) => key in summary && (typeof summary[key] === "number" || typeof summary[key] === "string")).slice(0, 4).map((key) => [key, summary[key]] as const);
  const suggestions = overview?.recommended_opportunities || [];
  const explore = canExploreOpportunities(account);
  const leads: Record<string, string> = { user: "Kolaborasi yang baik dimulai dari langkah yang jelas.", creator: "Temukan ruang baru untuk karya terbaik Anda.", admin: "Pantau ruang kerja dan aktivitas ekosistem.", marketing: "Baca peluang, bangun hubungan yang bernilai." };
  const lead = leads[role] || "Bangun karya dan kolaborasi dengan lebih terarah.";
  const workflow = [
    { label: "Kebutuhan proyek", count: overview?.project_needs?.length },
    { label: "Proposal masuk", count: overview?.incoming_proposals?.length },
    { label: "Kontrak berjalan", count: overview?.running_contracts?.length },
  ].filter((entry): entry is { label: string; count: number } => typeof entry.count === "number");

  return <div className="dash-content">
    <div className="dash-topline"><span>RUANG KERJA <i>/</i> {roleLabel(account).toUpperCase()}</span><span>{account.username ? `@${account.username}` : "KREAVANA"}</span></div>
    <section className="dash-overview-hero"><div className="dash-overview-copy"><span className="dash-hero-kicker"><span /> DASHBOARD {roleLabel(account).toUpperCase()}</span><p className="dash-greeting">Selamat datang, {account.name}</p><h1>{lead}</h1><p className="dash-hero-description">Satu tempat untuk melihat aktivitas akun, menemukan orang yang tepat, dan melanjutkan pekerjaan Anda.</p><div className="dash-hero-actions">{explore && <Link href="/dashboard/rekomendasi-peluang">Jelajahi peluang <span aria-hidden="true">↗</span></Link>}<Link href="/kreator">Temukan kreator <span aria-hidden="true">→</span></Link></div></div><div className="dash-hero-aside"><span>AKSES CEPAT</span><strong>Ruang kerja Anda</strong><p>Akses halaman yang relevan dengan aktivitas Anda.</p><Link href="/kreator">Jaringan kreator <b>↗</b></Link><Link href="/marketplace-karya">Marketplace karya <b>↗</b></Link></div></section>
    <div className="dash-section-head dash-metric-heading"><div><span>RINGKASAN AKUN</span><h2>Angka yang perlu Anda tahu</h2></div></div>
    <div className="dash-metrics">{metrics.length ? metrics.map(([key, value], index) => <div className="dash-metric" key={key}><span className="dash-metric-index">0{index + 1}</span><span>{role === "creator" && key === "proposals_count" ? "Lamaran terkirim" : metricLabels[key]}</span><strong>{value}</strong></div>) : <div className="dash-empty">Ringkasan akun belum tersedia.</div>}</div>
    <div className="dash-work-grid"><section className="dash-work-panel"><div className="dash-section-head"><div><span>PELUANG TERBARU</span><h2>Temukan langkah berikutnya</h2></div>{explore && <Link href="/peluang-proyek">Lihat semua ↗</Link>}</div>{explore ? suggestions.length ? <div className="dash-opportunity-list">{suggestions.slice(0, 4).map((item, index) => <Link key={item.id} href={`/peluang-proyek/${encodeURIComponent(String(item.id))}`}><span className="dash-opportunity-number">0{index + 1}</span><span className="dash-opportunity-copy"><strong>{item.title}</strong><small>{item.location || "Lokasi belum dicantumkan"}{item.budget_range ? ` · ${item.budget_range}` : ""}</small></span><b>↗</b></Link>)}</div> : <p className="dash-empty">Belum ada peluang yang tersedia saat ini.</p> : <p className="dash-empty">Jelajahi jaringan kreator dan marketplace untuk kebutuhan akun Anda.</p>}</section><aside className="dash-work-panel dash-workflow"><div className="dash-section-head"><div><span>PROGRES ANDA</span><h2>Alur kerja</h2></div></div>{workflow.length ? <div className="dash-workflow-list">{workflow.map((entry) => <div key={entry.label}><span>{entry.label}</span><strong>{entry.count}</strong></div>)}</div> : <p className="dash-empty">Aktivitas akun belum tersedia.</p>}<Link href="/marketplace-karya" className="dash-workflow-footer">Lihat karya kreator <span>↗</span></Link></aside></div>
  </div>;
}
