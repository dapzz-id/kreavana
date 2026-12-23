import { AuthForm } from "@/components/auth-form";
import { safeDestination } from "@/lib/auth-server";

export const metadata = { title: "Verifikasi Email" };
export default async function VerifyEmailPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return <AuthForm mode="verify" next={safeDestination(next)} />;
}
