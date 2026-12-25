import { WorkEditor } from "../work-editor";
import { root } from "../portfolio";
import { requirePortfolio } from "../server";

export const metadata = { title: "Tambah karya" };

export default async function NewWorkPage() {
  await requirePortfolio(root + "/tambah");
  return <WorkEditor />;
}
