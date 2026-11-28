import CharacterExportPlayer
import SwiftUI

@MainActor
struct PlayerInspector: View {
    @Bindable var model: PlayerViewModel

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Display", selection: Binding(get: { model.wireframe }, set: { model.setWireframe($0) })) {
                    Text("Shaded").tag(false)
                    Text("Wireframe").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            Section("Camera") {
                if model.player?.hasSourceCamera == true {
                    Toggle("Source Camera", isOn: $model.sourceCamera)
                }
                if !model.sourceCamera {
                    Slider(value: $model.yaw, in: -180...180) { Text("Pan") }
                    Slider(value: $model.tilt, in: -85...85) { Text("Tilt") }
                    Slider(value: $model.lift, in: -2...2) { Text("Lift") }
                    Slider(value: $model.zoom, in: 0.2...5) { Text("Zoom") }
                    if model.player?.followCenter != nil {
                        Toggle("Follow Character", isOn: $model.follow)
                    }
                    HStack {
                        Button("Frame All", action: model.frameAll)
                        Button("Reset View", action: model.resetView)
                    }
                }
            }
            Section("Parts") {
                ForEach(model.rows) { row in
                    Toggle(row.part.name, isOn: Binding(get: { row.visible }, set: { model.setPart(row.id, visible: $0) }))
                        .toggleStyle(.checkbox)
                }
            }
        }
        .formStyle(.grouped)
    }
}
