import { CreditCard, LifeBuoy, Percent, RotateCcw, TrendingUp } from "lucide-react"
import * as React from "react"

import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/misc"
import { useApi } from "@/hooks/useApi"
import { api } from "@/lib/api"
import { getCurrency, money, moneyCompact, percent } from "@/lib/format"
import type { Statement, Summary } from "@/lib/types"
import { cn } from "@/lib/utils"
import { debtPayoff, emergencyFund, feeShock, projectSavings, span } from "@/lib/whatif"

/**
 * Four small calculators, each starting from what the statements already say.
 *
 * A blank calculator asks the reader for numbers they do not know: their
 * average month, their essential spending, the rate on their card. Those are
 * exactly the numbers this app has measured, so every field arrives filled in
 * and says where its value came from. Changing a field changes only this page:
 * nothing typed here is saved or added to any total.
 */

const TOOLS = [
  { id: "nothing", label: "If nothing changes", icon: TrendingUp },
  { id: "cushion", label: "Emergency fund", icon: LifeBuoy },
  { id: "debt", label: "Card payoff", icon: CreditCard },
  { id: "fee", label: "Fee shock", icon: Percent },
] as const

type ToolId = (typeof TOOLS)[number]["id"]

export function WhatIf({ summary }: { summary: Summary | null }) {
  const [tool, setTool] = React.useState<ToolId>("nothing")
  const networth = useApi(() => api.networth(), [])
  const statements = useApi(() => api.statements(), [])
  const payments = useApi(() => api.payments(), [])

  // What the statements show, used as each form's starting point.
  const accounts = networth.data?.accounts ?? []
  const owned = accounts.filter((a) => a.kind !== "card").reduce((n, a) => n + a.balance, 0)
  const cash = accounts.filter((a) => a.kind === "bank").reduce((n, a) => n + a.balance, 0)
  const known = {
    income: summary?.incomeAverage ?? 0,
    spend: summary?.monthlyAverage ?? 0,
    essential: summary?.essentialMonthly ?? 0,
    surplus: Math.max(0, summary?.surplus ?? 0),
    owned: Math.max(0, owned),
    cash: Math.max(0, cash),
  }
  const cards = latestCards(statements.data?.statements ?? []).map((s) => ({
    ...s,
    minimum:
      payments.data?.payments.find((p) => p.issuer === s.issuer && p.last4 === s.accountLast4)
        ?.minimum ?? null,
  }))

  return (
    <div className="space-y-4">
      <div
        role="tablist"
        aria-label="Calculator"
        className="no-scrollbar inline-flex max-w-full gap-1 overflow-x-auto rounded-full bg-[var(--color-surface)] p-1 shadow-[var(--shadow-pill)]"
      >
        {TOOLS.map(({ id, label, icon: Icon }) => (
          <button
            key={id}
            type="button"
            role="tab"
            aria-selected={tool === id}
            onClick={() => setTool(id)}
            className={cn(
              "flex h-10 items-center gap-2 rounded-full px-4 text-sm font-medium whitespace-nowrap transition-[background-color,color,transform] duration-200 active:scale-[0.97]",
              tool === id
                ? "bg-[var(--color-accent-soft)] font-semibold text-[var(--color-accent-text)]"
                : "text-[var(--color-ink-muted)] hover:text-[var(--color-ink)]",
            )}
          >
            <Icon className="size-4" strokeWidth={1.75} aria-hidden />
            {label}
          </button>
        ))}
      </div>

      {/* Keyed by what the statements say, so late-arriving data refills the form. */}
      {tool === "nothing" && <NothingChanges key={JSON.stringify(known)} known={known} />}
      {tool === "cushion" && <Cushion key={JSON.stringify(known)} known={known} />}
      {tool === "debt" && <CardPayoff key={cards.map((c) => c.sourceFile).join()} cards={cards} />}
      {tool === "fee" && <FeeShock key={known.owned} known={known} />}

      <p className="max-w-prose text-xs leading-relaxed text-[var(--color-ink-muted)]">
        These are projections from the numbers on the form, with a steady rate and whole months.
        They show the size of a choice; they are not advice and not a forecast. Nothing typed here
        is saved.
      </p>
    </div>
  )
}

interface Known {
  income: number
  spend: number
  essential: number
  surplus: number
  owned: number
  cash: number
}

/* ------------------------------------------------------------------ forms */

/** Form values as typed text, starting from `defaults`. */
function useForm<K extends string>(defaults: Record<K, number>) {
  const [edits, setEdits] = React.useState<Partial<Record<K, string>>>({})
  const text = (k: K) => edits[k] ?? String(Math.round(defaults[k] * 100) / 100)
  const num = (k: K) => {
    const n = Number(text(k).replace(/[,\s$€£%]/g, ""))
    return Number.isFinite(n) ? n : 0
  }
  return {
    text,
    num,
    set: (k: K, v: string) => setEdits((e) => ({ ...e, [k]: v })),
    reset: () => setEdits({}),
    edited: Object.keys(edits).length > 0,
  }
}

function Field({
  label,
  unit,
  note,
  value,
  onChange,
}: {
  label: string
  unit: string
  /** Where the starting value came from. */
  note?: string
  value: string
  onChange: (v: string) => void
}) {
  const id = React.useId()
  const bad = value.trim() !== "" && !Number.isFinite(Number(value.replace(/[,\s$€£%]/g, "")))
  return (
    <div className="grid gap-1.5">
      <label htmlFor={id} className="text-sm font-medium text-[var(--color-ink-secondary)]">
        {label}
      </label>
      <div className="relative">
        <Input
          id={id}
          inputMode="decimal"
          autoComplete="off"
          value={value}
          onChange={(e) => onChange(e.target.value)}
          aria-invalid={bad}
          aria-describedby={note || bad ? `${id}-note` : undefined}
          className="tnum h-12 rounded-2xl pr-16 text-base"
        />
        <span className="pointer-events-none absolute inset-y-0 right-4 grid place-items-center text-xs text-[var(--color-ink-muted)]">
          {unit}
        </span>
      </div>
      {(bad || note) && (
        <p
          id={`${id}-note`}
          className={cn(
            "text-xs",
            bad ? "text-[var(--color-critical)]" : "text-[var(--color-ink-muted)]",
          )}
        >
          {bad ? "Type a number, like 1200." : note}
        </p>
      )}
    </div>
  )
}

function Layout({
  title,
  onReset,
  edited,
  fields,
  children,
}: {
  title: string
  onReset: () => void
  edited: boolean
  fields: React.ReactNode
  children: React.ReactNode
}) {
  return (
    <div className="grid gap-4 xl:grid-cols-12">
      <section aria-label={`${title}: your numbers`} className="card p-6 xl:col-span-5">
        <div className="flex min-h-9 items-center justify-between gap-3">
          <h2 className="text-[1.0625rem] font-semibold tracking-[-0.01em]">Your numbers</h2>
          {edited && (
            <Button variant="ghost" size="sm" onClick={onReset}>
              <RotateCcw aria-hidden />
              Back to my statements
            </Button>
          )}
        </div>
        <div className="mt-4 grid gap-4 sm:grid-cols-2">{fields}</div>
      </section>
      <div className="grid content-start gap-4 xl:col-span-7">{children}</div>
    </div>
  )
}

/** The answer, on the accent field: one big figure and the sentence that reads it. */
function Answer({
  figure,
  children,
  facts,
}: {
  figure: string
  children: React.ReactNode
  facts: { label: string; value: string }[]
}) {
  return (
    <section aria-live="polite" className="card-accent relative isolate overflow-hidden p-6">
      <div
        aria-hidden
        className="pointer-events-none absolute inset-0 -z-10"
        style={{
          background:
            "radial-gradient(28rem 18rem at 100% 0%, rgba(255,255,255,0.16), transparent 62%), radial-gradient(24rem 16rem at 0% 100%, rgba(0,0,0,0.2), transparent 65%)",
        }}
      />
      <p className="tnum t-display text-[clamp(3rem,2rem+3vw,4.75rem)] leading-[0.95] tracking-[-0.04em]">
        {figure}
      </p>
      <p className="mt-3 max-w-[52ch] text-base leading-relaxed text-white/90 [&_b]:font-semibold [&_b]:text-white">
        {children}
      </p>
      <dl className="glass-clear mt-6 grid grid-cols-3 gap-2 rounded-[1.25rem] p-4">
        {facts.map((f) => (
          <div key={f.label} className="flex min-w-0 flex-col">
            <dt className="order-last mt-1 truncate text-xs text-white/85">{f.label}</dt>
            <dd className="tnum truncate text-xl leading-none font-semibold">{f.value}</dd>
          </div>
        ))}
      </dl>
    </section>
  )
}

/* ------------------------------------------------------ if nothing changes */

function NothingChanges({ known }: { known: Known }) {
  const f = useForm({
    income: known.income,
    spend: known.spend,
    saved: known.owned,
    ret: 0,
    extra: 100,
  })
  const extra = f.num("extra")
  const p = projectSavings({
    income: f.num("income"),
    spend: f.num("spend"),
    saved: f.num("saved"),
    returnPct: f.num("ret"),
    extra,
  })
  const cur = getCurrency()

  return (
    <Layout
      title="If nothing changes"
      edited={f.edited}
      onReset={f.reset}
      fields={
        <>
          <Field
            label="Comes in a month"
            unit={cur}
            note={known.income ? "Your identified income, averaged." : "No income identified in your statements."}
            value={f.text("income")}
            onChange={(v) => f.set("income", v)}
          />
          <Field
            label="Goes out a month"
            unit={cur}
            note="Your average complete month."
            value={f.text("spend")}
            onChange={(v) => f.set("spend", v)}
          />
          <Field
            label="Saved today"
            unit={cur}
            note="Bank and investment balances on your latest statements."
            value={f.text("saved")}
            onChange={(v) => f.set("saved", v)}
          />
          <Field
            label="Yearly return"
            unit="%"
            note="0 keeps it to what you put aside."
            value={f.text("ret")}
            onChange={(v) => f.set("ret", v)}
          />
          <Field
            label="Saving more, a month"
            unit={cur}
            note="The second line on the chart."
            value={f.text("extra")}
            onChange={(v) => f.set("extra", v)}
          />
        </>
      }
    >
      <Answer
        figure={money(p.now[60])}
        facts={[
          { label: "In 1 year", value: money(p.now[12]) },
          { label: "In 3 years", value: money(p.now[36]) },
          { label: `With ${money(extra)} more`, value: money(p.more[60]) },
        ]}
      >
        <b>in 5 years</b> if nothing changes.{" "}
        {p.runsOut !== null ? (
          <>
            You spend {money(-p.flow)} more than comes in each month, so your savings run out in{" "}
            <b>{span(p.runsOut)}</b>.
          </>
        ) : (
          <>
            Keeping {money(extra)} more a month makes it <b>{money(p.more[60])}</b>.
          </>
        )}
      </Answer>
      <LineChart
        title="Savings over 5 years"
        series={[
          { name: "If nothing changes", values: p.now, color: "var(--color-baseline)" },
          { name: `Saving ${money(extra)} more`, values: p.more, color: "var(--color-accent)" },
        ]}
        ticks={[
          [0, "Today"],
          [12, "Year 1"],
          [36, "Year 3"],
          [60, "Year 5"],
        ]}
      />
    </Layout>
  )
}

/* --------------------------------------------------------- emergency fund */

function Cushion({ known }: { known: Known }) {
  const f = useForm({
    saved: known.cash,
    essential: known.essential,
    months: 6,
    saving: known.surplus,
  })
  const r = emergencyFund({
    saved: f.num("saved"),
    essential: f.num("essential"),
    targetMonths: f.num("months"),
    saving: f.num("saving"),
  })
  const cur = getCurrency()
  const covered = r.covered === null ? "—" : r.covered.toFixed(1)
  const share = r.target > 0 ? Math.min(1, f.num("saved") / r.target) : 0

  return (
    <Layout
      title="Emergency fund"
      edited={f.edited}
      onReset={f.reset}
      fields={
        <>
          <Field
            label="Cash you could reach"
            unit={cur}
            note="Bank balances on your latest statements."
            value={f.text("saved")}
            onChange={(v) => f.set("saved", v)}
          />
          <Field
            label="Essentials a month"
            unit={cur}
            note="Housing, bills, groceries, transport, health: your average."
            value={f.text("essential")}
            onChange={(v) => f.set("essential", v)}
          />
          <Field
            label="Months to cover"
            unit="months"
            note="Three to six is the usual range."
            value={f.text("months")}
            onChange={(v) => f.set("months", v)}
          />
          <Field
            label="Put aside a month"
            unit={cur}
            note="What your statements show left over."
            value={f.text("saving")}
            onChange={(v) => f.set("saving", v)}
          />
        </>
      }
    >
      <Answer
        figure={`${covered} months`}
        facts={[
          { label: "Target", value: money(r.target) },
          { label: "Still to save", value: money(r.gap) },
          {
            label: "Time to get there",
            value: r.monthsToTarget === null ? "Never" : r.monthsToTarget === 0 ? "Done" : span(r.monthsToTarget),
          },
        ]}
      >
        of essentials are covered by the cash you have.{" "}
        {r.gap === 0 ? (
          <>
            That is past your target of <b>{f.num("months")} months</b>.
          </>
        ) : r.monthsToTarget === null ? (
          <>
            You are <b>{money(r.gap)}</b> short of {f.num("months")} months, and nothing is being put aside.
          </>
        ) : (
          <>
            You are <b>{money(r.gap)}</b> short of {f.num("months")} months; at {money(f.num("saving"))} a
            month you get there in <b>{span(r.monthsToTarget)}</b>.
          </>
        )}
      </Answer>
      <section className="card p-6">
        <div className="flex items-baseline justify-between gap-3">
          <h2 className="text-[1.0625rem] font-semibold tracking-[-0.01em]">How full it is</h2>
          <p className="tnum text-sm text-[var(--color-ink-muted)]">
            {money(f.num("saved"))} of {money(r.target)}
          </p>
        </div>
        <div
          role="img"
          aria-label={`${percent(share * 100, 0)} of the target`}
          className="mt-4 h-4 overflow-hidden rounded-full bg-[var(--color-plane)]"
        >
          <div
            className="h-full rounded-full bg-[var(--color-accent)] transition-[width] duration-700 ease-[var(--ease-out)]"
            style={{ width: `${share * 100}%` }}
          />
        </div>
        <p className="tnum mt-2 text-xs text-[var(--color-ink-muted)]">
          {percent(share * 100, 0)} of {f.num("months")} months of essentials.
        </p>
      </section>
    </Layout>
  )
}

/* ------------------------------------------------------------ card payoff */

interface CardDebt extends Statement {
  minimum: number | null
}

/** The newest statement of each card that still carries a balance. */
function latestCards(statements: Statement[]): Statement[] {
  const newest = new Map<string, Statement>()
  for (const s of statements) {
    const isCard = s.accountType === "card" || s.creditLimit !== null || s.purchaseApr !== null
    if (!isCard || !s.periodEnd) continue
    const key = `${s.issuer}/${s.accountLast4}`
    const had = newest.get(key)
    if (!had || (had.periodEnd ?? "") < s.periodEnd) newest.set(key, s)
  }
  return [...newest.values()].filter((s) => (s.newBalance ?? 0) > 0)
}

function CardPayoff({ cards }: { cards: CardDebt[] }) {
  const [picked, setPicked] = React.useState(0)
  const card = cards[picked] as CardDebt | undefined
  return <CardPayoffForm key={picked} card={card} cards={cards} picked={picked} onPick={setPicked} />
}

function CardPayoffForm({
  card,
  cards,
  picked,
  onPick,
}: {
  card: CardDebt | undefined
  cards: CardDebt[]
  picked: number
  onPick: (i: number) => void
}) {
  const balance = card?.newBalance ?? 0
  const f = useForm({
    balance,
    apr: card?.purchaseApr ?? 24,
    // A fixed payment: the statement's minimum falls as the balance does,
    // which is how a card takes decades. Start from 3% of the balance.
    payment: Math.max(card?.minimum ?? 0, Math.ceil((balance * 0.03) / 5) * 5, 25),
    extra: 50,
  })
  const extra = f.num("extra")
  const { base, faster } = debtPayoff({
    balance: f.num("balance"),
    apr: f.num("apr"),
    payment: f.num("payment"),
    extra,
  })
  const cur = getCurrency()
  const saved = base.months !== null && faster.months !== null ? base.interest - faster.interest : null

  return (
    <Layout
      title="Card payoff"
      edited={f.edited}
      onReset={f.reset}
      fields={
        <>
          {cards.length > 0 && (
            <div className="flex flex-wrap gap-2 sm:col-span-2" role="group" aria-label="Which card">
              {cards.map((c, i) => (
                <button
                  key={c.sourceFile}
                  type="button"
                  aria-pressed={i === picked}
                  onClick={() => onPick(i)}
                  className={cn(
                    "tnum h-9 rounded-full px-3.5 text-sm font-medium transition-colors",
                    i === picked
                      ? "bg-[var(--color-accent-soft)] text-[var(--color-accent-text)]"
                      : "bg-[var(--color-plane)] text-[var(--color-ink-secondary)] hover:text-[var(--color-ink)]",
                  )}
                >
                  {c.issuer} ···{c.accountLast4}
                </button>
              ))}
            </div>
          )}
          <Field
            label="Balance"
            unit={cur}
            note={card ? "The balance your latest statement closed on." : "No card with a balance in your statements."}
            value={f.text("balance")}
            onChange={(v) => f.set("balance", v)}
          />
          <Field
            label="Interest rate (APR)"
            unit="%"
            note={
              card?.purchaseApr != null
                ? "The purchase rate your statement prints."
                : "Your statement does not print a rate; 24% is typical."
            }
            value={f.text("apr")}
            onChange={(v) => f.set("apr", v)}
          />
          <Field
            label="Payment a month"
            unit={cur}
            note={
              card?.minimum != null
                ? `Kept fixed. Your statement's minimum is ${money(card.minimum, true)}.`
                : "Kept fixed, month after month."
            }
            value={f.text("payment")}
            onChange={(v) => f.set("payment", v)}
          />
          <Field
            label="Paying more, a month"
            unit={cur}
            note="The second line on the chart."
            value={f.text("extra")}
            onChange={(v) => f.set("extra", v)}
          />
        </>
      }
    >
      <Answer
        figure={base.months === null ? "Never" : span(base.months)}
        facts={[
          { label: "Interest paid", value: base.months === null ? "—" : money(base.interest) },
          {
            label: `With ${money(extra)} more`,
            value: faster.months === null ? "Never" : span(faster.months),
          },
          { label: "Interest saved", value: saved === null ? "—" : money(saved) },
        ]}
      >
        {base.months === null ? (
          <>
            At this payment the balance never goes down: the first month's interest is{" "}
            <b>{money((f.num("balance") * f.num("apr")) / 1200, true)}</b>, more than you pay.
          </>
        ) : f.num("balance") <= 0 ? (
          <>Nothing is owed.</>
        ) : (
          <>
            until it is gone, with <b>{money(base.interest)}</b> paid in interest.
            {saved !== null && faster.months !== null && extra > 0 && (
              <>
                {" "}
                Paying {money(extra)} more a month ends it{" "}
                <b>{span(base.months - faster.months)}</b> sooner.
              </>
            )}
          </>
        )}
      </Answer>
      {base.months !== null && base.months > 0 && (
        <LineChart
          title="Balance, month by month"
          series={[
            { name: "At this payment", values: base.balances, color: "var(--color-baseline)" },
            ...(faster.months !== null && extra > 0
              ? [
                  {
                    name: `Paying ${money(extra)} more`,
                    values: faster.balances,
                    color: "var(--color-accent)",
                  },
                ]
              : []),
          ]}
          ticks={[
            [0, "Today"],
            [base.months, span(base.months)],
          ]}
        />
      )}
    </Layout>
  )
}

/* -------------------------------------------------------------- fee shock */

function FeeShock({ known }: { known: Known }) {
  const f = useForm({ amount: known.owned, monthly: 0, fee: 1, ret: 6, years: 20 })
  const r = feeShock({
    amount: f.num("amount"),
    monthly: f.num("monthly"),
    feePct: f.num("fee"),
    returnPct: f.num("ret"),
    years: f.num("years"),
  })
  const cur = getCurrency()
  const top = Math.max(r.without, 1)
  const rows = [
    { label: "With no fee", value: r.without, color: "var(--color-baseline)" },
    { label: `With the ${f.num("fee")}% fee`, value: r.with, color: "var(--color-accent)" },
    { label: "Taken by the fee", value: r.lost, color: "var(--color-serious)" },
    { label: "What you put in", value: r.paidIn, color: "var(--color-ink-muted)" },
  ]

  return (
    <Layout
      title="Fee shock"
      edited={f.edited}
      onReset={f.reset}
      fields={
        <>
          <Field
            label="Invested today"
            unit={cur}
            note="Bank and investment balances on your latest statements."
            value={f.text("amount")}
            onChange={(v) => f.set("amount", v)}
          />
          <Field
            label="Added a month"
            unit={cur}
            value={f.text("monthly")}
            onChange={(v) => f.set("monthly", v)}
          />
          <Field
            label="Yearly fee"
            unit="%"
            note="Fund and adviser fees together."
            value={f.text("fee")}
            onChange={(v) => f.set("fee", v)}
          />
          <Field
            label="Yearly return before fees"
            unit="%"
            value={f.text("ret")}
            onChange={(v) => f.set("ret", v)}
          />
          <Field
            label="For how long"
            unit="years"
            note="Up to 80."
            value={f.text("years")}
            onChange={(v) => f.set("years", v)}
          />
        </>
      }
    >
      <Answer
        figure={money(r.lost)}
        facts={[
          { label: "With no fee", value: money(r.without) },
          { label: "With the fee", value: money(r.with) },
          { label: "You put in", value: money(r.paidIn) },
        ]}
      >
        is what a <b>{f.num("fee")}% yearly fee</b> takes over {f.num("years")} years:{" "}
        <b>{percent(r.lostShare * 100, 0)}</b> of what you would have had.
      </Answer>
      <section className="card p-6">
        <h2 className="text-[1.0625rem] font-semibold tracking-[-0.01em]">
          After {f.num("years")} years
        </h2>
        <ul className="mt-4 grid gap-3.5">
          {rows.map((row) => (
            <li key={row.label}>
              <div className="flex items-baseline justify-between gap-3 text-sm">
                <span className="text-[var(--color-ink-secondary)]">{row.label}</span>
                <span className="tnum font-medium">{money(row.value)}</span>
              </div>
              <div className="mt-1.5 h-2.5 overflow-hidden rounded-full bg-[var(--color-plane)]">
                <div
                  className="h-full rounded-full transition-[width] duration-700 ease-[var(--ease-out)]"
                  style={{ width: `${(row.value / top) * 100}%`, background: row.color }}
                />
              </div>
            </li>
          ))}
        </ul>
      </section>
    </Layout>
  )
}

/* ------------------------------------------------------------- line chart */

/**
 * Two lines at most, drawn by hand. The legend carries the end value of each
 * line in words, so nothing depends on telling the colours apart.
 */
function LineChart({
  title,
  series,
  ticks,
}: {
  title: string
  series: { name: string; values: number[]; color: string }[]
  ticks: [number, string][]
}) {
  const W = 640
  const H = 200
  const PAD = { l: 8, r: 8, t: 12, b: 26 }
  const n = Math.max(...series.map((s) => s.values.length), 2)
  const top = Math.max(...series.flatMap((s) => s.values), 1)
  const x = (i: number) => PAD.l + (i / (n - 1)) * (W - PAD.l - PAD.r)
  const y = (v: number) => PAD.t + (1 - v / top) * (H - PAD.t - PAD.b)
  const path = (vals: number[]) =>
    vals.map((v, i) => `${i ? "L" : "M"}${x(i).toFixed(1)},${y(v).toFixed(1)}`).join("")
  const summary = series
    .map((s) => `${s.name}: ${money(s.values[0])} to ${money(s.values[s.values.length - 1])}`)
    .join(". ")

  return (
    <section className="card p-6">
      <div className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
        <h2 className="text-[1.0625rem] font-semibold tracking-[-0.01em]">{title}</h2>
        <p className="tnum text-xs text-[var(--color-ink-muted)]">Top of chart: {moneyCompact(top)}</p>
      </div>
      <svg
        viewBox={`0 0 ${W} ${H}`}
        role="img"
        aria-label={`${title}. ${summary}.`}
        className="mt-3 block h-auto w-full overflow-visible"
      >
        {[0, 0.5, 1].map((g) => (
          <line
            key={g}
            x1={PAD.l}
            x2={W - PAD.r}
            y1={y(top * g)}
            y2={y(top * g)}
            stroke="var(--color-hairline)"
            strokeDasharray={g === 0 ? undefined : "3 5"}
          />
        ))}
        {series.map((s) => (
          <g key={s.name}>
            <path
              d={path(s.values)}
              fill="none"
              stroke={s.color}
              strokeWidth={3}
              strokeLinecap="round"
              strokeLinejoin="round"
            />
            <circle
              cx={x(s.values.length - 1)}
              cy={y(s.values[s.values.length - 1])}
              r={5}
              fill={s.color}
              stroke="var(--color-surface)"
              strokeWidth={2.5}
            />
          </g>
        ))}
        {ticks.map(([i, label], k) => (
          <text
            key={label}
            x={x(Math.min(i, n - 1))}
            y={H - 4}
            textAnchor={k === 0 ? "start" : k === ticks.length - 1 ? "end" : "middle"}
            fontSize={13}
            fill="var(--color-ink-muted)"
          >
            {label}
          </text>
        ))}
      </svg>
      <ul className="mt-3 flex flex-wrap gap-x-6 gap-y-2">
        {series.map((s) => (
          <li key={s.name} className="flex items-center gap-2 text-sm">
            <span aria-hidden className="size-2.5 rounded-full" style={{ background: s.color }} />
            <span className="text-[var(--color-ink-secondary)]">{s.name}</span>
            <span className="tnum font-semibold">{money(s.values[s.values.length - 1])}</span>
          </li>
        ))}
      </ul>
    </section>
  )
}
