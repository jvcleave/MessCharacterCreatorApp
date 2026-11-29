import SwiftUI

@MainActor
struct Transport: View {
    @Bindable var model: PlayerViewModel
    let duration: Double
    @FocusState private var editingFrame: Bool

    var body: some View {
        HStack(spacing: 8) {
            Button(action: model.togglePlayback) {
                Image(systemName: model.playing ? "pause.fill" : "play.fill")
            }
            .accessibilityLabel(model.playing ? "Pause" : "Play")
            .keyboardShortcut(.space, modifiers: [])
            Slider(value: Binding(get: { model.seconds }, set: { model.seek($0) }), in: 0...duration)
                .accessibilityLabel("Playback time")
            Text(model.seconds.formatted(.number.precision(.fractionLength(1))) + " s")
                .monospacedDigit()
            if model.frameNumber != nil {
                LabeledContent("Frame") {
                    TextField("Frame", value: Binding(get: { model.frameNumber ?? 0 }, set: { model.seekFrame($0) }),
                              format: .number.grouping(.never))
                        .labelsHidden()
                        .monospacedDigit()
                        .frame(width: 52)
                        .focused($editingFrame)
                        .onSubmit { editingFrame = false }
                }
                .fixedSize()
                .onChange(of: editingFrame) { _, editing in
                    if editing { model.pause() }
                }
            }
            HStack(spacing: 8) {
                Toggle("Loop", isOn: $model.loop)
                Toggle("Mute", isOn: $model.isMuted)
                    .disabled(!model.canMute)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}
