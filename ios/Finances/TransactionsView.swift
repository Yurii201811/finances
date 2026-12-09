import SwiftUI

/// Every row the statements produced, newest first, searchable. Read-only:
/// recategorising happens on the computer.
struct TransactionsView: View {
    @Environment(Store.self) private var store
    @State private var rows: [Transaction] = []
    @State private var total = 0
    @State private var search = ""
    @State private var spendOnly = false
    @State private var loading = false
    @State private var problem: String?

    private let page = 60

    var body: some View {
        Screen(title: "Transactions", meta: total > 0 ? "\(total.formatted()) row\(total == 1 ? "" : "s")" : nil) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.ink3)
                TextField("Search merchant or statement text", text: $search)
                    .font(.fr(16))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                if !search.isEmpty {
                    Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .foregroundStyle(Theme.ink3)
                        .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(Theme.card, in: Capsule())
            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)

            Toggle(isOn: $spendOnly) {
                Text("Spending only").font(.label).foregroundStyle(Theme.ink2)
            }
            .tint(Theme.accent)
            .padding(.horizontal, 4)

            if let problem { Notice(text: problem) }

            if rows.isEmpty && !loading {
                Empty(symbol: "tray", title: "Nothing matches",
                      text: search.isEmpty ? "No transactions have been read yet." : "No row has that text in its merchant or description.")
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { t in
                        Row(t: t)
                        if t.id != rows.last?.id { Divider().overlay(Theme.hairline) }
                    }
                    if rows.count < total {
                        ProgressView()
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .task { await load(more: true) }
                    }
                }
                .card(padding: 16)
            }
            if loading && rows.isEmpty { ProgressView().frame(maxWidth: .infinity) }
        }
        // A new search or filter starts over; typing waits a moment first.
        .task(id: Query(search: search, spendOnly: spendOnly, connected: store.connection)) {
            if !search.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
            guard !Task.isCancelled else { return }
            await load(more: false)
        }
    }

    private struct Query: Equatable {
        let search: String
        let spendOnly: Bool
        let connected: Connection?
    }

    private func load(more: Bool) async {
        guard let client = store.client else { return }
        if more && loading { return }
        loading = true
        defer { loading = false }
        var q = ["limit": "\(page)", "offset": "\(more ? rows.count : 0)", "sort": "date", "order": "desc"]
        if !search.isEmpty { q["search"] = search }
        if spendOnly { q["spendOnly"] = "true" }
        do {
            let got: TransactionPage = try await client.get("transactions", query: q)
            guard !Task.isCancelled else { return }
            rows = more ? rows + got.transactions : got.transactions
            total = got.total
            problem = nil
        } catch is CancellationError {
        } catch {
            problem = error.localizedDescription
        }
    }

    private struct Row: View {
        let t: Transaction
        var body: some View {
            let moneyIn = t.amount < 0
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(t.merchant.isEmpty ? t.description : t.merchant)
                        .font(.fr(16, .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text("\(Dates.day(t.date)) · \(t.category) · \(t.issuer) ····\(t.accountLast4)")
                        .font(.meta).foregroundStyle(Theme.ink3).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text((moneyIn ? "+" : "") + Money.cents(abs(t.amount)))
                    .font(.fr(16, .semibold)).monospacedDigit()
                    .foregroundStyle(moneyIn ? Theme.goodText : Theme.ink)
            }
            .padding(.vertical, 12)
            .accessibilityElement(children: .combine)
        }
    }
}
