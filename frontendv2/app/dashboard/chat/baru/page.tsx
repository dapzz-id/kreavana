import Link from "next/link";
import { accountGet } from "@/lib/auth-server";
import { validId } from "../../booking/model";
import { access } from "../server";
import { chat, clean, paginate } from "../model";
import { Action } from "../controls";
import s from "../../booking/booking.module.css";
import ui from "../inbox.module.css";

export const metadata = { title: "Chat baru" };
type Contact = { id: string; name: string; username?: string };

export default async function NewChat({ searchParams }: { searchParams: Promise<Record<string, string>> }) {
  const { owner, role } = await access(chat + "/baru");
  const params = await searchParams;
  const q = clean(params.q, 80);
  const data = q.length >= 2 ? await accountGet<Contact[]>("users/search?q=" + encodeURIComponent(q)) : [];
  const { page, pages, items } = paginate(Array.isArray(data) ? data.filter(r => validId(r.id) && owner !== r.id) : [], params.page);
  const href = (n: number) => chat + "/baru?q=" + encodeURIComponent(q) + "&page=" + n;
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={chat}>← CHAT</Link><span>{role.label}</span></div>
    <header className={s.head}><h1>Chat baru</h1></header>
    <form action={chat + "/baru"} className={s.search} key={q}>
      <input type="hidden" name="page" value="1" />
      <input name="q" defaultValue={q} required minLength={2} maxLength={80} placeholder="Nama atau username" aria-label="Cari pengguna" />
      <button>Cari</button>
    </form>
    <p>Pilih pengguna untuk membuka percakapan pribadi.</p>
    {q && <section className={s.panel} aria-label="Hasil pencarian">
      {!data ? <p role="alert">Pencarian gagal.</p> : !items.length ? <p>Pengguna tidak ditemukan.</p> :
        items.map(r => <div key={r.id} className={ui.row}>
          <span className={ui.avatar}>{r.name?.slice(0, 1)}</span>
          <div><strong>{r.name}</strong><small>{r.username && "@" + r.username}</small></div>
          <Action id={r.id} action="start" label="Buka chat" />
        </div>)}
      {pages > 1 && <nav className={s.pages} aria-label="Halaman kontak">
        {page > 1 && <Link href={href(page - 1)}>← Sebelumnya</Link>} {page} / {pages}
        {page < pages && <Link href={href(page + 1)}>Berikutnya →</Link>}
      </nav>}
    </section>}
  </div>;
}
