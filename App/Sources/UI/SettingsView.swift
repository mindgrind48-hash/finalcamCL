import FinalCamCore
import SwiftUI

struct SettingsView: View {
    let log: EventLog
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Open with", selection: $settings.startStop) {
                        Text("Last used zoom").tag(LensStop.ID?.none)
                        ForEach(LensStop.ID.allCases, id: \.self) { stop in
                            Text(name(of: stop)).tag(LensStop.ID?.some(stop))
                        }
                    }
                } footer: {
                    Text("Used the next time FinalCam starts.")
                }
                Section {
                    Toggle("Event logging", isOn: $settings.loggingEnabled)
                } footer: {
                    Text("Errors are recorded even when this is off.")
                }
                Section {
                    LabeledContent("Version", value: AppInfo.version)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onChange(of: settings.loggingEnabled) { _, enabled in
                log.infoEnabled = enabled
            }
        }
    }

    private func name(of stop: LensStop.ID) -> String {
        switch stop {
        case .ultraWide: return "0.5× ultra wide"
        case .main: return "1× main"
        case .tele: return "4× telephoto"
        case .teleCrop: return "8× telephoto crop"
        }
    }
}
