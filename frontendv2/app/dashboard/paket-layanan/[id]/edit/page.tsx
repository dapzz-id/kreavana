import { notFound } from "next/navigation";
import { Editor } from "../../../_professional/editor";
import { packagesPath } from "../../../_professional/model";
import { loadServices, requireProfessional } from "../../../_professional/server";
import { validId } from "../../../portofolio/portfolio";

export const metadata = { title: "Edit paket layanan" };

export default async function EditPackage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!validId(id)) notFound();
  const owner = await requireProfessional(packagesPath + "/" + id + "/edit");
  const services = await loadServices(owner);
  if (!services) return <p className="dash-content" role="alert">Paket gagal dimuat. Silakan muat ulang halaman.</p>;
  const item = services.find(item => item.id === id);
  if (!item) notFound();
  const { title, duration_info, price, description, thumbnail_url } = item;
  return <Editor key={id} brief={owner.role.brief} service={{ id, title, duration_info, price, description, thumbnail_url }} />;
}
