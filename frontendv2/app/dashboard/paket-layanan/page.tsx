import Link from "next/link";
import Image from "next/image";
import { assetUrl, rupiah } from "@/lib/api";
import { Pagination } from "@/components/pagination";
import { packagesPath, profilePath } from "../_professional/model";
import { loadServices, requireProfessional } from "../_professional/server";
import { validId } from "../portofolio/portfolio";
import ui from "../portofolio/portfolio.module.css";
import s from "../_professional/professional.module.css";

export const metadata = { title: "Paket layanan & tarif" };

const labels = new Map([["active", "Aktif"], ["pending", "Menunggu tinjauan"], ["rejected", "Ditolak"], ["inactive", "Nonaktif"]]);

export default async function PackageList({ searchParams }: { searchParams: Promise<{ page?: string; status?: string }> }) {
  const owner = await requireProfessional(packagesPath);
  const services = await loadServices(owner);
  const query = await searchParams;
  const status = query.status && labels.has(query.status) ? query.status : undefined;
  const items = services?.filter(item => !status || item.status === status);
  const lastPage = Math.max(1, Math.ceil((items?.length ?? 0) / 6));
  const requested = Number(query.page);
  const page = Number.isSafeInteger(requested) ? Math.max(1, Math.min(lastPage, requested)) : 1;
  return <div className={"dash-content " + ui.scope}>
    <div className="dash-topline"><Link href={profilePath}>← PROFIL PROFESIONAL</Link><span>{owner.role.label}</span></div>
    <header className={ui.header}>
      <div><span className="dash-eyebrow">{owner.role.label}</span><h1>Paket layanan &amp; tarif</h1>
        <p>Hanya paket aktif yang tampil untuk klien.</p></div>
      <Link href={packagesPath + "/tambah"} className="dash-primary-link">+ Buat paket</Link>
    </header>
    {services && <nav className={s.filters} aria-label="Filter status paket">
      <Link href={packagesPath} aria-current={!status ? "page" : undefined}>Semua ({services.length})</Link>
      {Array.from(labels, ([key, label]) => <Link key={key} href={packagesPath + "?status=" + key}
        aria-current={status === key ? "page" : undefined}>{label} ({services.filter(item => item.status === key).length})</Link>)}
    </nav>}
    {!items ? <p role="alert">Paket gagal dimuat. Silakan muat ulang halaman.</p>
      : !items.length ? <section className={ui.empty}><h2>{status ? "Tidak ada paket dengan status ini" : "Belum ada paket layanan"}</h2>
        <p>{status ? "Pilih status lain untuk melihat paketmu." : owner.role.brief}</p></section>
      : <div className={ui.gallery}>
        {items.slice((page - 1) * 6, page * 6).map(item => {
          const image = assetUrl(item.thumbnail_url);
          return <article key={item.id}>
            <div className={ui.cover}>{image ? <Image src={image} alt="" fill unoptimized referrerPolicy="no-referrer" /> : <span>{item.title.slice(0, 1)}</span>}
              <b className={s.badge}>{labels.get(item.status) ?? item.status}</b>
            </div>
            <div className={ui.info}>
              <h2>{item.title}</h2>
              <div className={s.price}><strong>{rupiah(item.price) ?? "—"}</strong>{item.duration_info && <small> / {item.duration_info}</small>}</div>
              {item.description && <details><summary>Cakupan layanan</summary><p>{item.description}</p></details>}
              {item.review_note && <p className={s.note}>Catatan admin — {item.review_note}</p>}
              {validId(item.id) && <Link href={packagesPath + "/" + item.id + "/edit"} aria-label={"Kelola " + item.title}>Kelola paket ↗</Link>}
            </div>
          </article>;
        })}
      </div>}
    <Pagination pathname={packagesPath} page={page} lastPage={lastPage} params={{ status }} />
  </div>;
}
