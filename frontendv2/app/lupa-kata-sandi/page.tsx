import { AuthForm } from "@/components/auth-form";
import { safeDestination } from "@/lib/auth-server";

export const metadata = { title: "Lupa Kata Sandi" };
export default async function ForgotPasswordPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return <AuthForm mode="forgot" next={safeDestination(next)} />;
}
