import CharacterExportPlayer
import SwiftUI

@MainActor
struct PlayerInspector: View {
    @Bindable var model: PlayerViewModel

    let chooseRecording: () -> Void

    var body: some View {
        Form {
            if model.example == .swap {
                Section("Recorded Motion") {
                    Button("Open Recording…", action: chooseRecording)
                }
            }
            Section("Appearance") {
                Picker("Display", selection: Binding(get: { model.displayMode }, set: { model.setDisplayMode($0) })) {
                    Text("SHADED").accessibilityLabel("Shaded").tag(PlayerViewModel.DisplayMode.shaded)
                    Text("WIREFRAME").accessibilityLabel("Wireframe").tag(PlayerViewModel.DisplayMode.wireframe)
                    if !model.materialRegions.isEmpty {
                        Text("REGION COLORS").tag(PlayerViewModel.DisplayMode.regionColors)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(model.materialRegions.isEmpty ? .regular : .small)
                .labelsHidden()
            }
            if model.displayMode == .regionColors {
                Section("Material Regions") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .leading), count: 2), spacing: 2) {
                        ForEach(model.materialRegions) { region in
                            regionKey(region)
                        }
                    }
                }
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
            if let scene = model.player?.captureScene {
                Section("MOCAP Bodies") {
                    let confidence = model.sceneConfidenceCutoff.formatted(.number.precision(.fractionLength(2)))
                    Slider(value: Binding(
                        get: { model.sceneConfidenceCutoff },
                        set: { model.setSceneFilters(confidenceCutoff: $0, bodyLimit: model.sceneBodyLimit) }
                    ), in: 0...1, step: 0.05) {
                        Text("Confidence \(confidence)")
                    }
                    .accessibilityLabel("Confidence")
                    .accessibilityValue(confidence)

                    if scene.slots.count > 1 {
                        Slider(value: Binding(
                            get: { Double(model.sceneBodyLimit) },
                            set: { model.setSceneFilters(confidenceCutoff: model.sceneConfidenceCutoff, bodyLimit: Int($0.rounded())) }
                        ), in: 1...Double(CaptureScene.maximumBodySlots), step: 1) {
                            Text("Bodies \(model.sceneBodyLimit)")
                        }
                        .accessibilityLabel("Bodies")
                        .accessibilityValue(String(model.sceneBodyLimit))
                    } else {
                        LabeledContent("Bodies", value: "1")
                    }
                }
            }
            ForEach(model.groups) { group in
                if let number = group.number {
                    DisclosureGroup("Body Slot \(number)") {
                        VStack(alignment: .leading) {
                            if let confidence = model.confidence(in: group) {
                                LabeledContent("Confidence", value: confidence.formatted(.number.precision(.fractionLength(3))))
                            } else {
                                LabeledContent("Detection", value: "Absent")
                            }
                            partRows(in: group)
                        }
                        .padding(.leading)
                    }
                } else {
                    Section("Parts") {
                        partRows(in: group)
                    }
                }
            }
            .id(model.selectedURL)
        }
        .formStyle(.grouped)
    }

    private func partRows(in group: PlayerViewModel.PartGroup) -> some View {
        ForEach(group.rows) { row in
            Toggle(row.part.name, isOn: Binding(get: { row.visible }, set: { model.setPart(row.id, visible: $0) }))
                .toggleStyle(.checkbox)
        }
    }

    private func regionKey(_ region: ExportMaterialRegion) -> some View {
        let color = region.color
        let selected = model.focusedRegion == region.id
        return Button {
            model.toggleRegionFocus(region.id)
        } label: {
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(.sRGB, red: Double((color >> 16) & 255) / 255,
                                green: Double((color >> 8) & 255) / 255, blue: Double(color & 255) / 255))
                    .frame(width: 11, height: 11)
                    .accessibilityHidden(true)
                Text(region.name)
                    .lineLimit(2)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .font(.caption)
            .frame(minHeight: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
