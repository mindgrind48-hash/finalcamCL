import FinalCamCore
import SwiftUI

struct DiagnosticsView: View {
    let log: EventLog
    @Environment(\.dismiss) var dismiss
    @State var sections: [CapabilitySection] = []
    @State var entries: [EventLog.Entry] = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(sections) { section in
                    Section(section.title) {
                        ForEach(Array(section.lines.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.caption.monospaced())
                        }
                    }
                }
                Section("Event log, newest first") {
                    ForEach(Array(entries.reversed())) { entry in
                        row(entry)
                    }
                    Button("Clear log", role: .destructive) {
                        log.clear()
                        entries = []
                    }
                }
            }
            .navigationTitle("Diagnostics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: CapabilityReport.text(sections, entries: entries))
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task {
                sections = CapabilityReport.sections()
                entries = log.entries
            }
        }
    }

    private func row(_ entry: EventLog.Entry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.date, format: .dateTime.hour().minute().second())
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(entry.message)
                .font(.caption.monospaced())
                .foregroundStyle(entry.level == .error ? Color.red : Color.primary)
        }
    }
}
