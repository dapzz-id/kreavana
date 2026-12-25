import { Editor } from "../../_professional/editor";
import { profilePath } from "../../_professional/model";
import { loadProfile, requireProfessional } from "../../_professional/server";

export const metadata = { title: "Edit profil profesional" };

export default async function EditProfile() {
  const owner = await requireProfessional(profilePath + "/edit");
  const profile = await loadProfile(owner);
  if (!profile) return <p className="dash-content" role="alert">Profil gagal dimuat. Silakan muat ulang halaman.</p>;
  return <Editor profile={{ name: profile.name, username: profile.username, avatar_url: profile.avatar_url, max_work_capacity: profile.max_work_capacity }} />;
}
