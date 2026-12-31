"use server";

import { redirect } from "next/navigation";
import { getStaffAccount, requireStaff } from "@/lib/auth";
import { checkNewPassword, passwordError } from "@/lib/password";
import { createAnonClient, createServiceClient, createUserClient } from "@/lib/supabase/server";

export type PasswordResult = { error?: string; ok?: string };

const field = (form: FormData, name: string) => String(form.get(name) ?? "");

/** First sign-in: replaces the temporary password, then opens the backoffice. */
export async function setOwnPassword(_prev: PasswordResult, form: FormData): Promise<PasswordResult> {
  const account = await getStaffAccount();
  if (!account) redirect("/backoffice/login");
  // without a temporary password, the current one is needed: see changePassword
  if (!account.mustChangePassword) redirect("/backoffice");

  const password = field(form, "new-password");
  const problem = checkNewPassword(password, field(form, "new-password-again"));
  if (problem) return { error: problem };

  const supabase = await createUserClient();
  const { error } = await supabase.auth.updateUser({ password }); // refuses the temporary password itself
  if (error) return { error: passwordError(error.code) };
  const { error: flagError } = await createServiceClient()
    .from("staff_profiles")
    .update({ must_change_password: false })
    .eq("user_id", account.id);
  if (flagError) return { error: "Your password was changed, but the backoffice couldn't open. Try once more with another new password." };
  redirect("/backoffice");
}

/** Any time: changes the password after checking the current one. */
export async function changePassword(_prev: PasswordResult, form: FormData): Promise<PasswordResult> {
  const user = await requireStaff();
  const password = field(form, "new-password");
  const problem = checkNewPassword(password, field(form, "new-password-again"));
  if (problem) return { error: problem };

  const checker = createAnonClient();
  const { data, error: wrong } = await checker.auth.signInWithPassword({ email: user.email, password: field(form, "current-password") });
  if (wrong && wrong.code !== "invalid_credentials") return { error: "Couldn't check your current password. Wait a minute and try again." };
  if (wrong || data.user?.id !== user.id) return { error: "Your current password isn't right." };
  await checker.auth.signOut({ scope: "local" });

  const supabase = await createUserClient();
  const { error } = await supabase.auth.updateUser({ password });
  if (error) return { error: passwordError(error.code) };
  return { ok: "Password changed. Use the new one next time you sign in." };
}
