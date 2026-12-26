import { Overview } from "../overview";

export const metadata = { title: "Pendapatan proyek" };
export default async function Page({ searchParams }: { searchParams: Promise<{ page?: string }> }) {
  return <Overview view="income" page={(await searchParams).page} />;
}
