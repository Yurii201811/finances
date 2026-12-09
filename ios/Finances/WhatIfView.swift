import Charts
import SwiftUI

/// Four small calculators, each starting from what the statements already say.
/// Changing a number changes only this screen: nothing typed here is saved.
struct WhatIfView: View {
    @Environment(Store.self) private var store
    @State private var tool = Tool.nothing

    enum Tool: String, CaseIterable, Identifiable {
        case nothing = "If nothing changes", cushion = "Emergency fund", debt = "Card payoff", fee = "Fee shock"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .nothing: "chart.line.uptrend.xyaxis"
            case .cushion: "lifepreserver"
            case .debt: "creditcard"
            case .fee: "percent"
            }
        }
    }

    var body: some View {
        Screen(title: "What if") {
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(Tool.allCases) { t in
                        Button {
                            withAnimation(.snappy(duration: 0.25)) { tool = t }
                        } label: {
                            Label(t.rawValue, systemImage: t.symbol)
                                .font(.fr(14, tool == t ? .semibold : .medium, relativeTo: .subheadline))
                                .padding(.horizontal, 14)
                                .frame(height: 40)
                                .foregroundStyle(tool == t ? Theme.accentText : Theme.ink3)
                                .background(tool == t ? Theme.accentSoft : .clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(tool == t ? .isSelected : [])
                    }
                }
                .padding(4)
                .background(Theme.card, in: Capsule())
                .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()

            let known = Known(store: store)
            switch tool {
            case .nothing: NothingChanges(known: known).id(known)
            case .cushion: CushionTool(known: known).id(known)
            case .debt: PayoffTool(cards: known.cards).id(known)
            case .fee: FeeTool(known: known).id(known)
            }

            Text("Projections from the numbers above, with a steady rate and whole months. They show the size of a choice; they are not advice and not a forecast.")
                .font(.meta).foregroundStyle(Theme.ink3)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// What the statements show, used as each form's starting point.
private struct Known: Hashable {
    struct Card: Hashable {
        let name: String
        let balance: Double
        let apr: Double?
        let minimum: Double?
    }
    var income = 0.0, spend = 0.0, essential = 0.0, surplus = 0.0, owned = 0.0, cash = 0.0
    var cards: [Card] = []

    @MainActor
    init(store: Store) {
        if let s = store.summary {
            income = s.incomeAverage ?? 0
            spend = s.monthlyAverage
            essential = s.essentialMonthly
            surplus = max(0, s.surplus ?? 0)
        }
        let accounts = store.networth?.accounts ?? []
        owned = max(0, accounts.filter { $0.kind != "card" }.reduce(0) { $0 + $1.balance })
        cash = max(0, accounts.filter { $0.kind == "bank" }.reduce(0) { $0 + $1.balance })

        // The newest statement of each card that still carries a balance.
        var newest: [String: Statement] = [:]
        for s in store.statements {
            let isCard = s.accountType == "card" || s.creditLimit != nil || s.purchaseApr != nil
            guard isCard, let end = s.periodEnd else { continue }
            let key = "\(s.issuer)/\(s.accountLast4)"
            if (newest[key]?.periodEnd ?? "") < end { newest[key] = s }
        }
        cards = newest.values.filter { ($0.newBalance ?? 0) > 0 }.sorted { $0.issuer < $1.issuer }.map { s in
            Card(name: "\(s.issuer) ····\(s.accountLast4)", balance: s.newBalance ?? 0, apr: s.purchaseApr,
                 minimum: store.payments.first { $0.issuer == s.issuer && $0.last4 == s.accountLast4 }?.minimum)
        }
    }
}

// MARK: - Pieces

private func text(_ v: Double) -> String {
    v == v.rounded() ? String(Int(v)) : String(format: "%.2f", v)
}

private func number(_ s: String) -> Double {
    Double(s.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)) ?? 0
}

private struct Field: View {
    let label: String
    let unit: String
    var note: String? = nil
    @Binding var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.label).foregroundStyle(Theme.ink2)
            HStack {
                TextField(label, text: $value)
                    .font(.fr(17)).monospacedDigit()
                    .keyboardType(.decimalPad)
                Text(unit).font(.meta).foregroundStyle(Theme.ink3)
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(Theme.inset, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            if let note { Text(note).font(.meta).foregroundStyle(Theme.ink3) }
        }
    }
}

private struct Answer: View {
    let figure: String
    let sentence: String
    let facts: [(String, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(figure)
                .font(.fr(56, .light, relativeTo: .largeTitle)).tracking(-2).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
                .contentTransition(.numericText())
            Text(sentence).font(.fr(16)).foregroundStyle(.white.opacity(0.92)).padding(.top, 8)
            HStack(alignment: .top, spacing: 8) {
                ForEach(facts, id: \.0) { label, value in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(value).font(.fr(18, .semibold, relativeTo: .title3)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(label).font(.meta).foregroundStyle(.white.opacity(0.85)).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .glassStrip()
            .padding(.top, 18)
        }
        .accentCard()
        .accessibilityElement(children: .combine)
    }
}

private struct Lines: View {
    let title: String
    let series: [(name: String, values: [Double], color: Color)]

    /// Whole years when the line runs for years; otherwise the two ends.
    private var ticks: [Int] {
        let last = max((series.map(\.values.count).max() ?? 1) - 1, 1)
        return last == 60 ? [0, 12, 36, 60] : [0, last / 2, last]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title).foregroundStyle(Theme.ink)
            Chart {
                ForEach(series, id: \.name) { s in
                    ForEach(Array(s.values.enumerated()), id: \.offset) { i, v in
                        LineMark(x: .value("Month", i), y: .value("Amount", v), series: .value("Line", s.name))
                            .foregroundStyle(s.color)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { v in
                    AxisGridLine().foregroundStyle(Theme.hairline)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(compact(d)).font(.fr(11)) } }
                }
            }
            .chartXAxis {
                AxisMarks(values: ticks) { v in
                    AxisValueLabel {
                        if let m = v.as(Int.self) { Text(m == 0 ? "Today" : m % 12 == 0 ? "Year \(m / 12)" : "Month \(m)").font(.fr(11)) }
                    }
                }
            }
            .frame(height: 170)
            // The legend carries each line's end value in words, so nothing
            // depends on telling the colours apart.
            ForEach(series, id: \.name) { s in
                HStack(spacing: 8) {
                    Circle().fill(s.color).frame(width: 10, height: 10)
                    Text(s.name).font(.label).foregroundStyle(Theme.ink2)
                    Spacer()
                    Text(Money.whole(s.values.last)).font(.fr(14, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                }
            }
        }
        .card()
    }
}

private struct Form<Fields: View>: View {
    @ViewBuilder var fields: Fields
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your numbers").font(.title).foregroundStyle(Theme.ink)
            fields
        }
        .card()
    }
}

// MARK: - Tools

private struct NothingChanges: View {
    @State private var income: String
    @State private var spend: String
    @State private var saved: String
    @State private var ret = "0"
    @State private var extra = "100"
    private let known: Known

    init(known: Known) {
        self.known = known
        _income = State(initialValue: text(known.income))
        _spend = State(initialValue: text(known.spend))
        _saved = State(initialValue: text(known.owned))
    }

    var body: some View {
        let p = WhatIf.savings(income: number(income), spend: number(spend), saved: number(saved),
                               returnPct: number(ret), extra: number(extra))
        let more = Money.whole(number(extra))
        Answer(figure: Money.whole(p.now[60]),
               sentence: p.runsOut.map {
                   "in 5 years if nothing changes. You spend \(Money.whole(-p.flow)) more than comes in each month, so your savings run out in \(WhatIf.span($0))."
               } ?? "in 5 years if nothing changes. Keeping \(more) more a month makes it \(Money.whole(p.more[60])).",
               facts: [("In 1 year", Money.whole(p.now[12])), ("In 3 years", Money.whole(p.now[36])),
                       ("With \(more) more", Money.whole(p.more[60]))])
        Lines(title: "Savings over 5 years",
              series: [("If nothing changes", p.now, Theme.baseline), ("Saving \(more) more", p.more, Theme.accent)])
        Form {
            Field(label: "Comes in a month", unit: Money.currency,
                  note: known.income > 0 ? "Your identified income, averaged." : "No income identified in your statements.",
                  value: $income)
            Field(label: "Goes out a month", unit: Money.currency, note: "Your average complete month.", value: $spend)
            Field(label: "Saved today", unit: Money.currency,
                  note: "Bank and investment balances on your latest statements.", value: $saved)
            Field(label: "Yearly return", unit: "%", note: "0 keeps it to what you put aside.", value: $ret)
            Field(label: "Saving more, a month", unit: Money.currency, value: $extra)
        }
    }
}

private struct CushionTool: View {
    @State private var saved: String
    @State private var essential: String
    @State private var months = "6"
    @State private var saving: String

    init(known: Known) {
        _saved = State(initialValue: text(known.cash))
        _essential = State(initialValue: text(known.essential))
        _saving = State(initialValue: text(known.surplus))
    }

    var body: some View {
        let r = WhatIf.cushion(saved: number(saved), essential: number(essential), targetMonths: number(months),
                               saving: number(saving))
        let share = r.target > 0 ? min(1, number(saved) / r.target) : 0
        Answer(figure: (r.covered.map { String(format: "%.1f", $0) } ?? "—") + " months",
               sentence: r.gap == 0
                   ? "of essentials are covered by the cash you have. That is past your target of \(months) months."
                   : r.monthsToTarget.map {
                       "of essentials are covered. You are \(Money.whole(r.gap)) short of \(months) months; at \(Money.whole(number(saving))) a month you get there in \(WhatIf.span($0))."
                   } ?? "of essentials are covered. You are \(Money.whole(r.gap)) short of \(months) months, and nothing is being put aside.",
               facts: [("Target", Money.whole(r.target)), ("Still to save", Money.whole(r.gap)),
                       ("Time to get there", r.monthsToTarget.map { $0 == 0 ? "Done" : WhatIf.span($0) } ?? "Never")])
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("How full it is").font(.title).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(Int((share * 100).rounded()))%").font(.fr(15, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.inset)
                    Capsule().fill(Theme.accent).frame(width: g.size.width * share)
                }
            }
            .frame(height: 14)
            .accessibilityLabel("\(Int((share * 100).rounded())) percent of the target")
        }
        .card()
        Form {
            Field(label: "Cash you could reach", unit: Money.currency,
                  note: "Bank balances on your latest statements.", value: $saved)
            Field(label: "Essentials a month", unit: Money.currency,
                  note: "Housing, bills, groceries, transport, health: your average.", value: $essential)
            Field(label: "Months to cover", unit: "months", note: "Three to six is the usual range.", value: $months)
            Field(label: "Put aside a month", unit: Money.currency,
                  note: "What your statements show left over.", value: $saving)
        }
    }
}

private struct PayoffTool: View {
    let cards: [Known.Card]
    @State private var picked = 0
    @State private var balance = "0"
    @State private var apr = "24"
    @State private var payment = "25"
    @State private var extra = "50"

    var body: some View {
        let more = number(extra)
        let base = WhatIf.payoff(balance: number(balance), apr: number(apr), payment: number(payment))
        let faster = WhatIf.payoff(balance: number(balance), apr: number(apr), payment: number(payment) + max(0, more))
        let saved: Double? = (base.months != nil && faster.months != nil) ? base.interest - faster.interest : nil

        Answer(figure: base.months.map(WhatIf.span) ?? "Never",
               sentence: base.months == nil
                   ? "At this payment the balance never goes down: the first month's interest is \(Money.cents(number(balance) * number(apr) / 1200)), more than you pay."
                   : number(balance) <= 0 ? "Nothing is owed."
                   : "until it is gone, with \(Money.whole(base.interest)) paid in interest."
                     + ((faster.months != nil && more > 0)
                        ? " Paying \(Money.whole(more)) more a month ends it \(WhatIf.span((base.months ?? 0) - (faster.months ?? 0))) sooner." : ""),
               facts: [("Interest paid", base.months == nil ? "—" : Money.whole(base.interest)),
                       ("With \(Money.whole(more)) more", faster.months.map(WhatIf.span) ?? "Never"),
                       ("Interest saved", saved.map { Money.whole($0) } ?? "—")])
        if let m = base.months, m > 0 {
            Lines(title: "Balance, month by month",
                  series: [("At this payment", base.balances, Theme.baseline)]
                    + ((faster.months != nil && more > 0) ? [("Paying \(Money.whole(more)) more", faster.balances, Theme.accent)] : []))
        }
        Form {
            if cards.count > 1 {
                Picker("Which card", selection: $picked) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { i, c in Text(c.name).tag(i) }
                }
                .pickerStyle(.menu)
            } else if let c = cards.first {
                Pill(text: c.name, symbol: "creditcard", tone: .good)
            }
            Field(label: "Balance", unit: Money.currency,
                  note: cards.isEmpty ? "No card with a balance in your statements." : "The balance your latest statement closed on.",
                  value: $balance)
            Field(label: "Interest rate (APR)", unit: "%",
                  note: card?.apr != nil ? "The purchase rate your statement prints." : "Your statement does not print a rate; 24% is typical.",
                  value: $apr)
            Field(label: "Payment a month", unit: Money.currency,
                  note: card?.minimum.map { "Kept fixed. Your statement's minimum is \(Money.cents($0))." } ?? "Kept fixed, month after month.",
                  value: $payment)
            Field(label: "Paying more, a month", unit: Money.currency, value: $extra)
        }
        .onAppear(perform: fill)
        .onChange(of: picked) { fill() }
    }

    private var card: Known.Card? { cards.indices.contains(picked) ? cards[picked] : nil }

    private func fill() {
        guard let c = card else { return }
        balance = text(c.balance)
        apr = text(c.apr ?? 24)
        // A fixed payment: the minimum falls as the balance does, which is how
        // a card takes decades. Start from 3% of the balance.
        payment = text(max(c.minimum ?? 0, (c.balance * 0.03 / 5).rounded(.up) * 5, 25))
    }
}

private struct FeeTool: View {
    @State private var amount: String
    @State private var monthly = "0"
    @State private var fee = "1"
    @State private var ret = "6"
    @State private var years = "20"

    init(known: Known) { _amount = State(initialValue: text(known.owned)) }

    var body: some View {
        let r = WhatIf.fee(amount: number(amount), monthly: number(monthly), feePct: number(fee),
                           returnPct: number(ret), years: number(years))
        let top = max(r.without, 1)
        Answer(figure: Money.whole(r.lost),
               sentence: "is what a \(fee)% yearly fee takes over \(years) years: \(Int((r.lostShare * 100).rounded()))% of what you would have had.",
               facts: [("With no fee", Money.whole(r.without)), ("With the fee", Money.whole(r.with)),
                       ("You put in", Money.whole(r.paidIn))])
        VStack(alignment: .leading, spacing: 14) {
            Text("After \(years) years").font(.title).foregroundStyle(Theme.ink)
            ForEach([("With no fee", r.without, Theme.baseline), ("With the \(fee)% fee", r.with, Theme.accent),
                     ("Taken by the fee", r.lost, Theme.serious), ("What you put in", r.paidIn, Theme.ink3)], id: \.0) { label, value, color in
                VStack(spacing: 6) {
                    HStack {
                        Text(label).font(.label).foregroundStyle(Theme.ink2)
                        Spacer()
                        Text(Money.whole(value)).font(.fr(14, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.inset)
                            Capsule().fill(color).frame(width: g.size.width * min(1, value / top))
                        }
                    }
                    .frame(height: 10)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .card()
        Form {
            Field(label: "Invested today", unit: Money.currency,
                  note: "Bank and investment balances on your latest statements.", value: $amount)
            Field(label: "Added a month", unit: Money.currency, value: $monthly)
            Field(label: "Yearly fee", unit: "%", note: "Fund and adviser fees together.", value: $fee)
            Field(label: "Yearly return before fees", unit: "%", value: $ret)
            Field(label: "For how long", unit: "years", note: "Up to 80.", value: $years)
        }
    }
}
