import { AuthForm } from "@/components/auth-form";
import { safeDestination } from "@/lib/auth-server";

export const metadata = { title: "Atur Ulang Kata Sandi" };
export default async function ResetPasswordPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return <AuthForm mode="reset" next={safeDestination(next)} />;
}
