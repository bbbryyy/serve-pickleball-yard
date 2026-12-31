/** Icon for a rental tile without a photo: a ball for ball rentals, a paddle for anything else. */
export function RentalIcon({ name, className = "" }: { name: string; className?: string }) {
  const ball = /\bballs?\b/i.test(name);
  return (
    <svg viewBox="0 0 24 24" className={className} fill="none" stroke="currentColor" strokeWidth={1.6} strokeLinecap="round" aria-hidden>
      {ball ? (
        <>
          <circle cx="12" cy="12" r="9" />
          {[[12, 7], [7.5, 10.5], [16.5, 10.5], [9.5, 15.5], [14.5, 15.5], [12, 11.5]].map(([x, y]) => (
            <circle key={`${x}-${y}`} cx={x} cy={y} r="0.9" fill="currentColor" stroke="none" />
          ))}
        </>
      ) : (
        <>
          <rect x="6" y="2.5" width="12" height="13" rx="4.5" />
          <path d="M10.2 15.5v4.7a1.3 1.3 0 0 0 1.3 1.3h1a1.3 1.3 0 0 0 1.3-1.3v-4.7" />
        </>
      )}
    </svg>
  );
}
