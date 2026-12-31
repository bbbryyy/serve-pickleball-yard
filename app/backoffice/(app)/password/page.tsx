import { PasswordForm } from "@/components/PasswordForm";
import { requireStaff } from "@/lib/auth";
import { changePassword } from "../../password-actions";

export default async function PasswordPage() {
  const user = await requireStaff();
  return (
    <div className="max-w-md space-y-6">
      <div>
        <h1 className="font-display text-3xl font-semibold text-steel uppercase">Change password</h1>
        <p className="text-sm text-steel/70">For {user.email}. Your other devices will be signed out.</p>
      </div>
      <div className="card p-5">
        <PasswordForm action={changePassword} email={user.email} />
      </div>
    </div>
  );
}
