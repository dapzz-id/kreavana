import Link from "next/link";
import Image from "next/image";
import { Pagination } from "@/components/pagination";
import { roleLabel } from "@/lib/dashboard-role";
import { assetUrl } from "@/lib/api";
import { root, validId } from "./portfolio";
import { requirePortfolio, loadWorks } from "./server";
import styles from "./portfolio.module.css";

export const metadata = { title: "Portofolio saya" };

export default async function PortfolioPage({ searchParams }: { searchParams: Promise<{ page?: string }> }) {
  const account = await requirePortfolio();
  const works = await loadWorks();
  const total = works?.length ?? 0;
  const pages = Math.max(1, Math.ceil(total / 6));
  const requested = Number((await searchParams).page);
  const page = Number.isSafeInteger(requested) ? Math.min(pages, Math.max(1, requested)) : 1;
  return <div className={"dash-content " + styles.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{roleLabel(account)}</span></div>
    <header className={styles.header}>
      <div><span className="dash-eyebrow">{roleLabel(account)}</span><h1>Portofolio saya</h1>
        {works && <p>{total} karya</p>}</div>
      <Link className="dash-primary-link" href={root + "/tambah"}>+ Tambah karya</Link>
    </header>
    {!works ? <p role="alert">Portofolio gagal dimuat. <Link href={root}>Coba lagi</Link></p>
      : !total ? <section className={styles.empty}><h2>Belum ada karya</h2>
        <p>Tambahkan penampilan pertamamu beserta peran dan foto acara.</p></section>
      : <div className={styles.gallery}>
        {works.slice((page - 1) * 6, page * 6).map(work => {
          const url = assetUrl(work.image_url);
          return <article key={work.id}>
            <div className={styles.cover}>
              {url ? <Image src={url} alt={work.title} fill unoptimized referrerPolicy="no-referrer" />
                : <span>{work.title.slice(0, 1).toUpperCase()}</span>}
            </div>
            <div className={styles.info}>
              {work.category && <span className="dash-eyebrow">{work.category}</span>}
              <h2>{work.title}</h2>
              <p>{[work.location, work.event_date?.slice(0, 10)].filter(Boolean).join(" · ")}</p>
              {work.description && <p>{work.description}</p>}
              {validId(work.id) && <Link href={root + "/" + work.id + "/edit"} aria-label={"Kelola " + work.title}>Kelola karya ↗</Link>}
            </div>
          </article>;
        })}
      </div>}
    <Pagination pathname={root} page={page} lastPage={pages} params={{}} />
  </div>;
}
