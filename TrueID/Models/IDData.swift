import Foundation

struct IDData: Equatable {
    let birthDate: Date
    let expirationDate: Date
    let addressRegion: String
}

enum ScanDecision: Equatable {
    case eligible
    case underage
    case expired
    case review

    var title: String {
        switch self {
        case .eligible: return "Age requirement met"
        case .underage: return "Under minimum age"
        case .expired: return "ID expired"
        case .review: return "Manual review required"
        }
    }
}

struct ScanResult: Equatable {
    let decision: ScanDecision
    let data: IDData?
    let age: Int?
    let detail: String

    static func review(_ detail: String) -> ScanResult {
        ScanResult(decision: .review, data: nil, age: nil, detail: detail)
    }
}
