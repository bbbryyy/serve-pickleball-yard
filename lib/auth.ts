import "server-only";
import { redirect } from "next/navigation";
import { cache } from "react";
import { createUserClient } from "./supabase/server";

export type StaffRole = "staff" | "admin";
export type StaffUser = { id: string; email: string; fullName: string; role: StaffRole };
export type StaffAccount = StaffUser & { mustChangePassword: boolean };

/**
 * The signed-in, active account, even while it still has a temporary password.
 * Only for sign-in and the set-password step: use getStaffUser for access.
 */
export const getStaffAccount = cache(async (): Promise<StaffAccount | null> => {
  const supabase = await createUserClient();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) return null;
  const { data } = await supabase
    .from("staff_profiles")
    .select("full_name, email, role, active, must_change_password")
    .eq("user_id", auth.user.id)
    .maybeSingle();
  if (!data || !data.active) return null;
  return { id: auth.user.id, email: data.email, fullName: data.full_name, role: data.role, mustChangePassword: data.must_change_password };
});

/** The backoffice user, or null. Someone with a temporary password has no access yet. */
export async function getStaffUser(): Promise<StaffUser | null> {
  const account = await getStaffAccount();
  return account && !account.mustChangePassword ? account : null;
}

export async function requireStaff(): Promise<StaffUser> {
  const account = await getStaffAccount();
  if (!account) redirect("/backoffice/login");
  if (account.mustChangePassword) redirect("/backoffice/set-password");
  return account;
}

export async function requireAdmin(): Promise<StaffUser> {
  const user = await requireStaff();
  if (user.role !== "admin") redirect("/backoffice?denied=1");
  return user;
}
