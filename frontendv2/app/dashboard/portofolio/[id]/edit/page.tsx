import Link from "next/link";
import { notFound } from "next/navigation";
import { root, validId } from "../../portfolio";
import { loadWorks, requirePortfolio } from "../../server";
import { WorkEditor } from "../../work-editor";

export const metadata = { title: "Edit karya" };

export default async function EditWorkPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!validId(id)) notFound();
  await requirePortfolio(root + "/" + id + "/edit");
  const works = await loadWorks();
  if (!works) return <div className="dash-content" role="alert">Karya gagal dimuat. <Link href={root}>Kembali ke portofolio</Link></div>;
  const work = works.find(item => item.id === id);
  if (!work) notFound();
  const { title, category, location, event_date, client_name, description, image_url } = work;
  return <WorkEditor key={id} work={{ id, title, category, location, event_date, client_name, description, image_url }} />;
}
