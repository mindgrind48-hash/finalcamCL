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
                    Picker("Lens", selection: $settings.startStop) {
                        Text("Last used").tag(LensStop.ID?.none)
                        ForEach(LensStop.ID.allCases, id: \.self) { stop in
                            Text(name(of: stop)).tag(LensStop.ID?.some(stop))
                        }
                    }
                    Picker("Resolution", selection: $settings.startMegapixels) {
                        Text("Last used").tag(Int?.none)
                        Text("12 MP").tag(Int?.some(12))
                        Text("18 MP (front)").tag(Int?.some(18))
                        Text("48 MP (rear)").tag(Int?.some(48))
                    }
                    Picker("Aspect ratio", selection: $settings.startAspect) {
                        Text("Last used").tag(AspectRatio?.none)
                        ForEach(AspectRatio.allCases) { shape in
                            Text(shape.label).tag(AspectRatio?.some(shape))
                        }
                    }
                } header: {
                    Text("Open with")
                } footer: {
                    Text("Used the next time FinalCam starts.")
                }
                Section {
                    Toggle("Mirror front selfies", isOn: $settings.mirrorFront)
                } footer: {
                    Text("Off saves a selfie the way others see you. The preview always looks like a mirror.")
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
        case .front: return "Front camera"
        }
    }
}
