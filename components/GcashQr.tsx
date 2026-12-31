import type { PaymentAccount } from "@/lib/settings";

/** The GCash QR code and account (used by court booking and open play payment pages). */
export function GcashQr({ gcash }: { gcash: PaymentAccount }) {
  return (
    <div className="card mt-5 max-w-sm border-2 border-[#0a6cff] p-4 text-center">
      <p className="font-display text-xl font-semibold text-[#0a4fb8]">GCash</p>
      {gcash.qrUrl ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={gcash.qrUrl} alt="GCash QR code" className="mx-auto mt-3 aspect-square w-full max-w-[280px] rounded object-contain" />
      ) : (
        <div className="mx-auto mt-3 flex aspect-square w-full max-w-[280px] items-center justify-center rounded bg-paper p-4 text-sm text-steel/60">
          QR code coming soon. Ask our staff for payment details.
        </div>
      )}
      {(gcash.name || gcash.number) && (
        <p className="mt-3 text-sm text-steel">
          {gcash.name}
          {gcash.number && <span className="block font-semibold">{gcash.number}</span>}
        </p>
      )}
    </div>
  );
}
