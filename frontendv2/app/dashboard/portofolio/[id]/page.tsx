import Link from "next/link";
import { notFound } from "next/navigation";
import { root, validId } from "../portfolio";
import { requirePortfolio, loadWorks } from "../server";
import { gallery, eventDate, type Query } from "../gallery";
import { Cover } from "../cover";
import styles from "../portfolio.module.css";

export const metadata = { title: "Detail karya" };

export default async function WorkPage({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Promise<Query>;
}) {
  const { id } = await params;
  if (!validId(id)) notFound();
  await requirePortfolio(root + "/" + id);
  const works = await loadWorks();
  if (!works) return <div className="dash-content" role="alert">Karya gagal dimuat. <Link href={root}>Kembali ke galeri</Link></div>;
  const view = gallery(works, await searchParams);
  const index = view.results.findIndex(item => item.id === id);
  const work = view.results[index];
  if (!work) notFound();
  const status = work.verification_status;
  const verification = status === "verified" ? "Terverifikasi" : status === "self_reported" ? "Ditambahkan sendiri"
    : status === "unverified" ? "Belum terverifikasi" : "";
  const href = (position: number) => root + "/" + view.results[position].id + view.suffix(position);
  return <div className={"dash-content " + styles.scope}>
    <div className="dash-topline"><Link href={root + view.suffix(index)}>← GALERI KARYA</Link>
      <span>{index + 1} dari {view.results.length}</span></div>
    <article className={styles.detail}>
      <Cover work={work} full />
      <div className={styles.info}>
        {work.category && <span className="dash-eyebrow">{work.category}</span>}
        <h1>{work.title}</h1>
        {work.description && <p>{work.description}</p>}
        <dl>
          {work.event_date && <><dt>Tanggal acara</dt><dd>{eventDate(work.event_date)}</dd></>}
          {work.location && <><dt>Lokasi</dt><dd>{work.location}</dd></>}
          {work.client_name && <><dt>Klien</dt><dd>{work.client_name}</dd></>}
          {work.source && <><dt>Asal karya</dt><dd>{work.source === "internal" ? "Kreavana" : "Luar Kreavana"}</dd></>}
          {verification && <><dt>Status</dt><dd>{verification}</dd></>}
        </dl>
        <Link href={root + "/" + id + "/edit"}>Edit karya ↗</Link>
      </div>
    </article>
    <nav aria-label="Navigasi karya" className={styles.summary}>
      {index > 0 ? <Link href={href(index - 1)}>← Sebelumnya</Link> : <span />}
      {index + 1 < view.results.length && <Link href={href(index + 1)}>Berikutnya →</Link>}
    </nav>
  </div>;
}
