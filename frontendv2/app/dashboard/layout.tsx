import { requireAccount } from "@/lib/auth-server";
import { DashboardSidebar } from "@/components/dashboard-sidebar";

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  const account = await requireAccount("/dashboard");
  return <div className="dashboard-shell"><DashboardSidebar account={account} /><div className="dash-main">{children}</div></div>;
}
