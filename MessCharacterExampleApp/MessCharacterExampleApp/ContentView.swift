//
//  ContentView.swift
//  MessCharacterExampleApp
//
//  Created by Jason VanCleave on 11/28/26.
//

import SwiftUI
import UniformTypeIdentifiers
import CharacterExportPlayer

@MainActor
struct ContentView: View {
    @State private var model = PlayerViewModel()
    private enum FileAction { case open, recording }
    @State private var action = FileAction.open
    @State private var choosingFile = false

    var body: some View {
        Group {
            if let example = model.example {
                HSplitView {
                    VStack(alignment: .leading) {
                        List(selection: Binding(get: { model.sidebarSelection }, set: { url in
                            if let item = model.library.first(where: { $0.url == url }) { model.selectModel(item) }
                        })) {
                            ForEach([true, false], id: \.self) { shipped in
                                Section(shipped ? "Included Models" : "Imported Models") {
                                    ForEach(model.library.filter {
                                        $0.shipped == shipped && (model.pendingImportURL == nil || $0.url != model.pendingModelURL)
                                    }) { item in
                                        ModelSidebarRow(
                                            item: item,
                                            isOpening: model.pendingModelURL == item.url,
                                            onDelete: shipped ? nil : { Task { await model.deleteModel(item) } },
                                            deleteDisabled: model.deletingModelURL != nil
                                        )
                                        .tag(item.url)
                                    }
                                    if !shipped, let source = model.pendingImportURL {
                                        ModelSidebarRow(item: LibraryModel(url: source, shipped: false), isOpening: true)
                                            .selectionDisabled()
                                    }
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Button("Import USDZ…", systemImage: "plus") { choose(.open) }
                            Button("Show Models Folder", systemImage: "folder") {
                                NSWorkspace.shared.open(model.modelsFolder)
                            }
                        }.padding(10)
                    }
                    .frame(minWidth: 155, idealWidth: 190, maxWidth: 280)
                    playerArea
                    if model.player != nil {
                        PlayerInspector(model: model, chooseRecording: { choose(.recording) })
                            .frame(minWidth: model.materialRegions.isEmpty ? 220 : 280,
                                   idealWidth: model.materialRegions.isEmpty ? 260 : 300, maxWidth: 360)
                    }
                }
                .task(id: example) { await model.observeLibrary(example) }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Player Examples").font(.largeTitle)
                    ForEach(PlayerExample.allCases) { example in
                        Button(example.rawValue) { model.navigate(example) }
                            .controlSize(.large)
                    }
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 860, minHeight: 480)
        .navigationTitle(model.example?.rawValue ?? "Character Player")
        .toolbar {
            if model.example != nil {
                ToolbarItem(placement: .navigation) {
                    Button("Examples", systemImage: "chevron.left") { model.navigate(nil) }
                }
                ToolbarItem {
                    Button("Import USDZ…", systemImage: "square.and.arrow.down") { choose(.open) }
                        .keyboardShortcut("o")
                }
            }
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: action == .recording ? [UTType(filenameExtension: "bin") ?? .data] : [.usdz]) { result in
            switch result {
            case .success(let url):
                switch action {
                case .open: model.importModel(url)
                case .recording: model.openRecording(url)
                }
            case .failure(let error): model.filePickerFailed(error, choosingRecording: action == .recording)
            }
        }
        .onOpenURL { url in
            if url.isFileURL, url.pathExtension.lowercased() == "usdz" { model.importModel(url, in: .usdz) }
        }
        .alert("Couldn’t Open Export", isPresented: Binding(
            get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } }
        )) {} message: { Text(model.errorMessage ?? "") }
        .alert("Couldn’t Delete Model", isPresented: Binding(
            get: { model.deletionErrorMessage != nil }, set: { if !$0 { model.deletionErrorMessage = nil } }
        )) {} message: { Text(model.deletionErrorMessage ?? "") }
        .onDisappear { model.close() }
    }

    private var playerArea: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(white: 0.12)
                if let player = model.player {
                    GeometryReader { area in
                        let size = area.size
                        let aspect = model.sourceCamera ? player.sourceAspectRatio.map { CGFloat($0) } : nil
                        PlayerViewport(player: player, controls: model)
                            .frame(width: aspect.map { min(size.width, size.height * $0) } ?? size.width,
                                   height: aspect.map { min(size.height, size.width / $0) } ?? size.height)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else if !model.opening {
                    ContentUnavailableView {
                        Label("Choose a model", systemImage: "figure.stand")
                    } description: {
                        Text("Select a model in the sidebar or import a USDZ.")
                    } actions: {
                        Button("Import USDZ…") { choose(.open) }
                    }
                    .environment(\.colorScheme, .dark)
                }
                if model.opening, model.pendingModelURL == nil, model.pendingImportURL == nil {
                    ProgressView().controlSize(.large)
                }
            }
            if model.duration > 0 {
                Transport(model: model, duration: model.duration)
                    .padding(12)
            }
        }
        .frame(minWidth: 390, maxWidth: .infinity, maxHeight: .infinity)
    }

    private func choose(_ action: FileAction) {
        self.action = action
        choosingFile = true
    }
}
