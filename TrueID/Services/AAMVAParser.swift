import Foundation

enum AAMVAError: LocalizedError {
    case invalidHeader
    case unsupportedVersion
    case invalidDirectory
    case missingField
    case conflictingField
    case unsupportedCountry
    case invalidDate
    case inconsistentDates

    var errorDescription: String? {
        switch self {
        case .invalidHeader: return "This barcode does not have a supported AAMVA header."
        case .unsupportedVersion: return "This AAMVA version needs manual review."
        case .invalidDirectory: return "The barcode subfile directory is malformed."
        case .missingField: return "Required ID fields are missing."
        case .conflictingField: return "The barcode contains conflicting ID fields."
        case .unsupportedCountry: return "Only US-issued IDs are supported in this version."
        case .invalidDate: return "A required date is not valid."
        case .inconsistentDates: return "The birth and expiration dates are inconsistent."
        }
    }
}

struct AAMVAParser {
    private let calendar: Calendar

    init(calendar: Calendar = Calendar(identifier: .gregorian)) {
        self.calendar = calendar
    }

    func parse(_ payload: String) throws -> IDData {
        let bytes = Array(payload.utf8)
        guard bytes.count >= 21, bytes.count <= 16384,
              Array(bytes.prefix(9)) == Array("@\n\u{001E}\rANSI ".utf8) else {
            throw AAMVAError.invalidHeader
        }

        func string(_ start: Int, _ length: Int) -> String? {
            guard start >= 0, length >= 0, start <= bytes.count,
                  length <= bytes.count - start else { return nil }
            return String(bytes: bytes[start..<(start + length)], encoding: .utf8)
        }

        func number(_ start: Int, _ length: Int) -> Int? {
            guard let value = string(start, length),
                  value.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            return Int(value)
        }

        guard number(9, 6) != nil, let version = number(15, 2),
              number(17, 2) != nil, let entryCount = number(19, 2) else {
            throw AAMVAError.invalidHeader
        }
        guard (4...10).contains(version) else { throw AAMVAError.unsupportedVersion }
        guard entryCount > 0, entryCount <= 20 else { throw AAMVAError.invalidDirectory }
        let directoryEnd = 21 + entryCount * 10
        guard directoryEnd <= bytes.count else { throw AAMVAError.invalidDirectory }

        var ranges: [Range<Int>] = []
        var identity: String?
        for index in 0..<entryCount {
            let position = 21 + index * 10
            guard let kind = string(position, 2),
                  let offset = number(position + 2, 4),
                  let length = number(position + 6, 4),
                  offset >= directoryEnd, length >= 2,
                  let subfile = string(offset, length),
                  subfile.hasPrefix(kind) else {
                throw AAMVAError.invalidDirectory
            }
            let range = offset..<(offset + length)
            guard !ranges.contains(where: { $0.overlaps(range) }) else {
                throw AAMVAError.invalidDirectory
            }
            ranges.append(range)
            if kind == "DL" || kind == "ID" {
                guard identity == nil else { throw AAMVAError.invalidDirectory }
                identity = String(subfile.dropFirst(2))
            }
        }

        guard let identity else { throw AAMVAError.missingField }
        let keys: Set<String> = ["DBB", "DBA", "DCG", "DAJ"]
        var fields: [String: String] = [:]
        for line in identity.components(separatedBy: CharacterSet(charactersIn: "\n\r\u{001E}")) {
            guard line.count >= 3 else { continue }
            let key = String(line.prefix(3))
            guard keys.contains(key) else { continue }
            let value = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            if let existing = fields[key], existing != value {
                throw AAMVAError.conflictingField
            }
            fields[key] = value
        }

        guard let country = fields["DCG"], !country.isEmpty else {
            throw AAMVAError.missingField
        }
        guard country == "USA" else { throw AAMVAError.unsupportedCountry }
        guard let birth = fields["DBB"], let expiry = fields["DBA"],
              let region = fields["DAJ"], !region.isEmpty else {
            throw AAMVAError.missingField
        }
        let regions = Set("AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY AS GU MP PR VI".split(separator: " ").map(String.init))
        guard regions.contains(region) else { throw AAMVAError.missingField }
        let birthDate = try parseDate(birth)
        let expirationDate = try parseDate(expiry)
        guard expirationDate > birthDate else { throw AAMVAError.inconsistentDates }
        return IDData(birthDate: birthDate, expirationDate: expirationDate, addressRegion: region)
    }

    private func parseDate(_ value: String) throws -> Date {
        let digits = Array(value.utf8)
        guard digits.count == 8, digits.allSatisfy({ (48...57).contains($0) }),
              let month = Int(value.prefix(2)),
              let day = Int(value.dropFirst(2).prefix(2)),
              let year = Int(value.suffix(4)),
              (1900...2199).contains(year),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              calendar.dateComponents([.year, .month, .day], from: date) ==
                DateComponents(year: year, month: month, day: day) else {
            throw AAMVAError.invalidDate
        }
        return date
    }
}
