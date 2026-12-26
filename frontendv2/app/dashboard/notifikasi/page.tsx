import Link from "next/link";
import { access, notices } from "../chat/server";
import { alerts, destination, paginate } from "../chat/model";
import { dateText } from "../booking/model";
import { Action, Refresh } from "../chat/controls";
import s from "../booking/booking.module.css";
import ui from "../chat/inbox.module.css";

export const metadata = { title: "Notifikasi" };

export default async function Notifications({ searchParams }: { searchParams: Promise<Record<string, string>> }) {
  const { owner, role, permissions } = await access(alerts);
  const params = await searchParams;
  const unread = params.tab === "baru";
  const data = await notices(owner);
  const count = data?.filter(n => !n.is_read).length;
  const { page, pages, items } = paginate((data ?? []).filter(n => !unread || !n.is_read), params.page);
  const href = (n: number) => alerts + "?page=" + n + (unread ? "&tab=baru" : "");
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{role.label}</span></div>
    <header className={s.head}><h1>Notifikasi</h1>
      {!!count && <Action action="readAlerts" label="Tandai semua dibaca" />}</header>
    <nav className={s.tabs} aria-label="Filter notifikasi">
      <Link href={alerts} aria-current={!unread ? "page" : undefined}>Semua</Link>
      <Link href={alerts + "?tab=baru"} aria-current={unread ? "page" : undefined}>Belum dibaca {count}</Link>
      <Refresh />
    </nav>
    <section className={s.panel} aria-label="Notifikasi akun">
      {!data ? <p role="alert">Notifikasi gagal dimuat.</p> : !items.length ? <p>{unread ? "Semua notifikasi sudah dibaca." : "Belum ada notifikasi."}</p> :
        items.map(n => {
          const target = destination(n, permissions.includes("use_chat"), permissions.includes("manage_own_profile"), permissions.includes("view_opportunities"));
          return <article className={ui.notice} key={n.id}>
            <strong>{!n.is_read && <span>Baru</span>}{n.title}</strong>
            <p>{n.message}</p>
            <footer><small>{dateText(n.created_at)}</small>
              {target && <Link prefetch={false} href={target}>Buka ↗</Link>}
              <Action id={n.id} action="deleteAlert" label="Hapus" />
            </footer>
          </article>;
        })}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman notifikasi">
        {page > 1 && <Link href={href(page - 1)}>← Sebelumnya</Link>} {page} / {pages}
        {page < pages && <Link href={href(page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>
  </div>;
}
