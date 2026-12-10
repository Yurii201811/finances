import Foundation

/// The arithmetic behind the What if tab: the same functions as the web
/// dashboard's (web/src/lib/whatif.ts). Projections with a steady rate and
/// whole months; nothing here is added to a total anywhere else.
enum WhatIf {
    private static func monthlyRate(_ yearlyPct: Double) -> Double { pow(1 + yearlyPct / 100, 1.0 / 12) - 1 }

    struct Savings {
        let now: [Double]      // 61 points, index 0 is today
        let more: [Double]
        let flow: Double
        let runsOut: Int?
    }

    static func savings(income: Double, spend: Double, saved: Double, returnPct: Double, extra: Double) -> Savings {
        let r = monthlyRate(returnPct)
        func run(_ flow: Double) -> ([Double], Int?) {
            var bal = max(0, saved)
            var out = [bal]
            var runsOut: Int?
            for m in 1...60 {
                bal = bal * (1 + r) + flow
                if bal <= 0 {
                    bal = 0
                    if runsOut == nil && flow < 0 { runsOut = m }
                }
                out.append(bal)
            }
            return (out, runsOut)
        }
        let flow = income - spend
        let a = run(flow)
        let b = run(flow + max(0, extra))
        return Savings(now: a.0, more: b.0, flow: flow, runsOut: a.1)
    }

    struct Cushion {
        let covered: Double?
        let target: Double
        let gap: Double
        /// 0 when there, nil when never.
        let monthsToTarget: Int?
    }

    static func cushion(saved: Double, essential: Double, targetMonths: Double, saving: Double) -> Cushion {
        let target = max(0, essential) * max(0, targetMonths)
        let gap = max(0, target - saved)
        return Cushion(covered: essential > 0 ? max(0, saved) / essential : nil, target: target, gap: gap,
                       monthsToTarget: gap == 0 ? 0 : saving > 0 ? Int((gap / saving).rounded(.up)) : nil)
    }

    struct Plan {
        let months: Int?
        let interest: Double
        let balances: [Double]
    }

    static func payoff(balance: Double, apr: Double, payment: Double) -> Plan {
        let r = apr / 100 / 12
        var bal = max(0, balance)
        var balances = [bal]
        // A payment that does not beat the first month's interest never ends.
        if bal > 0 && payment <= bal * r { return Plan(months: nil, interest: 0, balances: balances) }
        var interest = 0.0
        var months = 0
        while bal > 0.005 && months < 1200 {
            let charge = bal * r
            interest += charge
            bal = max(0, bal + charge - payment)
            balances.append(bal)
            months += 1
        }
        return Plan(months: months, interest: interest, balances: balances)
    }

    struct Fee {
        let without: Double
        let with: Double
        let lost: Double
        let lostShare: Double
        let paidIn: Double
    }

    static func fee(amount: Double, monthly: Double, feePct: Double, returnPct: Double, years: Double) -> Fee {
        let months = Int((max(0, min(years, 80)) * 12).rounded())
        func grow(_ pct: Double) -> Double {
            let r = monthlyRate(pct)
            var bal = max(0, amount)
            for _ in 0..<months { bal = bal * (1 + r) + max(0, monthly) }
            return bal
        }
        let without = grow(returnPct)
        let with = grow(returnPct - feePct)
        let lost = max(0, without - with)
        return Fee(without: without, with: with, lost: lost, lostShare: without > 0 ? lost / without : 0,
                   paidIn: max(0, amount) + max(0, monthly) * Double(months))
    }

    /// "14 months" / "2 years 3 months".
    static func span(_ months: Int) -> String {
        let y = months / 12, m = months % 12
        let ys = y > 0 ? "\(y) year\(y == 1 ? "" : "s")" : ""
        let ms = (m > 0 || y == 0) ? "\(m) month\(m == 1 ? "" : "s")" : ""
        return [ys, ms].filter { !$0.isEmpty }.joined(separator: " ")
    }
}
