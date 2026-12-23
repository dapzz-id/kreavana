import { AuthForm } from "@/components/auth-form";
import { safeDestination } from "@/lib/auth-server";

export const metadata = { title: "Verifikasi 2FA" };
export default async function VerifyMfaPage({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const { next } = await searchParams;
  return <AuthForm mode="mfa" next={safeDestination(next)} />;
}
