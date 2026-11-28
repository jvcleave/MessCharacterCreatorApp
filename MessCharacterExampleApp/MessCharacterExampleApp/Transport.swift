import SwiftUI

@MainActor
struct Transport: View {
    @Bindable var model: PlayerViewModel
    let duration: Double

    var body: some View {
        HStack(spacing: 12) {
            Button(action: model.togglePlayback) {
                Image(systemName: model.playing ? "pause.fill" : "play.fill")
            }
            .accessibilityLabel(model.playing ? "Pause" : "Play")
            .keyboardShortcut(.space, modifiers: [])
            Slider(value: Binding(get: { model.seconds }, set: { model.seek($0) }), in: 0...duration)
                .accessibilityLabel("Playback time")
            Text(model.seconds.formatted(.number.precision(.fractionLength(1))) + " s")
                .monospacedDigit()
            Toggle("Loop", isOn: $model.loop)
        }
    }
}
