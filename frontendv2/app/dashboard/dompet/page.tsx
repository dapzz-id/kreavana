import { Overview } from "./overview";

export const metadata = { title: "Dompet" };
export default async function Page({ searchParams }: { searchParams: Promise<{ page?: string; tab?: string }> }) {
  const { page, tab } = await searchParams;
  return <Overview view={tab === "requests" ? "requests" : "all"} page={page} />;
}
