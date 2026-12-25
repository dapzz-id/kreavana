import { Editor } from "../../_professional/editor";
import { packagesPath } from "../../_professional/model";
import { requireProfessional } from "../../_professional/server";

export const metadata = { title: "Buat paket layanan" };

export default async function CreatePackage() {
  const { role } = await requireProfessional(packagesPath + "/tambah");
  return <Editor brief={role.brief} />;
}
