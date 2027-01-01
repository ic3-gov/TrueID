import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var minimumAge: Int
    @Binding var hapticsEnabled: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Venue policy") {
                    Stepper(value: $minimumAge, in: 18...25) {
                        HStack {
                            Text("Minimum age")
                            Spacer()
                            Text("\(minimumAge)+")
                                .fontWeight(.semibold)
                                .monospacedDigit()
                        }
                    }
                    Text("Set the threshold required by your venue and applicable rules.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Feedback") {
                    Toggle("Scan vibrations", isOn: $hapticsEnabled)
                }
                Section("Privacy") {
                    Label("No saved scans", systemImage: "lock.shield")
                    Label("Offline processing", systemImage: "wifi.slash")
                    Text("Only your age threshold and feedback preference are saved. Scan results are cleared when you scan again, open settings or leave the app.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("About TrueID") {
                    LabeledContent("Version", value: "0.1.0")
                    Text("Supports a subset of US AAMVA PDF417 driver's licenses and ID cards. Barcode data does not establish authenticity.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
