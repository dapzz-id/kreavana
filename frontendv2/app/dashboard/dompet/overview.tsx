import Link from "next/link";
import { dateText } from "../booking/model";
import { wallet } from "./server";
import { base, money, label } from "./model";
import { Cancel } from "./forms";
import s from "../booking/booking.module.css";
import ui from "./wallet.module.css";

export async function Overview({ view, page }: { view: "all" | "income" | "requests"; page?: string }) {
  const income = base + "/pendapatan";
  const requests = base + "?tab=requests";
  const path = view === "income" ? income : base;
  const { data, role } = await wallet(path, view, page);
  const href = (n: number) => (view === "requests" ? requests + "&" : path + "?") + "page=" + n;
  if (!data) return <div className="dash-content"><Link href="/dashboard">← Dashboard</Link>
    <p role="alert">Dompet belum dapat dimuat. <a href={path}>Coba lagi</a></p></div>;
  const { history, pending } = data;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{role.label}</span><h1>Pendapatan &amp; dompet</h1></div>
      <Link className="dash-primary-link" href={pending ? requests : base + "/tarik"}>
        {pending ? "Lihat permintaan" : "Tarik saldo"} ↗</Link></header>
    <section className={ui.cards} aria-label="Ringkasan dompet">
      <div>Saldo dompet<strong>{money(data.balance)}</strong>
        {data.has_pin ? <small>PIN aktif</small> : <Link href={base + "/pin"}>Buat PIN ↗</Link>}</div>
      <div>Pendapatan bulan ini<strong>{money(data.month)}</strong><small>Bulan berjalan · WIB</small></div>
      <div>Total pendapatan proyek<strong>{money(data.income)}</strong><Link href={income}>Rincian pendapatan ↗</Link></div>
    </section>
    {pending && <div className={ui.notice}><strong>Menunggu diproses · {money(pending.amount)}</strong>
      <p>{pending.provider} •••• {pending.last_four} · Saldo belum dipotong atau ditahan.</p>
      <Cancel id={pending.id} /></div>}
    <nav className={s.tabs} aria-label="Riwayat dompet">
      <Link href={base} aria-current={view === "all" ? "page" : undefined}>Mutasi saldo</Link>
      <Link href={income} aria-current={view === "income" ? "page" : undefined}>Pendapatan</Link>
      <Link href={requests} aria-current={view === "requests" ? "page" : undefined}>Permintaan penarikan</Link>
    </nav>
    {view === "income" && <p>Hanya pencairan escrow proyek yang sudah selesai. Isi saldo dan transfer masuk dihitung terpisah.</p>}
    <section className={s.panel} aria-label="Riwayat">
      {!history.data.length && <p>Belum ada catatan pada halaman ini.</p>}
      {history.data.map(row => <article className={ui.row} key={row.id}>
        <div><strong>{row.type ? label(row.type) : row.provider + " •••• " + row.last_four}</strong>
          <small>{dateText(row.created_at)} · {row.reference_number ?? row.id}</small>
          {row.description && <p>{row.description}</p>}
        </div>
        <div><strong>{money(row.amount)}</strong>
          {Number(row.fee) > 0 && <small>Biaya {money(row.fee)}</small>}
          <span className={s.badge} data-stage={row.status === "completed" ? "aktif" : row.status === "pending" ? "masuk" : undefined}>
            {label(row.status)}</span></div>
      </article>)}
      {history.last_page > 1 && <nav className={s.pages} aria-label="Halaman riwayat">
        {history.current_page > 1 && <Link href={href(history.current_page - 1)}>← Sebelumnya</Link>}
        <span>{history.current_page} / {history.last_page}</span>
        {history.current_page < history.last_page && <Link href={href(history.current_page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
  </div>;
}
