"use client";

import { useId, useRef } from "react";
import type { PaymentAccount } from "@/lib/settings";

/** The GCash QR code as a button that opens it full screen. Close, Esc and the phone's back gesture all close it. */
export function QrZoom({ src, name, number }: { src: string } & Pick<PaymentAccount, "name" | "number">) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();

  return (
    <>
      <button
        type="button"
        aria-haspopup="dialog"
        aria-label="Tap to enlarge the GCash QR code"
        onClick={() => dialog.current?.showModal()}
        className="mx-auto mt-3 block w-full max-w-[280px] cursor-zoom-in rounded text-[#0a4fb8] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-court"
      >
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={src} alt="" className="aspect-square w-full rounded object-contain" />
        <span className="mt-2 flex items-center justify-center gap-1.5 py-1 text-sm font-semibold">
          <svg viewBox="0 0 20 20" className="size-4" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
            <circle cx="8.5" cy="8.5" r="5.5" />
            <path d="M12.7 12.7 17 17M8.5 6.2v4.6M6.2 8.5h4.6" />
          </svg>
          Tap to enlarge
        </span>
      </button>

      <dialog
        ref={dialog}
        aria-labelledby={titleId}
        className="m-0 h-dvh max-h-none w-full max-w-none flex-col overscroll-contain bg-white p-4 text-steel open:flex"
      >
        <div className="flex shrink-0 items-center justify-between">
          <h1 id={titleId} className="font-display text-2xl font-semibold text-[#0a4fb8]">
            GCash
          </h1>
          <button type="button" onClick={() => dialog.current?.close()} className="btn-ghost min-h-11">
            Close
          </button>
        </div>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={src} alt="GCash QR code" className="-mx-3 my-3 min-h-0 w-[calc(100%+1.5rem)] max-w-none flex-1 object-contain" />
        {(name || number) && (
          <p className="shrink-0 pb-4 text-center">
            {name}
            {number && <span className="block text-xl font-semibold">{number}</span>}
          </p>
        )}
      </dialog>
    </>
  );
}
