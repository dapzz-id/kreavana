import Link from "next/link";
import { access, rooms } from "./server";
import { chat, clean, paginate } from "./model";
import { Action, Refresh } from "./controls";
import s from "../booking/booking.module.css";
import ui from "./inbox.module.css";

export const metadata = { title: "Chat" };

export default async function Chat({ searchParams }: { searchParams: Promise<Record<string, string>> }) {
  const { role } = await access();
  const params = await searchParams;
  const q = clean(params.q, 80);
  const tabs = { semua: "Semua", baru: "Belum dibaca", grup: "Grup" };
  const tab = typeof params.tab === "string" && Object.hasOwn(tabs, params.tab) ? params.tab : "semua";
  const data = await rooms();
  const rows = (data ?? []).filter(r => (tab === "semua" || (tab === "baru" ? r.unread_count > 0 : r.isGroup))
    && [r.name, r.username].join(" ").toLowerCase().includes(q.toLowerCase()));
  const { page, pages, items } = paginate(rows, params.page);
  const href = (n: number, t = tab) => chat + "?" + new URLSearchParams({ tab: t, q, page: String(n) });
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}><h1>Chat</h1><Link className="dash-primary-link" href={chat + "/baru"}>Chat baru ＋</Link></header>
    <form action={chat} className={s.search} key={q}>
      <input type="hidden" name="tab" value={tab} />
      <input name="q" defaultValue={q} maxLength={80} placeholder="Cari nama atau grup" aria-label="Cari chat" />
      <button>Cari</button>{q && <Link href={chat}>Reset</Link>}
    </form>
    <nav className={s.tabs} aria-label="Filter chat">
      {Object.entries(tabs).map(([key, label]) => <Link key={key} prefetch={false} aria-current={tab === key ? "page" : undefined} href={href(1, key)}>{label}</Link>)}
      <Refresh />{data?.some(r => r.unread_count > 0) && <Action action="readAll" label="Tandai semua dibaca" />}
    </nav>
    <section className={s.panel} aria-label="Percakapan">
      {!data ? <p role="alert">Chat gagal dimuat.</p> : !items.length ? <p>Belum ada percakapan yang sesuai.</p> :
        items.map(r => <Link prefetch={false} className={ui.row} key={r.id} href={chat + "/" + r.id}>
          <span className={ui.avatar}>{r.isGroup ? "#" : r.name?.slice(0, 1)}</span>
          <div><strong>{r.name}</strong><small>{r.isGroup ? "Grup" : r.username ? "@" + r.username : "Pribadi"}</small></div>
          <div><small>{r.time}</small>{r.unread_count > 0 && <b>{r.unread_count}</b>}</div>
        </Link>)}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman chat">
        {page > 1 && <Link href={href(page - 1)}>← Sebelumnya</Link>} {page} / {pages}
        {page < pages && <Link href={href(page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
  </div>;
}
