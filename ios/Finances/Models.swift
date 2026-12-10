import Foundation

/// The shape of what the finances server returns (see finances/api.py and
/// web/src/lib/types.ts). Only the fields this app shows are decoded.

struct Coverage: Decodable {
    let statements: Int
    let reconciled: Int
    let mismatched: Int
    let unchecked: Int
    let pct: Double
    let trusted: Bool
    let gaps: [Gap]

    struct Gap: Decodable { let account: String; let days: Int }
}

struct Account: Decodable { let issuer: String; let last4: String }

struct Summary: Decodable {
    let transactions: Int
    let monthlyAverage: Double
    let essentialMonthly: Double
    let committedMonthly: Double
    let incomeAverage: Double?
    let surplus: Double?
    let totalCredits: Double
    let firstDate: String?
    let lastDate: String?
    let monthsCovered: Int
    let completeMonths: [String]
    let subscriptionCount: Int
    let coverage: Coverage
    let accounts: [Account]
    let currency: String
}

struct MonthRow: Decodable, Identifiable {
    let month: String
    let spend: Double
    let income: Double
    let net: Double
    let complete: Bool
    var id: String { month }
}
struct Months: Decodable { let months: [MonthRow] }

struct CategoryRow: Decodable, Identifiable {
    let category: String
    let total: Double
    let share: Double
    var id: String { category }
}
struct Categories: Decodable { let categories: [CategoryRow] }

struct Recurring: Decodable, Identifiable {
    let key: String
    let name: String
    let category: String
    let cadence: String
    let amount: Double
    let n: Int
    let perMonth: Double
    let perYear: Double
    let lastSeen: String?
    let nextExpected: String?
    let priceChange: Double?
    let pricePct: Double?
    let isStale: Bool?
    var id: String { key }
}
struct RecurringList: Decodable {
    let recurring: [Recurring]
    let committedMonthly: Double
}

struct NetWorth: Decodable {
    struct Month: Decodable, Identifiable {
        let month: String
        let assets: Double
        let debts: Double
        let net: Double
        var id: String { month }
    }
    struct Holding: Decodable, Identifiable {
        let issuer: String
        let last4: String
        let kind: String
        let balance: Double
        let asOf: String?
        var id: String { issuer + last4 }
    }
    let months: [Month]
    let accounts: [Holding]
    let latest: Month?
}

struct Transaction: Decodable, Identifiable {
    let date: String
    let description: String
    let merchant: String
    /// Money out is positive, money in is negative.
    let amount: Double
    let direction: String
    let category: String
    let issuer: String
    let accountLast4: String
    let sourceFile: String
    let seq: Int
    var id: String { "\(sourceFile)#\(seq)#\(date)#\(amount)" }
}
struct TransactionPage: Decodable {
    let transactions: [Transaction]
    let total: Int
}

struct Statement: Decodable {
    let sourceFile: String
    let issuer: String
    let accountLast4: String
    let periodEnd: String?
    let newBalance: Double?
    let creditLimit: Double?
    let purchaseApr: Double?
    let accountType: String?
}
struct Statements: Decodable { let statements: [Statement] }

struct Payments: Decodable {
    struct Due: Decodable, Identifiable {
        let issuer: String
        let last4: String
        let due: String
        let daysLeft: Int
        let balance: Double?
        let minimum: Double?
        let state: String
        var id: String { issuer + last4 + due }
    }
    let payments: [Due]
}
