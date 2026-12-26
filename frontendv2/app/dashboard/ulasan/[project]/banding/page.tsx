import { ReviewForm } from "../../form-page";

export const metadata = { title: "Banding ulasan" };
export default async function Page({ params }: { params: Promise<{ project: string }> }) {
  return <ReviewForm id={(await params).project} mode="banding" />;
}
