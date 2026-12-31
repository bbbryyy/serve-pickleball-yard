import Image from "next/image";
import { redirect } from "next/navigation";
import { PasswordForm } from "@/components/PasswordForm";
import { getStaffAccount } from "@/lib/auth";
import { signOut } from "../actions";
import { setOwnPassword } from "../password-actions";

/** First sign-in with a temporary password. Sits outside the backoffice layout, which this person can't open yet. */
export default async function SetPasswordPage() {
  const account = await getStaffAccount();
  if (!account) redirect("/backoffice/login");
  if (!account.mustChangePassword) redirect("/backoffice");
  return (
    <div className="flex min-h-screen items-center justify-center bg-steel px-4 py-8">
      <div className="w-full max-w-sm rounded-2xl bg-white p-6">
        <Image src="/brand/logo.jpeg" alt="Serve Pickleball Yard" width={1678} height={937} className="mx-auto h-20 w-auto" />
        <h1 className="mt-4 text-center font-display text-2xl font-semibold text-steel uppercase">Set your own password</h1>
        <p className="mt-2 mb-5 text-center text-sm text-steel/80">
          Hi {account.fullName.split(" ")[0]}. You signed in with a temporary password. Choose a new one to continue.
        </p>
        <PasswordForm action={setOwnPassword} email={account.email} firstTime />
        <form action={signOut} className="mt-3 text-center">
          <button className="px-3 py-2 text-sm text-steel/70 hover:text-steel hover:underline">Sign out</button>
        </form>
      </div>
    </div>
  );
}
