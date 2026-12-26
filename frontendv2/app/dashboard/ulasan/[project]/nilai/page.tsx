import { ReviewForm } from "../../form-page";

export const metadata = { title: "Nilai klien" };
export default async function Page({ params }: { params: Promise<{ project: string }> }) {
  return <ReviewForm id={(await params).project} mode="nilai" />;
}
