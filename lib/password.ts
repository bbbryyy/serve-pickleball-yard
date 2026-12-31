export const MIN_PASSWORD = 10;
const MAX_BYTES = 72; // bcrypt, which Supabase Auth uses, stores no more than this

/** What's wrong with a new password, or null when it's fine. */
export function checkNewPassword(password: string, again: string): string | null {
  if (password.length < MIN_PASSWORD) return `Use at least ${MIN_PASSWORD} characters.`;
  if (new TextEncoder().encode(password).length > MAX_BYTES) return "That password is too long. Use 72 characters or fewer.";
  if (password !== again) return "The two passwords don't match. Type them again.";
  return null;
}

/** Supabase Auth error code → a message the person can act on. */
export function passwordError(code: string | undefined): string {
  if (code === "same_password") return "Choose a password that's different from the one you have now.";
  if (code === "weak_password") return "Choose a stronger password. Mix letters, numbers and symbols.";
  if (code === "reauthentication_needed") return "Sign out, sign in again, then change your password.";
  return "Couldn't save the new password. Try again.";
}
