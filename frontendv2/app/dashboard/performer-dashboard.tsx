import Link from "next/link";
import type { ReactNode } from "react";
import { accountGet, type Account } from "@/lib/auth-server";
import type { Opportunity } from "@/lib/api";
import { canApply, type performerRole } from "@/lib/dashboard-role";
import { PerformerList } from "./performer-list";
import { root, validId, type Work } from "./portofolio/portfolio";
import styles from "./performer.module.css";

type Discipline = NonNullable<ReturnType<typeof performerRole>>;
type RecordId = string | number;
type Contract = {
  id: RecordId; title: string; creator_name: string; agreed_price: string;
  contract_status: string; deadline: string;
};
type Application = {
  id: RecordId; opportunity_id: RecordId; opportunity_title: string;
  bid_price: string; status: string; created_at: string;
};
type Overview = {
  summary: { role_type: string; total_projects: number; running_projects: number; proposals_count: number; favorites: number };
  running_contracts: Contract[];
  incoming_proposals: Application[];
};

const statusLabels = new Map(Object.entries({
  under_consideration: "Dipertimbangkan", draft: "Draf", proposed: "Diajukan", approved: "Disetujui", escrow_paid: "Dana dititipkan",
  active: "Aktif", cancel_requested: "Pembatalan diajukan", disputed: "Dalam sengketa",
  pending: "Menunggu", submitted: "Terkirim", rejected: "Ditolak", accepted: "Diterima",
  shortlisted: "Lolos seleksi", withdrawn: "Ditarik", counter_offer: "Negosiasi",
}));

function Panel({ id, title, caption, empty, children, manage }: {
  manage?: boolean;
  id: string; title: string; caption: string; empty: string; children: ReactNode[] | undefined;
}) {
  return <section id={id} aria-labelledby={id + "-title"} className={"dash-work-panel " + styles.panel}>
    <div className="dash-section-head"><div>
      <span>{caption}</span>
      <h2 id={id + "-title"}>{title}</h2>
    </div>{manage && <Link href="/dashboard/portofolio">Kelola ↗</Link>}</div>
    {!children ? <p className="dash-empty" role="status">Data gagal dimuat. Coba muat ulang halaman.</p>
      : children.length ? <PerformerList label={title}>{children}</PerformerList>
      : <p className="dash-empty">{empty}</p>}
  </section>;
}

function detail(id: RecordId) {
  return "/peluang-proyek/" + encodeURIComponent(String(id));
}

export async function PerformerDashboard({ account, discipline }: { account: Account; discipline: Discipline }) {
  const explore = account.permissions?.includes("view_opportunities");
  const portfolio = account.permissions?.includes("manage_own_profile");
  const filters = new URLSearchParams({ limit: "12" });
  for (const slug of discipline.slugs) filters.append("sub_roles[]", slug);

  const [overview, opportunities, works, counts] = await Promise.all([
    accountGet<Overview>("client-dashboard/overview?role_type=creator"),
    explore ? accountGet<Opportunity[]>("opportunities?" + filters) : null,
    portfolio ? accountGet<Work[]>("portfolio") : null,
    accountGet<{ unread_messages: number; unread_notifications: number }>("unread-count"),
  ]);
  // The public overview endpoint can also return a guest summary.
  const data = overview?.summary?.role_type === "creator" ? overview : null;
  const summary = data?.summary;
  const metrics = [
    ["Kontrak berjalan", summary?.running_projects],
    ["Lamaran terkirim", summary?.proposals_count],
    ["Total kontrak", summary?.total_projects],
    ["Pengikut", summary?.favorites],
  ] as const;

  return <div className={"dash-content " + styles.workspace}>
    <div className="dash-topline">
      <span>RUANG KERJA <i>/</i> TALENT &amp; PERFORMER</span>
      {account.username && <span>@{account.username}</span>}
    </div>
    <section className="dash-overview-hero">
      <div className="dash-overview-copy">
        <span className="dash-hero-kicker"><span />{discipline.label.toUpperCase()}</span>
        <p className="dash-greeting">Selamat datang, {account.name}</p>
        <h1>{explore ? discipline.heading : "Proyek dan lamaran saya"}</h1>
        <p className="dash-hero-description">Pantau tenggat kontrak dan cek perkembangan lamaranmu.</p>
        <div className="dash-hero-actions">
          {explore && <a href="#peluang">Lihat peluang <span aria-hidden="true">↓</span></a>}
          {portfolio ? <Link href="/dashboard/booking">Booking &amp; kontrak ↗</Link> : <a href="#kontrak">Cek kontrak ↓</a>}
          {portfolio && <Link href="/dashboard/kalender">Atur jadwal ↗</Link>}
          {!explore && <a href="#lamaran">Cek lamaran ↓</a>}
        </div>
      </div>
      <aside className="dash-hero-aside">
        <span>AKSES CEPAT</span>
        <strong>{discipline.label}</strong>
        <p>{portfolio && Array.isArray(works) && works.length + " karya di portofolio"}</p>
        {account.permissions?.includes("use_chat") && <Link href="/dashboard/chat" prefetch={false}>Chat <b>{counts?.unread_messages ? counts.unread_messages + " baru" : "↗"}</b></Link>}
        <Link href="/dashboard/notifikasi" prefetch={false}>Notifikasi <b>{counts?.unread_notifications ? counts.unread_notifications + " baru" : "↗"}</b></Link>
        {portfolio && <Link href="/dashboard/portofolio">Kelola portofolio <b>↗</b></Link>}
        {portfolio && <Link href="/dashboard/profil-profesional">Profil profesional <b>↗</b></Link>}
        {portfolio && <Link href="/dashboard/dompet" prefetch={false}>Pendapatan &amp; dompet <b>↗</b></Link>}
        {portfolio && <Link href="/dashboard/paket-layanan">Paket &amp; tarif <b>↗</b></Link>}
        {canApply(account) && <Link href="/dashboard/ulasan" prefetch={false}>Ulasan &amp; reputasi <b>↗</b></Link>}
        {canApply(account) && <Link href="/dashboard/proyek">Proyek berjalan <b>↗</b></Link>}
        {canApply(account) ? <Link href="/dashboard/lamaran">Lamaran &amp; penawaran <b>↗</b></Link> : <a href="#lamaran">Lamaran saya <b>↓</b></a>}
      </aside>
    </section>
    <div className="dash-section-head dash-metric-heading"><h2>Ringkasan akun</h2></div>
    {summary ? <div className="dash-metrics">
      {metrics.map(([label, value], index) => <div className="dash-metric" key={label}>
        <span className="dash-metric-index" aria-hidden="true">0{index + 1}</span>
        <span>{label}</span><strong>{value?.toLocaleString("id-ID") ?? "—"}</strong>
      </div>)}
    </div> : <p role="status">Ringkasan akun belum dapat dimuat.</p>}
    <div className={styles.grid}>
      {explore && <Panel id="peluang" title={discipline.heading} caption="PELUANG TERBARU" empty="Belum ada peluang terbuka untuk profesimu.">
        {Array.isArray(opportunities) ? opportunities.map(item => <li key={item.id}>
          <Link href={detail(item.id)}>
            <strong>{item.title}</strong><small>{[item.location, item.budget_range].filter(Boolean).join(" · ")}</small>
            <b aria-hidden="true">↗</b>
          </Link>
        </li>) : undefined}
      </Panel>}
      <Panel id="kontrak" title="Kontrak berjalan" caption="TERAKHIR DIPERBARUI" empty="Belum ada kontrak berjalan.">
        {data?.running_contracts?.map(item => <li key={item.id}>
          <strong>{portfolio ? <Link href={"/dashboard/booking/" + item.id}>{item.title} ↗</Link> : item.title}</strong>
          <small>{item.creator_name} · {item.agreed_price}</small>
          <small><mark>{statusLabels.get(item.contract_status) ?? item.contract_status}</mark>
            {item.deadline && item.deadline !== "-" && "Tenggat " + item.deadline}</small>
        </li>)}
      </Panel>
      <Panel id="lamaran" title="Lamaran saya" caption="LAMARAN TERBARU" empty="Kamu belum mengirim lamaran.">
        {data?.incoming_proposals?.map(item => <li key={item.id}>
          <strong>{explore && item.opportunity_id ? <Link href={canApply(account) ? "/dashboard/lamaran/" + item.opportunity_id + "?id=" + item.id : detail(item.opportunity_id)}>{item.opportunity_title} ↗</Link> : item.opportunity_title}</strong>
          <small><mark>{statusLabels.get(item.status) ?? item.status}</mark>{item.bid_price} · {item.created_at}</small>
        </li>)}
      </Panel>
      {portfolio && <Panel id="portofolio" title="Portofolio saya" caption="KARYA" empty="Belum ada karya di portofolio." manage>
        {Array.isArray(works) ? works.map(item => <li key={item.id}>
          <strong>{validId(item.id) ? <Link href={root + "/" + item.id}>{item.title} ↗</Link> : item.title}</strong>
          <small>{[item.category, item.location].filter(Boolean).join(" · ")}</small>
          {item.description && <details><summary>Deskripsi karya</summary>{item.description}</details>}
        </li>) : undefined}
      </Panel>}
    </div>
    {explore && <div className={styles.links}>
      <Link href="/peluang-proyek">Semua peluang ↗</Link>
      <Link href="/dashboard/rekomendasi-peluang">Peta peluang ↗</Link>
    </div>}
  </div>;
}
