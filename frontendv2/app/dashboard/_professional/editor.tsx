"use client";

import { useEffect, useState, useTransition } from "react";
import Image from "next/image";
import Link from "next/link";
import { rupiah } from "@/lib/api";
import { maxImage } from "../portofolio/portfolio";
import { profilePath, packagesPath, type Profile, type Service } from "./model";
import { changeService, updateProfile } from "./actions";
import ui from "../portofolio/portfolio.module.css";
import s from "./professional.module.css";

type Props = { profile: Profile; brief?: never; service?: never } |
  { profile?: never; brief: string; service?: Pick<Service, "id" | "title" | "description" | "duration_info" | "thumbnail_url" | "price"> };

export function Editor({ profile, brief, service }: Props) {
  const [preview, setPreview] = useState("");
  const [error, setError] = useState("");
  const [pending, start] = useTransition();
  const [price, setPrice] = useState(service ? String(service.price).replace(/\.00$/, "") : "");
  const original = profile ? profile.avatar_url : service?.thumbnail_url;
  const image = preview || (original?.startsWith("https://") ? original : "");
  const back = profile ? profilePath : packagesPath;
  useEffect(() => () => { if (preview) URL.revokeObjectURL(preview); }, [preview]);

  function submit(data: FormData, remove = false) {
    if (pending) return;
    setError("");
    start(async () => {
      try {
        const message = profile ? await updateProfile(data)
          : await changeService(remove ? "delete" : service ? "edit" : "create", service?.id ?? "", data);
        if (message) setError(message);
      } catch { setError("Periksa koneksi dan muat ulang halaman sebelum mencoba lagi."); }
    });
  }

  return <div className={"dash-content " + ui.scope}>
    <div className="dash-topline"><Link href={back}>← {profile ? "PROFIL PROFESIONAL" : "PAKET & TARIF"}</Link></div>
    <h1>{profile ? "Edit profil profesional" : service ? "Edit paket" : "Buat paket layanan"}</h1>
    <form className={ui.form} onSubmit={event => { event.preventDefault(); submit(new FormData(event.currentTarget)); }}>
      <fieldset disabled={pending}>
        <div className={ui.fields + " " + s.fields}>
          {profile ? <>
            <label className={ui.wide}>Nama tampilan
              <input required name="name" minLength={2} maxLength={100} defaultValue={profile.name} />
            </label>
            <label>Username
              <input name="username" required={!!profile.username} minLength={3} maxLength={50} defaultValue={profile.username ?? ""} />
            </label>
            <label>Kapasitas kerja
              <input type="number" min={0} max={10000} name="capacity" defaultValue={profile.max_work_capacity ?? ""} />
              <small>Kosongkan jika belum ditentukan.</small>
            </label>
            <p className={ui.wide}>Perubahan nama, username, dan foto juga berlaku pada akun Kreavana yang terhubung.</p>
          </> : <>
            <label className={ui.wide}>Nama paket
              <input required name="title" maxLength={200} defaultValue={service?.title} />
            </label>
            <label>Tarif per paket (Rp)
              <input required name="price" inputMode="numeric" pattern="[0-9]{1,13}" maxLength={13} value={price}
                onChange={e => setPrice(e.target.value)} />
              <small aria-live="polite">{/^\d{1,13}$/.test(price) ? rupiah(price) : "Masukkan angka tanpa titik."}</small>
            </label>
            <label>Durasi atau satuan
              <input name="duration_info" required maxLength={100} defaultValue={service?.duration_info} />
              <small>Nyatakan jumlah jam, sesi, atau set.</small>
            </label>
            <label className={ui.wide}>Cakupan layanan
              <textarea name="description" rows={6} maxLength={4000} defaultValue={service?.description ?? ""} />
              <small>{brief}</small>
            </label>
            <p className={ui.wide}>{service ? "Mengubah paket akan mengembalikannya ke tahap peninjauan admin." : "Paket akan tampil setelah disetujui admin."}</p>
          </>}
        </div>
        <label>{profile ? "Foto profil" : "Foto sampul paket"}
          <div className={ui.cover + (profile ? " " + s.portrait : "")}>
            {image ? <Image fill unoptimized src={image} alt="Pratinjau foto" referrerPolicy="no-referrer" /> : <span>+</span>}
          </div>
          <input type="file" name="image" accept="image/jpeg,image/png,image/webp" required={!profile && !original}
            onChange={e => {
              const file = e.target.files?.[0];
              const invalid = file && (file.size > maxImage || !["image/jpeg", "image/png", "image/webp"].includes(file.type));
              const message = invalid ? "Pilih JPG, PNG, atau WebP maksimal 5 MB." : "";
              e.target.setCustomValidity(message);
              setError(message);
              setPreview(file && !invalid ? URL.createObjectURL(file) : "");
            }} />
          <small>JPG, PNG, atau WebP hingga 5 MB. Foto dapat dilihat publik.</small>
        </label>
      </fieldset>
      {error && <p role="alert">{error}</p>}
      <div className={ui.actions}>
        <button disabled={pending} className="dash-primary-link">{pending ? "Memproses…" : profile ? "Simpan profil" : "Ajukan paket"}</button>
        <Link href={back}>Batal</Link>
        {service && <button type="button" disabled={pending} className={ui.remove} onClick={() => {
          if (confirm("Hapus “" + service.title + "”? Paket yang sudah memiliki kontrak hanya akan dinonaktifkan.")) submit(new FormData(), true);
        }}>Hapus paket</button>}
      </div>
    </form>
  </div>;
}
