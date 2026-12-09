import type * as React from "react"

import { Hint } from "@/components/ui/misc"
import { Skeleton } from "@/components/ui/misc"
import { cn } from "@/lib/utils"

/**
 * A single headline number.
 *
 * Sometimes the right chart is not a chart. A monthly average is one value with
 * no shape to show, and a bar of length one communicates nothing that the digits
 * do not. The value stays in ink, never in a series colour — colour beside text
 * carries identity, it does not carry the number.
 */
export function Stat({
  label,
  value,
  hint,
  sub,
  loading,
  emphasis = false,
  className,
  icon: Icon,
}: {
  label: string
  value: React.ReactNode
  hint?: React.ReactNode
  sub?: React.ReactNode
  loading?: boolean
  emphasis?: boolean
  className?: string
  /** An outline icon for the dark tile beside the label. */
  icon?: React.ElementType
}) {
  return (
    <div
      className={cn(
        "card p-5",
        className,
      )}
    >
      <div className="flex items-center gap-2.5">
        {Icon && (
          <span className="tile" aria-hidden>
            <Icon className="size-5" strokeWidth={1.6} />
          </span>
        )}
        <p className="text-sm font-medium text-[var(--color-ink-muted)]">{label}</p>
        {hint && (
          <Hint label={hint}>
            <button
              type="button"
              aria-label={`About ${label}`}
              className="grid size-4 place-items-center rounded-full bg-[var(--color-plane)] text-[10px] leading-none text-[var(--color-ink-muted)]"
            >
              ?
            </button>
          </Hint>
        )}
      </div>

      {loading ? (
        <Skeleton className="mt-4 h-9 w-28" />
      ) : (
        <p
          className={cn(
            "tnum mt-3 leading-none tracking-[-0.02em]",
            emphasis ? "text-[2.5rem] font-light" : "text-[2.25rem] font-light",
          )}
        >
          {value}
        </p>
      )}

      {sub && !loading && (
        <p className="mt-2 text-xs text-[var(--color-ink-muted)]">{sub}</p>
      )}
    </div>
  )
}
