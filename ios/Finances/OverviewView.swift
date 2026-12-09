import Charts
import SwiftUI

struct OverviewView: View {
    @Environment(Store.self) private var store
    @State private var settings = false

    var body: some View {
        Screen(title: greeting, meta: meta) {
            if let s = store.summary {
                if s.coverage.statements == 0 {
                    Empty(symbol: "doc.badge.plus", title: "No statements have been read yet",
                          text: "Add statement PDFs on your computer's dashboard and every figure here will trace back to a line one of them prints.")
                } else {
                    Hero(summary: s, networth: store.networth, months: store.months)
                    TrustCard(coverage: s.coverage)
                    if !store.payments.isEmpty { PaymentsCard(rows: store.payments) }
                    LatestMonth(months: store.months)
                    if let n = store.networth, n.latest != nil { NetWorthCard(data: n) }
                    Stats(summary: s)
                    if !store.months.isEmpty { MonthlyCard(months: store.months) }
                    if !store.categories.isEmpty { CategoriesCard(rows: store.categories) }
                }
            } else if store.loading {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
            }
            Button {
                settings = true
            } label: {
                Label("This phone and your computer", systemImage: "gearshape")
                    .font(.label)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(Theme.ink3)

            Text("Read from your own statements, on your own computer. Read-only on this phone.")
                .font(.meta).foregroundStyle(Theme.ink3)
        }
        .sheet(isPresented: $settings) { SettingsSheet() }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case ..<5: "Good night"
        case ..<12: "Good morning"
        case ..<18: "Good afternoon"
        default: "Good evening"
        }
    }

    private var meta: String? {
        guard let s = store.summary, s.firstDate != nil else { return nil }
        return "\(Dates.day(s.firstDate)) – \(Dates.day(s.lastDate)) · \(s.monthsCovered) months · \(s.accounts.count) account\(s.accounts.count == 1 ? "" : "s")"
    }
}

// MARK: - Hero

/// The answer, on the one accent field: what is left over in a typical month.
/// With no income identified there is nothing to subtract from, so it leads
/// with the average month instead of inventing a surplus.
private struct Hero: View {
    let summary: Summary
    let networth: NetWorth?
    let months: [MonthRow]

    var body: some View {
        let surplus = summary.surplus
        let short = (surplus ?? 0) < 0
        let last = months.last(where: \.complete)

        VStack(alignment: .leading, spacing: 0) {
            Label(surplus == nil ? "Spent in an average month" : short ? "Short each month" : "Left over each month",
                  systemImage: "sparkles")
                .font(.fr(14, .semibold, relativeTo: .subheadline))

            Text(surplus == nil ? Money.whole(summary.monthlyAverage) : Money.signed(surplus))
                .font(.fr(64, .light, relativeTo: .largeTitle))
                .tracking(-2.5)
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.top, 14)

            if short {
                Text("Spending exceeds income")
                    .font(.fr(13, .semibold, relativeTo: .footnote))
                    .foregroundStyle(Color(red: 0.72, green: 0.31, blue: 0.12))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.white.opacity(0.92), in: Capsule())
                    .padding(.top, 10)
            }

            Text(sub(surplus, short))
                .font(.label)
                .foregroundStyle(.white.opacity(0.88))
                .padding(.top, 10)

            HStack(alignment: .top, spacing: 8) {
                Fact(symbol: "building.columns", value: networth?.latest.map { Money.whole($0.net) } ?? "—",
                     label: "Net worth")
                Fact(symbol: "banknote", value: last.map { Money.signed($0.net) } ?? "—",
                     label: last.map { "Kept in \(Dates.monthShort($0.month))" } ?? "Kept")
                Fact(symbol: "checkmark.shield",
                     value: "\(summary.coverage.reconciled)/\(summary.coverage.statements)", label: "Verified")
            }
            .glassStrip()
            .padding(.top, 20)
        }
        .accentCard()
        .accessibilityElement(children: .combine)
    }

    private func sub(_ surplus: Double?, _ short: Bool) -> String {
        guard let surplus else {
            return "Nothing in these statements was identified as income, so there is nothing to subtract spending from."
        }
        if short {
            return "\(Money.whole(abs(surplus))) a month, drawn from savings, credit, or income these statements do not show."
        }
        return "Held back after \(Money.whole(summary.monthlyAverage)) of spending in a typical month."
    }

    private struct Fact: View {
        let symbol: String
        let value: String
        let label: String
        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.accentDeep)
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.92), in: Circle())
                Text(value)
                    .font(.fr(19, .semibold, relativeTo: .title3))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 10)
                Text(label).font(.meta).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Trust

/// The reconciliation verdict. "Nothing was checked" and "the numbers
/// disagree" are different answers and are shown differently.
private struct TrustCard: View {
    let coverage: Coverage

    var body: some View {
        let tone: Color = coverage.trusted ? Theme.good : coverage.mismatched > 0 ? Theme.critical : Theme.warning
        let symbol = coverage.trusted ? "checkmark.circle" : coverage.mismatched > 0 ? "exclamationmark.circle" : "questionmark.circle"

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 18))
                    .foregroundStyle(tone)
                    .frame(width: 40, height: 40)
                    .background(tone.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(coverage.trusted
                         ? "All \(coverage.statements) statements reconcile against their own printed totals."
                         : "\(coverage.reconciled) of \(coverage.statements) statements reconcile against their own printed totals.")
                        .font(.fr(20, .regular, relativeTo: .title3))
                        .foregroundStyle(Theme.ink)
                    Text(coverage.trusted
                         ? "Every figure here traces to a statement line. Nothing is estimated, inferred or filled in."
                         : "Where a statement could not be squared against its own totals, treat the numbers it contributes as unconfirmed.")
                        .font(.label).foregroundStyle(Theme.ink2)
                }
            }
            HStack(spacing: 8) {
                Tally(label: "Reconciled", value: coverage.reconciled)
                Tally(label: "Mismatched", value: coverage.mismatched)
                Tally(label: "Unchecked", value: coverage.unchecked)
            }
            if !coverage.gaps.isEmpty {
                Text("\(coverage.gaps.count) gap\(coverage.gaps.count == 1 ? "" : "s") in the statement history: those months are missing, so totals are computed on incomplete data.")
                    .font(.meta).foregroundStyle(Theme.ink3)
            }
        }
        .card()
    }

    private struct Tally: View {
        let label: String
        let value: Int
        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.meta).foregroundStyle(Theme.ink3).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(value)").font(.fr(28, .light, relativeTo: .title)).monospacedDigit().foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.inset, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Card payments

private struct PaymentsCard: View {
    let rows: [Payments.Due]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHead(symbol: "calendar.badge.clock", title: "Card payments")
            ForEach(rows) { p in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(p.issuer) ····\(p.last4)").font(.fr(16, .medium)).foregroundStyle(Theme.ink)
                        Text("Due \(Dates.day(p.due)) · minimum \(Money.cents(p.minimum))")
                            .font(.meta).foregroundStyle(Theme.ink3)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(Money.cents(p.balance)).font(.fr(16, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                        Pill(text: p.state == "paid" ? "Paid" : p.daysLeft < 0 ? "Overdue" : "Due in \(p.daysLeft) days",
                             tone: p.state == "paid" ? .good : p.daysLeft < 0 ? .critical : .warning)
                    }
                }
            }
        }
        .card()
    }
}

// MARK: - Latest month

private struct LatestMonth: View {
    let months: [MonthRow]
    var body: some View {
        let done = months.filter(\.complete)
        if done.count >= 2, let last = done.last {
            let prev = done[done.count - 2]
            VStack(alignment: .leading, spacing: 12) {
                Text("\(Dates.month(last.month)), the latest full month")
                    .font(.fr(20, .regular, relativeTo: .title3)).foregroundStyle(Theme.ink)
                    .padding(.top, 4)
                MonthStat(label: "Spent", value: last.spend, previous: prev.spend, goodWhenUp: false,
                          trend: done.map(\.spend), color: Theme.series2)
                MonthStat(label: "Came in", value: last.income, previous: prev.income, goodWhenUp: true,
                          trend: done.map(\.income), color: Theme.series3)
                MonthStat(label: "Kept", value: last.net, previous: prev.net, goodWhenUp: true,
                          trend: done.map(\.net), color: Theme.series1)
            }
        }
    }

    private struct MonthStat: View {
        let label: String
        let value: Double
        let previous: Double
        let goodWhenUp: Bool
        let trend: [Double]
        let color: Color

        var body: some View {
            let delta = previous == 0 ? 0 : (value - previous) / abs(previous) * 100
            let flat = abs(delta) < 0.05
            let good = (delta > 0) == goodWhenUp
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(label).font(.label).foregroundStyle(Theme.ink3)
                    Text(Money.whole(value)).font(.fr(34, .light, relativeTo: .title)).tracking(-0.7)
                        .monospacedDigit().foregroundStyle(Theme.ink)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 8) {
                    Pill(text: String(format: "%.1f%%", abs(delta)),
                         symbol: flat ? nil : delta > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill",
                         tone: flat ? .neutral : good ? .good : .critical)
                    Chart(Array(trend.enumerated()), id: \.offset) { i, v in
                        LineMark(x: .value("Month", i), y: .value(label, v))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(color)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(width: 110, height: 34)
                    .accessibilityHidden(true)
                }
            }
            .card()
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Net worth

private struct NetWorthCard: View {
    let data: NetWorth
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHead(symbol: "building.columns", title: "Net worth")
            if let latest = data.latest {
                Text(Money.whole(latest.net)).font(.fr(34, .light, relativeTo: .title)).tracking(-0.7)
                    .monospacedDigit().foregroundStyle(Theme.ink)
                if let first = data.months.first, data.months.count > 1 {
                    Text("\(Money.signed(latest.net - first.net)) since \(Dates.month(first.month)). From the balance each statement closed on; cards count against it.")
                        .font(.meta).foregroundStyle(Theme.ink3)
                }
            }
            if data.months.count > 1 {
                Chart(data.months) { m in
                    AreaMark(x: .value("Month", Dates.monthDate(m.month)), y: .value("Net worth", m.net))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(LinearGradient(colors: [Theme.series1.opacity(0.22), Theme.series1.opacity(0.02)],
                                                        startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Month", Dates.monthDate(m.month)), y: .value("Net worth", m.net))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(Theme.series1)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in
                        AxisGridLine().foregroundStyle(Theme.hairline)
                        AxisValueLabel { if let d = v.as(Double.self) { Text(compact(d)).font(.fr(11)) } }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month, count: 3)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated)).font(.fr(11))
                    }
                }
                .frame(height: 150)
            }
            ForEach(data.accounts) { a in
                Divider().overlay(Theme.hairline)
                HStack {
                    Text("\(a.issuer) ····\(a.last4)").font(.fr(15, .medium)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(Money.cents(a.kind == "card" ? -a.balance : a.balance))
                        .font(.fr(15, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                }
            }
        }
        .card()
    }
}

func compact(_ v: Double) -> String {
    let a = abs(v)
    let sign = v < 0 ? "−" : ""
    let sym = Money.whole(0).filter { !$0.isNumber && $0 != "." && $0 != "," }
    if a >= 1_000_000 { return "\(sign)\(sym)\(String(format: "%.1f", a / 1_000_000))M" }
    if a >= 1_000 { return "\(sign)\(sym)\(String(format: a >= 10_000 ? "%.0f" : "%.1f", a / 1_000))k" }
    return "\(sign)\(sym)\(Int(a.rounded()))"
}

// MARK: - Headline stats

private struct Stats: View {
    let summary: Summary
    var body: some View {
        let grid = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        LazyVGrid(columns: grid, spacing: 12) {
            StatCard(symbol: "bag", label: "Average month", value: Money.whole(summary.monthlyAverage),
                     sub: "Across \(summary.completeMonths.count) complete month\(summary.completeMonths.count == 1 ? "" : "s").")
            StatCard(symbol: "hand.raised", label: "Income a month",
                     value: summary.incomeAverage.map { Money.whole($0) } ?? "Unknown",
                     sub: summary.incomeAverage == nil ? "No deposits look like pay." : "Deposits that repeat at a steady size.")
            StatCard(symbol: "house", label: "Essentials", value: Money.whole(summary.essentialMonthly),
                     sub: summary.monthlyAverage > 0
                        ? "\(Int((summary.essentialMonthly / summary.monthlyAverage * 100).rounded()))% of the average month."
                        : "Housing, bills, groceries, health.")
            StatCard(symbol: "repeat", label: "Committed", value: Money.whole(summary.committedMonthly),
                     sub: "\(summary.subscriptionCount) charge\(summary.subscriptionCount == 1 ? "" : "s") on a schedule.")
        }
    }
}

struct StatCard: View {
    let symbol: String
    let label: String
    let value: String
    let sub: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Tile(symbol: symbol)
            Text(label).font(.label).foregroundStyle(Theme.ink3).padding(.top, 12).lineLimit(1).minimumScaleFactor(0.8)
            Text(value).font(.fr(30, .light, relativeTo: .title)).tracking(-0.6).monospacedDigit()
                .foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 4)
            Text(sub).font(.meta).foregroundStyle(Theme.ink3).padding(.top, 6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card(padding: 16)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Months and categories

private struct MonthlyCard: View {
    let months: [MonthRow]
    var body: some View {
        let shown = Array(months.suffix(12))
        let hasIncome = shown.contains { $0.income > 0 }
        VStack(alignment: .leading, spacing: 12) {
            CardHead(symbol: "chart.bar", title: hasIncome ? "Spending and income by month" : "Spending by month")
            Chart {
                ForEach(shown) { m in
                    BarMark(x: .value("Month", Dates.monthShort(m.month)), y: .value("Amount", m.spend), width: .ratio(0.7))
                        .foregroundStyle(by: .value("Kind", "Spending"))
                        .position(by: .value("Kind", "Spending"))
                        .cornerRadius(3)
                        .opacity(m.complete ? 1 : 0.4)
                    if hasIncome {
                        BarMark(x: .value("Month", Dates.monthShort(m.month)), y: .value("Amount", m.income), width: .ratio(0.7))
                            .foregroundStyle(by: .value("Kind", "Income"))
                            .position(by: .value("Kind", "Income"))
                            .cornerRadius(3)
                            .opacity(m.complete ? 1 : 0.4)
                    }
                }
            }
            .chartForegroundStyleScale(["Spending": Theme.series1, "Income": Theme.series3])
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine().foregroundStyle(Theme.hairline)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(compact(d)).font(.fr(11)) } }
                }
            }
            .chartXAxis { AxisMarks { _ in AxisValueLabel().font(.fr(10)) } }
            .chartLegend(position: .top, alignment: .leading)
            .frame(height: 190)
            if shown.contains(where: { !$0.complete }) {
                Text("Faded months are only partly covered by the statements.").font(.meta).foregroundStyle(Theme.ink3)
            }
        }
        .card()
    }
}

private struct CategoriesCard: View {
    let rows: [CategoryRow]
    var body: some View {
        let shown = Array(rows.prefix(8))
        let top = shown.map(\.total).max() ?? 1
        VStack(alignment: .leading, spacing: 14) {
            CardHead(symbol: "chart.pie", title: "Where the money went")
            ForEach(shown) { c in
                VStack(spacing: 6) {
                    HStack {
                        Text(c.category).font(.fr(15, .medium)).foregroundStyle(Theme.ink)
                        Spacer()
                        Text(Money.whole(c.total)).font(.fr(15, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                        Text("\(Int(c.share.rounded()))%").font(.meta).monospacedDigit().foregroundStyle(Theme.ink3)
                            .frame(width: 36, alignment: .trailing)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.inset)
                            Capsule().fill(Theme.series1).frame(width: max(6, g.size.width * c.total / max(top, 1)))
                        }
                    }
                    .frame(height: 8)
                }
                .accessibilityElement(children: .combine)
            }
            if rows.count > shown.count {
                Text("\(rows.count - shown.count) smaller categories not shown.").font(.meta).foregroundStyle(Theme.ink3)
            }
        }
        .card()
    }
}

// MARK: - Shared

struct CardHead: View {
    let symbol: String
    let title: String
    var body: some View {
        HStack(spacing: 12) {
            Tile(symbol: symbol)
            Text(title).font(.title).foregroundStyle(Theme.ink)
        }
    }
}

struct Empty: View {
    let symbol: String
    let title: String
    let text: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 28, weight: .light)).foregroundStyle(Theme.ink3)
            Text(title).font(.title).foregroundStyle(Theme.ink)
            Text(text).font(.label).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .card()
    }
}

struct SettingsSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHead(symbol: "desktopcomputer", title: "Your computer")
                        Text(store.connection?.address ?? "—").font(.fr(17, .medium)).monospacedDigit().foregroundStyle(Theme.ink)
                        Text("This phone reads from it over your home Wi-Fi and cannot change anything. Away from home, the app shows what it last loaded until it is closed.")
                            .font(.label).foregroundStyle(Theme.ink2)
                    }
                    .card()
                    VStack(alignment: .leading, spacing: 10) {
                        CardHead(symbol: "key", title: "The key")
                        Text("Kept in this phone's Keychain. To sign out every phone at once, turn the phone view off on the computer.")
                            .font(.label).foregroundStyle(Theme.ink2)
                        Button("Forget this computer", role: .destructive) {
                            store.disconnect()
                            dismiss()
                        }
                        .font(.fr(16, .semibold))
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                    }
                    .card()
                }
                .padding(16)
            }
            .background(Mist())
            .navigationTitle("Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
