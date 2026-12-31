// Paddle and ball rentals (pure helpers shared by reports and Dink).

export type GearRow = { date: string; item: string; method: string; qty: number; revenue: number };

/** "10 paddles · 5 balls" from rental rows; items are named "Paddle rental", "Ball rental". */
export function gearCounts(rows: GearRow[]): string {
  const counts = new Map<string, number>();
  for (const r of rows) {
    const name = r.item.replace(/\s+rental$/i, "").toLowerCase();
    counts.set(name, (counts.get(name) ?? 0) + r.qty);
  }
  return [...counts].map(([name, n]) => `${n.toLocaleString()} ${name}${n === 1 ? "" : "s"}`).join(" · ");
}
