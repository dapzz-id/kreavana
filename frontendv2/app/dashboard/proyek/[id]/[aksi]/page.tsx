import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { base, permitted } from "../../model";
import { load } from "../../server";
import { Editor } from "../../editor";
import s from "../../../booking/booking.module.css";

export const metadata = { title: "Perbarui proyek" };
export default async function Edit({ params }: { params: Promise<{ id: string; aksi: string }> }) {
  const { id, aksi } = await params;
  if (aksi !== "progres" && aksi !== "kirim") notFound();
  const { c, a, role } = await load(id);
  const path = base + "/" + id;
  if (!a || !permitted(c, a, aksi)) redirect(path);
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={path}>← DETAIL PROYEK</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{c.title}</span>
      <h1>{aksi === "progres" ? "Perbarui progres" : "Kirim hasil kerja"}</h1></div></header>
    <Editor id={id} version={c.updated_at} action={aksi} progress={a.worker_progress} />
  </div>;
}
