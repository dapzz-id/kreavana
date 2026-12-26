import Link from "next/link";
import { redirect } from "next/navigation";
import { base, canDispute } from "./model";
import { context } from "./server";
import { Editor } from "./editor";
import s from "../booking/booking.module.css";

export async function ReviewForm({ id, mode }: { id: string; mode: "nilai" | "banding" }) {
  const path = base + "/" + id;
  const result = await context(id);
  if (!result) redirect(path);
  const { received, project, role, rate } = result;
  const target = mode === "nilai" ? rate && project.posted_by : canDispute(received) && received?.id;
  if (!target) redirect(path);
  return <div className={"dash-content " + s.scope}>
    <div className="dash-topline"><Link href={path}>← ULASAN PROYEK</Link><span>{role.label}</span></div>
    <header className={s.head}><div><span className="dash-eyebrow">{project.title}</span>
      <h1>{mode === "nilai" ? "Nilai klien" : "Banding ulasan"}</h1><p>{project.poster?.name}</p>
      {mode === "banding" && received && <p>★ {Number(received.rating)} · {received.comment || "Tanpa komentar"}</p>}
    </div></header>
    <Editor id={id} mode={mode} target={target} />
  </div>;
}
