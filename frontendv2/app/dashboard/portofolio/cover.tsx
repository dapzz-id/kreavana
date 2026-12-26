import Image from "next/image";
import { assetUrl } from "@/lib/api";
import type { Work } from "./portfolio";
import styles from "./portfolio.module.css";

export function Cover({ work, full = false }: { work: Work; full?: boolean }) {
  const url = assetUrl(work.image_url);
  return <div className={styles.cover + (full ? " " + styles.full : "")}>
    {url ? <Image src={url} alt={work.title} fill unoptimized referrerPolicy="no-referrer" />
      : <span>{work.title.slice(0, 1).toUpperCase()}</span>}
  </div>;
}
