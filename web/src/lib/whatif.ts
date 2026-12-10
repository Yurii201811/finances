/**
 * The arithmetic behind the What if page. Pure functions, no state and no
 * requests: each takes the numbers on the form and returns the answer.
 *
 * These are projections, so they use floats and whole months. They are for
 * seeing the size of a choice, not for a statement: nothing here is added to
 * a total anywhere else in the app.
 */

/** A yearly percentage as the monthly rate that compounds to it. */
function monthlyRate(yearlyPct: number): number {
  return Math.pow(1 + yearlyPct / 100, 1 / 12) - 1
}

export interface SavingsInput {
  income: number
  spend: number
  saved: number
  /** Yearly return on what is saved, in percent. */
  returnPct: number
  /** Extra put aside each month in the second line. */
  extra: number
}

export interface SavingsProjection {
  /** Balance at the end of each month, index 0 is today. 61 points. */
  now: number[]
  more: number[]
  /** What comes in minus what goes out, each month. */
  flow: number
  /** The first month savings hit zero if nothing changes; null if they never do. */
  runsOut: number | null
}

function run(saved: number, flow: number, r: number, months: number) {
  const out = [Math.max(0, saved)]
  let bal = out[0]
  let runsOut: number | null = null
  for (let m = 1; m <= months; m++) {
    bal = bal * (1 + r) + flow
    if (bal <= 0) {
      bal = 0
      if (runsOut === null && flow < 0) runsOut = m
    }
    out.push(bal)
  }
  return { out, runsOut }
}

/** Five years of savings if nothing changes, and if a little more is kept. */
export function projectSavings(i: SavingsInput): SavingsProjection {
  const r = monthlyRate(i.returnPct)
  const flow = i.income - i.spend
  const a = run(i.saved, flow, r, 60)
  const b = run(i.saved, flow + Math.max(0, i.extra), r, 60)
  return { now: a.out, more: b.out, flow, runsOut: a.runsOut }
}

export interface EmergencyInput {
  saved: number
  /** Spending that is hard to stop, a month. */
  essential: number
  targetMonths: number
  /** What is put aside each month. */
  saving: number
}

export interface EmergencyResult {
  /** How many months the savings cover today; null when essentials are 0. */
  covered: number | null
  target: number
  gap: number
  /** Months until the target at this saving rate; 0 when there, null when never. */
  monthsToTarget: number | null
}

export function emergencyFund(i: EmergencyInput): EmergencyResult {
  const target = Math.max(0, i.essential) * Math.max(0, i.targetMonths)
  const gap = Math.max(0, target - i.saved)
  return {
    covered: i.essential > 0 ? Math.max(0, i.saved) / i.essential : null,
    target,
    gap,
    monthsToTarget: gap === 0 ? 0 : i.saving > 0 ? Math.ceil(gap / i.saving) : null,
  }
}

export interface FeeInput {
  amount: number
  monthly: number
  /** Yearly fee, in percent of the balance. */
  feePct: number
  returnPct: number
  years: number
}

export interface FeeResult {
  without: number
  with: number
  lost: number
  /** Share of the fee-free end value the fee took, 0 to 1. */
  lostShare: number
  paidIn: number
}

/** What a yearly percentage fee takes out of an investment over time. */
export function feeShock(i: FeeInput): FeeResult {
  const months = Math.round(Math.max(0, Math.min(i.years, 80)) * 12)
  const grow = (yearlyPct: number) => {
    const r = monthlyRate(yearlyPct)
    let bal = Math.max(0, i.amount)
    for (let m = 0; m < months; m++) bal = bal * (1 + r) + Math.max(0, i.monthly)
    return bal
  }
  const without = grow(i.returnPct)
  const withFee = grow(i.returnPct - i.feePct)
  const lost = Math.max(0, without - withFee)
  return {
    without,
    with: withFee,
    lost,
    lostShare: without > 0 ? lost / without : 0,
    paidIn: Math.max(0, i.amount) + Math.max(0, i.monthly) * months,
  }
}

export interface DebtInput {
  balance: number
  /** Yearly rate, in percent. */
  apr: number
  payment: number
  /** Added to the payment in the second plan. */
  extra: number
}

export interface DebtPlan {
  /** Months until it is gone; null when the payment never covers the interest. */
  months: number | null
  interest: number
  /** Balance at the end of each month, index 0 is today. */
  balances: number[]
}

function payOff(balance: number, apr: number, payment: number): DebtPlan {
  const r = apr / 100 / 12
  const balances = [Math.max(0, balance)]
  let bal = balances[0]
  let interest = 0
  // A payment that does not beat the first month's interest never ends.
  if (bal > 0 && payment <= bal * r) return { months: null, interest: 0, balances }
  let months = 0
  while (bal > 0.005 && months < 1200) {
    const charge = bal * r
    interest += charge
    bal = Math.max(0, bal + charge - payment)
    balances.push(bal)
    months++
  }
  return { months, interest, balances }
}

/** A card at a fixed payment, and the same card with a little more each month. */
export function debtPayoff(i: DebtInput): { base: DebtPlan; faster: DebtPlan } {
  return {
    base: payOff(i.balance, i.apr, i.payment),
    faster: payOff(i.balance, i.apr, i.payment + Math.max(0, i.extra)),
  }
}

/** "14 months" / "2 years 3 months". */
export function span(months: number): string {
  const y = Math.floor(months / 12)
  const m = months % 12
  const ys = y ? `${y} year${y === 1 ? "" : "s"}` : ""
  const ms = m || !y ? `${m} month${m === 1 ? "" : "s"}` : ""
  return [ys, ms].filter(Boolean).join(" ")
}
