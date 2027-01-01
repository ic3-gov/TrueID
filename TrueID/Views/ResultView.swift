import SwiftUI

struct ResultView: View {
    let result: ScanResult
    let minimumAge: Int
    let onNext: () -> Void

    private var color: Color {
        switch result.decision {
        case .eligible: return Color(red: 0.34, green: 0.91, blue: 0.56)
        case .underage, .expired: return Color(red: 1, green: 0.36, blue: 0.40)
        case .review: return .orange
        }
    }

    private var symbol: String {
        switch result.decision {
        case .eligible: return "checkmark.circle.fill"
        case .underage, .expired: return "xmark.octagon.fill"
        case .review: return "exclamationmark.triangle.fill"
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 13) {
                Image(systemName: symbol)
                    .font(.system(size: 55))
                    .foregroundStyle(color)
                Text(result.decision.title)
                    .font(.title2.bold())
                    .foregroundStyle(color)
                    .multilineTextAlignment(.center)
                if let age = result.age {
                    Text("\(age)")
                        .font(.system(size: 76, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .accessibilityLabel("\(age) years old")
                    Text("years old · Required: \(minimumAge)+")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(result.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(color.opacity(0.35)))

            if let data = result.data {
                VStack(spacing: 14) {
                    info("Date of birth", data.birthDate.formatted(date: .abbreviated, time: .omitted))
                    Divider()
                    info("ID expiration", data.expirationDate.formatted(date: .abbreviated, time: .omitted))
                    Divider()
                    info("Address region", data.addressRegion)
                }
                .padding(18)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
            }

            Label("Barcode data only. Authenticity and identity are not verified.", systemImage: "exclamationmark.shield")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(5)

            Button(action: onNext) {
                Label("Scan next ID", systemImage: "barcode.viewfinder")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(.black)
                    .background(Color(red: 0.34, green: 0.91, blue: 0.56), in: RoundedRectangle(cornerRadius: 15))
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
    }

    private func info(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .font(.subheadline)
    }
}
