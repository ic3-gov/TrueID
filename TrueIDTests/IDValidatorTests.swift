import XCTest
@testable import TrueID

final class IDValidatorTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func barcode(birth: String = "12312005", expiry: String = "12312030", region: String = "NJ", country: String = "USA", version: String = "10", extra: String = "", kind: String = "DL") -> String {
        let subfile = "\(kind)DBB\(birth)\nDBA\(expiry)\nDAJ\(region)\nDCG\(country)\n\(extra)\r"
        let length = String(format: "%04d", subfile.utf8.count)
        return "@\n\u{001E}\rANSI 000000\(version)0001\(kind)0031\(length)\(subfile)"
    }

    private func evaluate(_ payload: String, age: Int = 21, today: Date? = nil) -> ScanResult {
        IDValidator(calendar: calendar).evaluate(payload, minimumAge: age, now: today ?? date(2026, 12, 31))
    }

    func testExactBirthdayEligible() {
        let result = evaluate(barcode())
        XCTAssertEqual(result.decision, .eligible)
        XCTAssertEqual(result.age, 21)
        XCTAssertEqual(result.data?.addressRegion, "NJ")
    }

    func testDayBeforeBirthdayUnderage() {
        XCTAssertEqual(evaluate(barcode(), today: date(2026, 12, 30)).decision, .underage)
    }

    func testCustomThreshold() {
        XCTAssertEqual(evaluate(barcode(birth: "01012008"), age: 18).decision, .eligible)
        XCTAssertEqual(evaluate(barcode(birth: "01012008"), age: 21).decision, .underage)
    }

    func testExpiredAndExpirationDay() {
        XCTAssertEqual(evaluate(barcode(expiry: "12302026")).decision, .expired)
        XCTAssertEqual(evaluate(barcode(expiry: "12312026")).decision, .eligible)
    }

    func testLeapBirthdayPolicy() {
        let input = barcode(birth: "02292004")
        XCTAssertEqual(evaluate(input, today: date(2025, 2, 28)).decision, .underage)
        XCTAssertEqual(evaluate(input, today: date(2025, 3, 1)).decision, .eligible)
    }

    func testInvalidDate() {
        XCTAssertEqual(evaluate(barcode(birth: "02312005")).decision, .review)
        XCTAssertEqual(evaluate(barcode(birth: "02292005")).decision, .review)
        XCTAssertEqual(evaluate(barcode(birth: "12312027")).decision, .review)
        XCTAssertEqual(evaluate(barcode(expiry: "12312000")).decision, .review)
    }

    func testUnsupportedAndMissingFields() {
        XCTAssertEqual(evaluate("unrelated barcode").decision, .review)
        XCTAssertEqual(evaluate(barcode(country: "CAN")).decision, .review)
        XCTAssertEqual(evaluate(barcode(country: "")).decision, .review)
        XCTAssertEqual(evaluate(barcode(version: "01")).decision, .review)
        XCTAssertEqual(evaluate(barcode(region: "XX")).decision, .review)
        XCTAssertEqual(evaluate(barcode(birth: "")).decision, .review)
    }

    func testConflictingFields() {
        XCTAssertEqual(evaluate(barcode(extra: "DBB01012000\n")).decision, .review)
    }

    func testMalformedDirectory() {
        XCTAssertEqual(evaluate(barcode().replacingOccurrences(of: "DL0031", with: "DL9999")).decision, .review)
        XCTAssertEqual(evaluate(String(barcode().dropLast(6))).decision, .review)
    }

    func testIDCard() {
        XCTAssertEqual(evaluate(barcode(kind: "ID")).decision, .eligible)
    }

    func testDataMinimization() {
        let result = evaluate(barcode(extra: "DAAFICTIONAL PERSON\nDAQTEST000\nDAGTEST ADDRESS\n"))
        XCTAssertEqual(result.data, IDData(birthDate: date(2005, 12, 31), expirationDate: date(2030, 12, 31), addressRegion: "NJ"))
    }
}
