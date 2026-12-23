import { AuthForm } from "@/components/auth-form";
import { safeDestination } from "@/lib/auth-server";

export const metadata = { title: "Daftar Gratis" };
export default async function RegisterPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return <AuthForm mode="register" next={safeDestination(next || "/dashboard")} />;
}
