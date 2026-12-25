import Link from "next/link";
import Image from "next/image";
import { assetUrl, rupiah } from "@/lib/api";
import { profilePath, packagesPath } from "../_professional/model";
import { loadProfile, loadServices, requireProfessional } from "../_professional/server";
import ui from "../portofolio/portfolio.module.css";
import s from "../_professional/professional.module.css";

export const metadata = { title: "Profil profesional" };

export default async function ProfessionalProfile() {
  const owner = await requireProfessional(profilePath);
  const [profile, services] = await Promise.all([loadProfile(owner), loadServices(owner)]);
  if (!profile) return <p className="dash-content" role="alert">Profil gagal dimuat. Silakan muat ulang halaman.</p>;
  const photo = assetUrl(profile.avatar_url);
  const active = services?.filter(item => item.status === "active");
  const prices = active?.map(item => Number(item.price)).filter(Number.isFinite);
  const starting = prices?.length ? rupiah(Math.min(...prices)) : undefined;
  return <div className={"dash-content " + ui.scope}>
    <div className="dash-topline"><Link href="/dashboard">← DASHBOARD</Link><span>{owner.role.label}</span></div>
    <header className={ui.header}>
      <h1>Profil profesional</h1>
      <Link href={profilePath + "/edit"} className="dash-primary-link">Edit profil ↗</Link>
    </header>
    <section className={s.hero}>
      <div className={s.avatar}>{photo ? <Image alt="" fill unoptimized src={photo} referrerPolicy="no-referrer" /> : profile.name.slice(0, 1).toUpperCase()}</div>
      <div><span>{owner.role.label}</span><h2>{profile.name}</h2>{profile.username && <span>@{profile.username}</span>}</div>
      <div className={s.quote}><span>Tarif mulai</span><strong>{starting ?? "—"}</strong><span>{active ? active.length + " paket aktif" : "Paket gagal dimuat"}</span></div>
    </section>
    <div className={s.columns}>
      <section className="dash-work-panel">
        <span className="dash-eyebrow">PENDAFTARAN KREATOR</span>
        <h2>Keahlian</h2>
        <p>{profile.application?.skill_description || "Belum ada deskripsi keahlian."}</p>
        <hr />
        <h2>Pengalaman</h2>
        <p>{profile.application?.experience || "Belum ada pengalaman tercatat."}</p>
        <Link href="/dashboard/portofolio">Kelola portofolio ↗</Link>
      </section>
      <section className="dash-work-panel">
        <span className="dash-eyebrow">LAYANAN</span><h2>Ringkasan profesional</h2>
        <dl><dt>Kapasitas kerja</dt><dd>{profile.max_work_capacity ?? "Belum diatur"}</dd>
          <dt>Pengikut</dt><dd>{profile.followers_count ?? "—"}</dd>
          <dt>Menunggu tinjauan</dt><dd>{services?.filter(item => item.status === "pending").length ?? "—"}</dd></dl>
        <Link href="/dashboard/kalender">Atur jadwal harian ↗</Link>
        <br />
        <Link href={packagesPath}>Kelola paket dan tarif ↗</Link>
      </section>
    </div>
  </div>;
}
