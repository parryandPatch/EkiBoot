import SwiftUI

struct ContentView: View {
    @StateObject private var state = AppState()

    var body: some View {
        NavigationView {
            SidebarView()
                .environmentObject(state)

            DetailView()
                .environmentObject(state)
        }
        .frame(minWidth: 980, minHeight: 660)
        .sheet(isPresented: Binding(
            get: { state.isLogPresented },
            set: { state.isLogPresented = $0 }
        )) {
            LogViewerView().environmentObject(state)
        }
        .alert("EkiBoot", isPresented: Binding(
            get: { state.errorMessage != nil },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
        .onAppear {
            state.refreshDisks()
            state.refreshTools()
        }
    }
}

private struct SidebarView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "externaldrive.fill.badge.person.crop")
                    .font(.title)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("EkiBoot")
                        .font(.title3.bold())
                    Text("Windows USB maker")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Text("GUIDE STEPS")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(Step.allCases) { step in
                StepRow(step: step)
                    .environmentObject(state)
            }

            Spacer()

            if state.isBusy {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(state.busyMessage)
                        .font(.caption)
                        .lineLimit(2)
                }
            }

            HStack(spacing: 8) {
                Button("Start Over") { state.resetAll() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Button("Open Log") { state.openLog() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .padding(16)
        .frame(width: 246, alignment: .leading)
        .background(.regularMaterial)
    }
}

private struct StepRow: View {
    @EnvironmentObject private var state: AppState
    let step: Step

    private var isCurrent: Bool { state.currentStep == step }
    private var isDone: Bool { state.completed.contains(step) }
    private var isLocked: Bool { !state.canOpen(step) }

    var body: some View {
        Button {
            if !isLocked { state.currentStep = step }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isDone ? Color.green : isCurrent ? Color.accentColor : Color.secondary.opacity(0.18))
                        .frame(width: 26, height: 26)
                    if isDone {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                    } else if isLocked {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(step.rawValue)")
                            .font(.caption.bold())
                            .foregroundStyle(isCurrent ? .white : .primary)
                    }
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(step.title)
                        .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                        .lineLimit(2)
                        .foregroundStyle(isLocked ? .secondary : .primary)
                    Text(step.short)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isCurrent ? Color.accentColor.opacity(0.14) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .help(isLocked ? "Finish the earlier steps first" : step.title)
    }
}

private struct DetailView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StepHeader(step: state.currentStep)

                if let success = state.successMessage, state.currentStep != .verifyEject {
                    NoteBanner(text: success, systemImage: "checkmark.circle.fill", color: .green)
                }

                currentStepContent

                if state.currentStep != .verifyEject {
                    HStack {
                        Button {
                            state.goBack()
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                        }
                        .disabled(state.currentStep == .downloadISO || state.isBusy)

                        Spacer()

                        if state.completed.contains(state.currentStep) {
                            Button {
                                state.goNext()
                            } label: {
                                Label("Continue", systemImage: "chevron.right")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private var currentStepContent: some View {
        switch state.currentStep {
        case .downloadISO: DownloadISOView()
        case .formatUSB: FormatUSBView()
        case .copyRoot: CopyRootView()
        case .copySources: CopySourcesView()
        case .installTools: InstallToolsView()
        case .splitWim: SplitWimView()
        case .verifyEject: VerifyEjectView()
        }
    }
}
