import CharacterExportPlayer
import SwiftUI

@MainActor
struct PlayerInspector: View {
    @Bindable var model: PlayerViewModel

    let chooseRecording: () -> Void
    let addCharacter: () -> Void

    var body: some View {
        Form {
            if model.player?.supportsRecording == true {
                Section("Recorded Motion") {
                    Button("Open Recording…", action: chooseRecording)
                    if model.recording != nil {
                        Button("Add Character…", action: addCharacter)
                        if model.characters.count > 1 {
                            Picker("Character", selection: Binding(get: { model.selectedCharacter }, set: {
                                if let id = $0 { model.selectCharacter(id) }
                            })) {
                                ForEach(model.characters) { choice in
                                    Text(choice.player.name).tag(Optional(choice.id))
                                }
                            }
                        }
                    }
                }
            }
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
            ForEach(model.groups) { group in
                Section(group.number.map { "Body Slot \($0)" } ?? "Parts") {
                    if group.number != nil {
                        if let confidence = model.confidence(in: group) {
                            LabeledContent("Confidence", value: confidence.formatted(.number.precision(.fractionLength(3))))
                        } else {
                            LabeledContent("Detection", value: "Absent")
                        }
                    }
                    ForEach(group.rows) { row in
                        Toggle(row.part.name, isOn: Binding(get: { row.visible }, set: { model.setPart(row.id, visible: $0) }))
                            .toggleStyle(.checkbox)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
