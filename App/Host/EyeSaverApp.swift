import AppKit
import SwiftUI

@main
struct EyeSaverApp: App {
    var body: some Scene {
        Window("Eye Saver", id: "main") {
            EyeSaverView()
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
    }
}

private struct EyeSaverView: View {
    private let runner = CycleRunner.shared

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "eye.circle.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(.teal)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Eye Saver").font(.title.bold())
                    Text("Samsung S27B80P").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Refresh mode", systemImage: "arrow.clockwise", action: refresh)
                    .labelStyle(.iconOnly)
                    .help("Read the current mode from the monitor")
                    .disabled(runner.running)
            }

            if runner.legacy {
                Button("Next mode") { run("next") }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(runner.running)
            } else {
                ModeButtons(select: run)
            }

            Group {
                if runner.running {
                    Text("Switching…")
                } else if let message = runner.message {
                    Text(message)
                } else if runner.legacy {
                    Text("Off → Low → High → Off\nClose the monitor’s menu before switching.")
                } else if let mode = runner.mode {
                    Label("Current mode: \(mode.argument.capitalized)", systemImage: "checkmark.circle")
                } else {
                    Text("Reading mode…")
                }
            }
            .multilineTextAlignment(.center)
            .font(.callout)
            .accessibilityElement(children: .combine)

            Divider()
            Text("Add Eye Saver Modes in Control Center → Edit Controls.")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(width: 364)
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
    }

    private func refresh() {
        run("--status")
    }

    private func run(_ command: String) {
        Task { try? await runner.perform(command) }
    }
}

private struct ModeButtons: View {
    let select: (String) -> Void
    private let runner = CycleRunner.shared
    @State private var hovered: EyeSaverMode?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(EyeSaverMode.allCases, id: \.self) { mode in
                let selected = runner.mode == mode
                Button {
                    select(mode.argument)
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: mode.symbol).font(.title2).frame(height: 22)
                        Text(mode.argument.capitalized).font(.headline)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .foregroundStyle(selected ? Color.white : .primary)
                    .background(selected ? Color(red: 0, green: 0.44, blue: 0.46)
                                : Color.primary.opacity(hovered == mode ? 0.15 : 0.06),
                                in: RoundedRectangle(cornerRadius: 16))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovered = $0 ? mode : nil }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .disabled(runner.running || runner.mode == nil)
    }
}
