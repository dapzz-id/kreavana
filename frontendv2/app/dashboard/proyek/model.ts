import type { Contract } from "../booking/model";
import type { Application } from "../lamaran/model";

export const base = "/dashboard/proyek";
export type Result = { id: string; title: string; type: string; uploaded_at: string; uploaded_by?: string; notes?: string; url?: string };
export type Project = Contract & { opportunity_id?: string; worker_progress?: number; deliverables?: Result[] };
export type Assignment = Application & { worker_progress: number; worker_status: string; revision_notes?: string; submitted_deliverables?: Result[] };

export function active(c: Project) {
  return ["active", "approved", "escrow_paid"].includes(c.contract_status)
    && ["pending", "scheduled", "in_progress", "revision", "review", "submitted"].includes(c.work_status);
}
export function permitted(c: Project, a: Assignment | undefined, action: string) {
  if (!a || !active(c) || a.status !== "approved" || !c.opportunity_id || c.opportunity_id !== a.opportunity_id
    || a.creator_id !== c.creator_id || !Number.isInteger(a.worker_progress) || a.worker_progress < 0 || a.worker_progress >= 100
    || !["assigned", "in_progress", "revision", "review"].includes(a.worker_status)) return false;
  if (action === "kirim" && c.work_status === "review") return true;
  return (action === "kirim" || (action === "progres" && a.worker_status !== "review"))
    && ["in_progress", "revision"].includes(c.work_status);
}
export function progress(value: unknown) {
  return typeof value === "string" && /^(0|[1-9]\d?)$/.test(value) ? Number(value) : null;
}
export function safeUrl(value: unknown) {
  if (typeof value !== "string" || value.length > 1000 || !/^https:\/\//i.test(value) || /[\s\\]/.test(value)) return null;
  try {
    const url = new URL(value);
    return url.username || url.password ? null : url.href;
  } catch { return null; }
}
export const maxSize = 5 * 1024 * 1024;
const formats = {
  jpg: "image", jpeg: "image", png: "image", webp: "image", pdf: "document",
  mp3: "document", wav: "document", m4a: "document", mp4: "video", mov: "video", webm: "video",
};
export const accept = Object.keys(formats).map(ext => "." + ext).join(",");
export async function delivery(data: FormData) {
  const title = data.get("title");
  const notes = data.get("notes");
  if (typeof title !== "string" || !title.trim() || title.length > 200 || typeof notes !== "string"
    || notes.length > 1000 || (title + notes).includes("\0")) return null;
  const body = new FormData();
  body.set("title", title.trim());
  if (notes.trim()) body.set("notes", notes.trim());
  const file = data.get("file");
  if (file instanceof File && file.size) {
    if (file.size > maxSize || data.get("url")) return null;
    const ext = file.name.split(".").pop()?.toLowerCase();
    if (!ext || !Object.hasOwn(formats, ext)) return null;
    const bytes = new Uint8Array(await file.slice(0, 12).arrayBuffer());
    const header = String.fromCharCode(...bytes);
    const matches = {
      jpg: header.startsWith("\xff\xd8\xff"), jpeg: header.startsWith("\xff\xd8\xff"),
      png: header.startsWith("\x89PNG\r\n\x1a\n"), pdf: header.startsWith("%PDF-"),
      webp: header.startsWith("RIFF") && header.endsWith("WEBP"),
      wav: header.startsWith("RIFF") && header.endsWith("WAVE"),
      mp3: header.startsWith("ID3") || (bytes[0] === 255 && (bytes[1] & 224) === 224),
      webm: header.startsWith("\x1a\x45\xdf\xa3"),
      mp4: header.slice(4, 8) === "ftyp", mov: header.slice(4, 8) === "ftyp", m4a: header.slice(4, 8) === "ftyp",
    };
    if (!matches[ext as keyof typeof matches]) return null;
    body.set("file", file, "hasil." + ext);
    body.set("type", formats[ext as keyof typeof formats]);
  } else {
    const url = safeUrl(data.get("url"));
    if (!url || url.length > 1000) return null;
    body.set("url", url);
    body.set("type", "link");
  }
  return body;
}
