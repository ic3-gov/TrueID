import Foundation

struct IDValidator {
    private let calendar: Calendar

    init(calendar: Calendar = Calendar(identifier: .gregorian)) {
        self.calendar = calendar
    }

    func evaluate(_ payload: String, minimumAge: Int, now: Date = Date()) -> ScanResult {
        guard (18...25).contains(minimumAge) else {
            return .review("Check the configured minimum age.")
        }
        do {
            let data = try AAMVAParser(calendar: calendar).parse(payload)
            let today = calendar.startOfDay(for: now)
            guard data.birthDate <= today else {
                return .review("The date of birth is in the future.")
            }
            let birth = calendar.dateComponents([.year, .month, .day], from: data.birthDate)
            let current = calendar.dateComponents([.year, .month, .day], from: today)
            guard let by = birth.year, let bm = birth.month, let bd = birth.day,
                  let cy = current.year, let cm = current.month, let cd = current.day else {
                return .review("Age could not be calculated.")
            }
            let age = cy - by - ((cm < bm || (cm == bm && cd < bd)) ? 1 : 0)
            guard (0...120).contains(age) else {
                return .review("The calculated age is outside the supported range.")
            }
            if data.expirationDate < today {
                return ScanResult(decision: .expired, data: data, age: age, detail: "The encoded expiration date has passed.")
            }
            if age < minimumAge {
                return ScanResult(decision: .underage, data: data, age: age, detail: "The encoded birth date is below the venue’s minimum age of \(minimumAge).")
            }
            return ScanResult(decision: .eligible, data: data, age: age, detail: "The encoded birth date meets the minimum age of \(minimumAge), and the encoded ID is not expired.")
        } catch {
            return .review((error as? LocalizedError)?.errorDescription ?? "The barcode could not be parsed.")
        }
    }
}
