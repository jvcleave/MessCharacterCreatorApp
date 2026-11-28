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
    private enum FileAction { case open, recording, addCharacter }
    @State private var action = FileAction.open
    @State private var choosingFile = false

    var body: some View {
        HSplitView {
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
                            Label("Open a Creator export", systemImage: "figure.stand")
                        } description: {
                            Text("Choose a rigged or animated USDZ.")
                        } actions: {
                            Button("Open USDZ…") { choose(.open) }
                        }
                        .environment(\.colorScheme, .dark)
                    }
                    if model.opening { ProgressView().controlSize(.large) }
                }
                if model.duration > 0 {
                    Transport(model: model, duration: model.duration)
                        .padding(12)
                }
            }
            .frame(minWidth: 390, maxWidth: .infinity, maxHeight: .infinity)
            if model.player != nil {
                PlayerInspector(model: model, chooseRecording: { choose(.recording) }, addCharacter: { choose(.addCharacter) })
                    .frame(minWidth: 230, idealWidth: 270, maxWidth: 360)
            }
        }
        .frame(minWidth: 680, minHeight: 460)
        .navigationTitle(model.player?.name ?? "Character Player")
        .toolbar {
            Button("Open USDZ…", systemImage: "folder") { choose(.open) }
                .keyboardShortcut("o")
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: action == .recording ? [UTType(filenameExtension: "bin") ?? .data] : [.usdz]) { result in
            switch result {
            case .success(let url):
                switch action {
                case .open: model.open(url)
                case .recording: model.openRecording(url)
                case .addCharacter: model.addCharacter(url)
                }
            case .failure(let error): model.errorMessage = error.localizedDescription
            }
        }
        .onOpenURL { url in
            if url.isFileURL, url.pathExtension.lowercased() == "usdz" { model.open(url) }
        }
        .alert("Couldn’t Open Export", isPresented: Binding(
            get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } }
        )) {} message: { Text(model.errorMessage ?? "") }
        .onDisappear { model.close() }
    }

    private func choose(_ action: FileAction) {
        self.action = action
        choosingFile = true
    }
}
