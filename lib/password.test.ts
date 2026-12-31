import { describe, expect, it } from "vitest";
import { checkNewPassword, passwordError } from "./password";

describe("checkNewPassword", () => {
  it("accepts a matching password of 10 or more characters", () => {
    expect(checkNewPassword("court-lime-42", "court-lime-42")).toBeNull();
    expect(checkNewPassword("1234567890", "1234567890")).toBeNull();
  });
  it("refuses a short password", () => {
    expect(checkNewPassword("123456789", "123456789")).toMatch(/at least 10/);
  });
  it("refuses one longer than sign-in can store, counting bytes", () => {
    expect(checkNewPassword("a".repeat(72), "a".repeat(72))).toBeNull();
    expect(checkNewPassword("a".repeat(73), "a".repeat(73))).toMatch(/too long/);
    expect(checkNewPassword("ñ".repeat(37), "ñ".repeat(37))).toMatch(/too long/);
  });
  it("refuses two different entries", () => {
    expect(checkNewPassword("court-lime-42", "court-lime-43")).toMatch(/don't match/);
  });
});

describe("passwordError", () => {
  it("explains the errors a person can fix", () => {
    expect(passwordError("same_password")).toMatch(/different/);
    expect(passwordError("weak_password")).toMatch(/stronger/);
    expect(passwordError("reauthentication_needed")).toMatch(/Sign out/);
  });
  it("falls back to a plain message", () => {
    expect(passwordError(undefined)).toMatch(/Couldn't save/);
  });
});
