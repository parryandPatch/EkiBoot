import SwiftUI

struct LogViewerView: View {
    @EnvironmentObject private var state: AppState
    @State private var text = ""
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text("EkiBoot Log")
                    .font(.title2.bold())
                Spacer()
                Button("Done") { state.isLogPresented = false }
                    .buttonStyle(.borderedProminent)
            }

            Text(AppLog.fileURL.path)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            TextEditor(text: $text)
                .font(.system(.caption2, design: .monospaced))
                .frame(minHeight: 420)
                .overlay {
                    RoundedRectangle(cornerRadius: 6).stroke(.quaternary)
                }

            HStack(spacing: 12) {
                Button("Refresh") { refresh() }
                    .buttonStyle(.bordered)
                Button("Copy All") {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(text, forType: .string)
                    copied = true
                }
                .buttonStyle(.bordered)
                Button("Reveal in Finder") { AppLog.revealInFinder() }
                    .buttonStyle(.bordered)

                Spacer()

                if copied {
                    Label("Copied", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(20)
        .frame(width: 780, height: 580)
        .onAppear(perform: refresh)
    }

    private func refresh() {
        text = AppLog.readTail(maxBytes: 256 * 1024)
    }
}
