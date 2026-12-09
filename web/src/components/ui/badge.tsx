import { cva, type VariantProps } from "class-variance-authority"
import * as React from "react"

import { cn } from "@/lib/utils"

/**
 * Status variants map to the reserved status palette, never to a series colour.
 * They always ship with a label (and usually an icon) beside them, because on
 * the light surface `warning` and `serious` sit below 3:1 — colour alone is
 * never allowed to carry the meaning.
 */
const badgeVariants = cva(
  "inline-flex items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-xs font-medium whitespace-nowrap [&_svg]:size-3",
  {
    variants: {
      variant: {
        neutral:
          "border-transparent bg-[var(--color-plane)] text-[var(--color-ink-secondary)]",
        good: "border-transparent bg-[var(--color-good)]/12 text-[var(--color-success-text)]",
        warning:
          "border-transparent bg-[var(--color-warning)]/20 text-[var(--color-ink)]",
        serious:
          "border-transparent bg-[var(--color-serious)]/15 text-[var(--color-ink)]",
        critical:
          "border-transparent bg-[var(--color-critical)]/10 text-[var(--color-critical)]",
        outline: "border-[var(--color-hairline)] text-[var(--color-ink-secondary)]",
      },
    },
    defaultVariants: { variant: "neutral" },
  },
)

export interface BadgeProps
  extends React.HTMLAttributes<HTMLSpanElement>,
    VariantProps<typeof badgeVariants> {}

export function Badge({ className, variant, ...props }: BadgeProps) {
  return <span className={cn(badgeVariants({ variant }), className)} {...props} />
}

export { badgeVariants }
