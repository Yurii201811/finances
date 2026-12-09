import SwiftUI

/// Charges that repeat on a schedule, found as a pattern in the transactions.
struct SubscriptionsView: View {
    @Environment(Store.self) private var store

    var body: some View {
        Screen(title: "Subscriptions") {
            if let r = store.recurring {
                VStack(alignment: .leading, spacing: 0) {
                    Label("Committed a month", systemImage: "repeat")
                        .font(.fr(14, .semibold, relativeTo: .subheadline))
                    Text(Money.whole(r.committedMonthly))
                        .font(.fr(64, .light, relativeTo: .largeTitle)).tracking(-2.5).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.top, 14)
                    Text("\(r.recurring.count) charge\(r.recurring.count == 1 ? "" : "s") repeat on a detected cadence: \(Money.whole(r.committedMonthly * 12)) a year. Weekly and yearly charges are pro-rated to a month.")
                        .font(.label).foregroundStyle(.white.opacity(0.88)).padding(.top, 10)
                }
                .accentCard()

                if r.recurring.isEmpty {
                    Empty(symbol: "repeat", title: "Nothing repeats yet",
                          text: "A charge shows up here once it has arrived at a steady interval a few times.")
                } else {
                    VStack(spacing: 0) {
                        ForEach(r.recurring) { c in
                            Row(c: c)
                            if c.id != r.recurring.last?.id { Divider().overlay(Theme.hairline) }
                        }
                    }
                    .card(padding: 16)
                }
            } else if store.loading {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
            }
        }
    }

    private struct Row: View {
        let c: Recurring
        var body: some View {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(c.name).font(.fr(16, .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text("\(c.cadence.capitalized) · \(Money.cents(c.amount)) a time · \(c.n) seen")
                        .font(.meta).foregroundStyle(Theme.ink3)
                    HStack(spacing: 6) {
                        if let pct = c.pricePct, let change = c.priceChange, abs(pct) >= 0.5 {
                            Pill(text: "\(pct > 0 ? "Up" : "Down") \(String(format: "%.0f", abs(pct)))% (\(Money.cents(abs(change))))",
                                 symbol: pct > 0 ? "arrow.up.right" : "arrow.down.right",
                                 tone: pct > 0 ? .warning : .good)
                        }
                        if c.isStale == true { Pill(text: "Stopped arriving", tone: .neutral) }
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Money.whole(c.perMonth)).font(.fr(17, .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                    Text("a month").font(.meta).foregroundStyle(Theme.ink3)
                }
            }
            .padding(.vertical, 12)
            .accessibilityElement(children: .combine)
        }
    }
}
