"use client";

import { useActionState } from "react";
import { MIN_PASSWORD } from "@/lib/password";

type Result = { error?: string; ok?: string };

/** New password form. Asks for the current password too, unless it's the first sign-in with a temporary one. */
export function PasswordForm({
  action,
  email,
  firstTime = false,
}: {
  action: (prev: Result, form: FormData) => Promise<Result>;
  email: string;
  firstTime?: boolean;
}) {
  const [state, submit, pending] = useActionState(action, {} as Result);
  return (
    <form action={submit} className="space-y-3">
      {/* tells password managers which account to update */}
      <input type="email" name="email" value={email} autoComplete="username" readOnly hidden />
      {!firstTime && (
        <div>
          <label className="label" htmlFor="current-password">Current password</label>
          <input id="current-password" name="current-password" type="password" className="input" required autoComplete="current-password" />
        </div>
      )}
      <div>
        <label className="label" htmlFor="new-password">New password</label>
        <input id="new-password" name="new-password" type="password" className="input" required minLength={MIN_PASSWORD} autoComplete="new-password" aria-describedby="password-hint" />
      </div>
      <div>
        <label className="label" htmlFor="new-password-again">Type it again</label>
        <input id="new-password-again" name="new-password-again" type="password" className="input" required minLength={MIN_PASSWORD} autoComplete="new-password" enterKeyHint="done" />
      </div>
      <p id="password-hint" className="text-xs text-steel/70">
        At least {MIN_PASSWORD} characters, and different from {firstTime ? "the temporary one" : "your current one"}.
      </p>
      {state.error && <p role="alert" className="rounded-md bg-red-50 px-3 py-2 text-sm text-red-700">{state.error}</p>}
      {state.ok && <p role="status" className="rounded-md bg-ball/30 px-3 py-2 text-sm text-ball-dark">{state.ok}</p>}
      <button className="btn-court w-full py-3" disabled={pending}>{pending ? "Saving…" : firstTime ? "Save and continue" : "Save password"}</button>
    </form>
  );
}
