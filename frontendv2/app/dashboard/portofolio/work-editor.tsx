"use client";

import { useEffect, useState, useTransition, type FormEvent } from "react";
import Link from "next/link";
import Image from "next/image";
import { changeWork } from "./actions";
import { maxImage, root, type Work } from "./portfolio";
import styles from "./portfolio.module.css";

export function WorkEditor({ work }: { work?: Work }) {
  const [pending, start] = useTransition();
  const [error, setError] = useState("");
  const [preview, setPreview] = useState("");
  const [removeCover, setRemoveCover] = useState(false);
  useEffect(() => () => { if (preview) URL.revokeObjectURL(preview); }, [preview]);
  const image = preview || (!removeCover && work?.image_url?.startsWith("https://") ? work.image_url : "");

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    const file = data.get("image");
    if (file instanceof File && file.size > maxImage) return setError("Ukuran sampul maksimal 5 MB.");
    run(work ? "edit" : "create", data);
  }

  function run(action: "create" | "edit" | "delete", data: FormData) {
    if (pending) return;
    setError("");
    start(async () => {
      try { setError(await changeWork(action, work?.id ?? "", data)); }
      catch { setError("Periksa koneksi dan muat ulang portofolio sebelum mencoba lagi."); }
    });
  }

  return <div className={"dash-content " + styles.scope}>
    <div className="dash-topline"><Link href={root}>← PORTOFOLIO SAYA</Link></div>
    <h1>{work ? "Edit karya" : "Tambah karya"}</h1>
    <form onSubmit={submit} className={styles.form}>
      <fieldset disabled={pending}>
        <div className={styles.fields}>
          <label className={styles.wide}>Judul karya *
            <input name="title" required maxLength={255} defaultValue={work?.title} />
          </label>
          <label>Kategori<input name="category" maxLength={100} defaultValue={work?.category ?? ""} /></label>
          <label>Tanggal acara<input name="event_date" type="date" defaultValue={work?.event_date?.slice(0, 10)} /></label>
          <label>Lokasi<input name="location" maxLength={150} defaultValue={work?.location ?? ""} /></label>
          <label>Nama klien<input name="client_name" maxLength={150} defaultValue={work?.client_name ?? ""} /></label>
          <label className={styles.wide}>Deskripsi
            <textarea name="description" rows={5} maxLength={255} defaultValue={work?.description ?? ""} />
            <small>Ceritakan peranmu dalam maksimal 255 karakter.</small>
          </label>
        </div>
        <div><label>Foto sampul
          <div className={styles.cover}>{image ? <Image src={image} alt="Pratinjau sampul" unoptimized fill referrerPolicy="no-referrer" /> : <span>+</span>}</div>
          <input name="image" type="file" accept="image/jpeg,image/png,image/webp" onChange={event => {
            const file = event.target.files?.[0];
            const invalid = file && (file.size > maxImage || !["image/jpeg", "image/png", "image/webp"].includes(file.type));
            setPreview(file && !invalid ? URL.createObjectURL(file) : "");
            setError(invalid ? "Pilih JPG, PNG, atau WebP maksimal 5 MB." : "");
            event.target.setCustomValidity(invalid ? "Pilih sampul yang valid." : "");
          }} />
          <small>JPG, PNG, atau WebP hingga 5 MB. Foto dapat dilihat publik.</small>
        </label>
        {work?.image_url && !preview && <label className={styles.clearCover}>
          <input type="checkbox" name="remove_cover" value="yes" checked={removeCover}
            onChange={event => setRemoveCover(event.target.checked)} /> Lepas sampul dari karya
        </label>}</div>
      </fieldset>
      {error && <p role="alert">{error}</p>}
      <div className={styles.actions}>
        <button className="dash-primary-link" disabled={pending}>{pending ? "Memproses…" : "Simpan karya"}</button>
        <Link href={root}>Batal</Link>
        {work && <button className={styles.remove} type="button" disabled={pending} onClick={() => {
          if (window.confirm("Hapus “" + work.title + "” dari portofolio? Tindakan ini tidak dapat dibatalkan.")) run("delete", new FormData());
        }}>Hapus karya</button>}
      </div>
    </form>
  </div>;
}
