import { describe, expect, it } from "vitest";
import { gearCounts, type GearRow } from "./gear";

const row = (item: string, qty: number, method = "cash"): GearRow => ({ date: "2026-12-31", item, method, qty, revenue: 0 });

describe("gearCounts", () => {
  it("adds up each rental across days and methods", () => {
    expect(gearCounts([row("Paddle rental", 2), row("Ball rental", 1), row("Paddle rental", 3, "gcash")])).toBe("5 paddles · 1 ball");
  });
  it("is empty with no rentals", () => {
    expect(gearCounts([])).toBe("");
  });
});
