import SwiftUI
import UIKit

private let accent = Color(red: 0.34, green: 0.91, blue: 0.56)

struct ScannerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("minimumAge") private var minimumAge = 21
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @State private var result: ScanResult?
    @State private var cameraError: String?
    @State private var torch = false
    @State private var settings = false
    @State private var scanID = UUID()

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        if scenePhase != .active {
                            VStack(spacing: 14) {
                                Image(systemName: "lock.shield").font(.system(size: 38))
                                Text("Scanner paused").font(.headline)
                            }
                            .frame(maxWidth: .infinity, minHeight: 310)
                            .foregroundStyle(.secondary)
                        } else if let result {
                            ResultView(result: result, minimumAge: minimumAge, onNext: reset)
                        } else if let cameraError {
                            errorView(cameraError)
                        } else if !settings {
                            cameraPanel(height: min(geometry.size.height * 0.48, 390))
                            instructions
                        }
                        privacyNote
                    }
                    .padding(20)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
            .background(Color(red: 0.045, green: 0.052, blue: 0.065))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $settings, onDismiss: reset) {
                SettingsView(minimumAge: $minimumAge, hapticsEnabled: $hapticsEnabled)
                    .presentationDragIndicator(.visible)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { reset() }
            }
            .onChange(of: minimumAge) { _, _ in reset() }
        }
        .tint(accent)
    }

    private var header: some View {
        HStack {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 29, weight: .semibold))
                    .foregroundStyle(accent)
                Text("True") + Text("ID").foregroundColor(accent)
            }
            .font(.system(size: 32, weight: .bold, design: .rounded))
            Spacer()
            Button {
                reset()
                settings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title2)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
            }
            .accessibilityLabel("Settings")
            .foregroundStyle(.white)
        }
    }

    private func cameraPanel(height: CGFloat) -> some View {
        let token = scanID
        return ZStack(alignment: .bottom) {
            BarcodeScanner(torch: torch, onScan: { payload in
                guard scanID == token, scenePhase == .active, !settings, result == nil else { return }
                torch = false
                let outcome = IDValidator().evaluate(payload, minimumAge: minimumAge)
                result = outcome
                if hapticsEnabled {
                    let kind: UINotificationFeedbackGenerator.FeedbackType =
                        outcome.decision == .eligible ? .success : outcome.decision == .review ? .warning : .error
                    UINotificationFeedbackGenerator().notificationOccurred(kind)
                }
            }, onError: { message in
                guard scanID == token, scenePhase == .active, !settings else { return }
                torch = false
                cameraError = message
            })
            .id(token)
            ScanFrame()
                .padding(.horizontal, 25)
                .frame(height: 145)
                .frame(maxHeight: .infinity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            HStack {
                Label("PDF417", systemImage: "barcode")
                    .font(.caption.weight(.semibold))
                Spacer()
                Button {
                    torch.toggle()
                } label: {
                    Image(systemName: torch ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.title2)
                        .frame(width: 48, height: 48)
                        .background(.black.opacity(0.7), in: Circle())
                }
                .accessibilityLabel(torch ? "Turn flashlight off" : "Turn flashlight on")
            }
            .padding(14)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
            .foregroundStyle(.white)
        }
        .frame(height: max(240, height))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.12)))
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Scan an ID").font(.title2.bold())
                Spacer()
                Text("\(minimumAge)+")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(accent.opacity(0.12), in: Capsule())
            }
            Text("Point the rear camera at the wide barcode on the back of a US driver's license or state ID.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var privacyNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Private & offline", systemImage: "lock.shield")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
            Text("No scan history or personal information is saved. Compare the result with the physical ID and the person presenting it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 16))
    }

    private func errorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "camera.fill").font(.largeTitle).foregroundStyle(.orange)
            Text("Camera unavailable").font(.title2.bold())
            Text(message).foregroundStyle(.secondary)
            Button("Try again", action: reset)
                .buttonStyle(.borderedProminent)
                .tint(accent)
                .foregroundStyle(.black)
            Button("Open iOS Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.bordered)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20))
    }

    private func reset() {
        result = nil
        cameraError = nil
        torch = false
        scanID = UUID()
    }
}

private struct ScanFrame: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.3), lineWidth: 1)
            Canvas { context, size in
                let r: CGFloat = 22
                let w = size.width
                let h = size.height
                var path = Path()
                path.move(to: CGPoint(x: 0, y: r))
                path.addLine(to: .zero)
                path.addLine(to: CGPoint(x: r, y: 0))
                path.move(to: CGPoint(x: w-r, y: 0))
                path.addLine(to: CGPoint(x: w, y: 0))
                path.addLine(to: CGPoint(x: w, y: r))
                path.move(to: CGPoint(x: 0, y: h-r))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.addLine(to: CGPoint(x: r, y: h))
                path.move(to: CGPoint(x: w-r, y: h))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: w, y: h-r))
                context.stroke(path, with: .color(accent), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
            .padding(3)
        }
    }
}
