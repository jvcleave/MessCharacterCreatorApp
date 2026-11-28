import CharacterExportPlayer
import Foundation
import Observation
import OSLog

@MainActor @Observable
final class PlayerViewModel {
    private static let importLogger = Logger(subsystem: "com.jvclabs.MessCharacterExampleApp", category: "Import")

    struct Row: Identifiable {
        let part: ExportPart
        var visible: Bool
        var id: String { part.id }
    }

    struct CharacterChoice: Identifiable {
        let url: URL
        var id: URL { url }
        let player: CharacterPlayer
    }

    struct PartGroup: Identifiable {
        let id: String
        let number: Int?
        var rows: [Row]
    }

    private(set) var player: CharacterPlayer?
    private(set) var characters: [CharacterChoice] = []
    private(set) var selectedCharacter: URL?
    private(set) var example: PlayerExample?
    private(set) var library: [LibraryModel] = []
    private(set) var selectedURL: URL?
    private var pendingModelURL: URL?
    var sidebarSelection: URL? { pendingModelURL ?? selectedURL }
    private let files: AppFiles
    init(files: AppFiles = .shared) { self.files = files }
    var modelsFolder: URL { files.imported }
    private(set) var recording: RecordedMotion?
    private(set) var groups: [PartGroup] = []

    private(set) var opening = false
    var errorMessage: String?
    private(set) var playing = false
    var loop = true
    private(set) var seconds: Double = 0
    private(set) var duration: Double = 0
    private(set) var wireframe = false
    var sourceCamera = false {
        didSet { if sourceCamera != oldValue { updateViewportCamera?() } }
    }
    var follow = false {
        didSet { if follow != oldValue { updateViewportCamera?() } }
    }
    var yaw: Double = 0 {
        didSet { if yaw != oldValue { updateViewportCamera?() } }
    }
    var tilt: Double = 0 {
        didSet { if tilt != oldValue { updateViewportCamera?() } }
    }
    var lift: Double = 0 {
        didSet { if lift != oldValue { updateViewportCamera?() } }
    }
    var zoom: Double = 1 {
        didSet { if zoom != oldValue { updateViewportCamera?() } }
    }

    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var playback: Task<Void, Never>?
    @ObservationIgnored private var clockStart: TimeInterval = 0
    @ObservationIgnored var updateViewportCamera: (() -> Void)?

    func navigate(_ destination: PlayerExample?) {
        close()
        errorMessage = nil
        library = []
        example = destination
    }

    func observeLibrary(_ destination: PlayerExample) async {
        do {
            let changes = try await files.changes()
            var initial = true
            for await _ in changes {
                let items = try await files.models(for: destination.kind)
                try Task.checkCancellation()
                guard example == destination else { return }
                library = items
                if let selectedURL, !items.contains(where: { $0.url == selectedURL }) {
                    close()
                }
                characters.removeAll { choice in !items.contains { $0.url == choice.url } }
                if initial, selectedURL == nil, !opening, let first = items.first(where: { $0.shipped }) {
                    selectModel(first)
                }
                initial = false
            }
        } catch {
            if !Task.isCancelled, example == destination { errorMessage = error.localizedDescription }
        }
    }

    func selectModel(_ item: LibraryModel) {
        guard let example, item.url != pendingModelURL else { return }
        if item.url == selectedURL {
            if opening {
                loading?.cancel()
                loading = nil
                pendingModelURL = nil
                opening = false
            }
            return
        }
        if example == .swap, recording != nil {
            if let choice = characters.first(where: { $0.url == item.url }) { selectCharacter(choice.id) }
            else { addCharacter(item.url) }
            return
        }
        load(selecting: item.url) { [weak self] in
            let opened = try await CharacterPlayer.open(item.url)
            try await self?.present(opened, url: item.url, in: example)
        }
    }

    func filePickerFailed(_ error: Error, choosingRecording: Bool) {
        let stage = choosingRecording ? "Choose recording" : "Choose USDZ"
        Self.logImportFailure(error, stage: stage, viewer: example)
        errorMessage = error.localizedDescription
    }

    func importModel(_ url: URL, detectExample: Bool = false) {
        var stage = "Open source USDZ"
        var viewer = detectExample ? nil : example
        load(logFailure: { error in
            Self.logImportFailure(error, stage: stage, viewer: viewer, url: url)
        }) { [weak self] in
            let candidate = try await CharacterPlayer.open(url)
            try Task.checkCancellation()
            guard let self else { return }
            let detected: PlayerExample = candidate.captureScene != nil ? .scene : (candidate.duration > 0 ? .baked : .still)
            let destination = detectExample ? detected : example ?? detected
            viewer = destination
            stage = "Validate USDZ compatibility (detected \(detected.rawValue))"
            try validate(candidate, in: destination)
            stage = "Copy USDZ into the model library"
            let item = try await files.importModel(url, kind: destination.kind)
            try Task.checkCancellation()
            stage = "Open the library copy of the USDZ"
            let opened = try await CharacterPlayer.open(item.url)
            try Task.checkCancellation()
            stage = "Present imported USDZ"
            example = destination
            if destination == .swap, let recording {
                try await opened.useRecording(recording, at: player?.time ?? 0)
                let choice = CharacterChoice(url: item.url, player: opened)
                try await activate(choice, recording: recording)
                characters.append(choice)
            } else {
                try await present(opened, url: item.url, in: destination)
            }
        }
    }

    private func validate(_ opened: CharacterPlayer, in example: PlayerExample) throws {
        let valid: Bool
        switch example {
        case .still: valid = opened.captureScene == nil && opened.duration == 0
        case .baked: valid = opened.captureScene == nil && opened.duration > 0
        case .swap: valid = opened.supportsRecording
        case .scene: valid = opened.captureScene != nil
        }
        if !valid { throw ExportPlayerError.invalid("Choose a compatible USDZ for " + example.rawValue + ".") }
    }

    private func present(_ opened: CharacterPlayer, url: URL, in destination: PlayerExample) async throws {
        try validate(opened, in: destination)
        var motion: RecordedMotion?
        if destination == .swap, let url = try await files.recordingURL() {
            let sample = try await RecordedMotion.open(url)
            try await opened.useRecording(sample)
            motion = sample
        }
        try Task.checkCancellation()
        pause()
        recording = motion
        characters = motion == nil ? [] : [CharacterChoice(url: url, player: opened)]
        selectedCharacter = characters.first?.id
        selectedURL = url
        wireframe = false
        mount(opened)
        sourceCamera = opened.hasSourceCamera
        resetView()
    }

    func openRecording(_ url: URL) {
        guard let player, let selectedURL else { return }
        var stage = "Open recording"
        let viewer = example
        load(logFailure: { error in
            Self.logImportFailure(error, stage: stage, viewer: viewer, url: url)
        }) { [weak self] in
            let motion = try await RecordedMotion.open(url)
            stage = "Apply recording to the model"
            try await player.useRecording(motion)
            try Task.checkCancellation()
            guard let self else { return }
            pause()
            player.seek(to: 0)
            recording = motion
            let choice = CharacterChoice(url: selectedURL, player: player)
            characters = [choice]
            selectedCharacter = choice.id
            sourceCamera = true
            mount(player)
        }
    }

    func addCharacter(_ url: URL) {
        guard let recording else { return }
        load(selecting: url) { [weak self] in
            let opened = try await CharacterPlayer.open(url)
            try await opened.useRecording(recording, at: self?.player?.time ?? 0)
            let choice = CharacterChoice(url: url, player: opened)
            try await self?.activate(choice, recording: recording)
            try Task.checkCancellation()
            self?.characters.append(choice)
        }
    }

    func selectCharacter(_ id: URL) {
        guard let recording, let choice = characters.first(where: { $0.id == id }) else { return }
        load(selecting: id) { [weak self] in
            try await self?.activate(choice, recording: recording)
        }
    }

    private func activate(_ choice: CharacterChoice, recording: RecordedMotion) async throws {
        guard let previous = player, previous !== choice.player else { return }
        repeat {
            try await choice.player.seekRecording(to: previous.time)
        } while choice.player.displayedRecordingFrame != recording.frame(at: previous.time)
        try Task.checkCancellation()
        selectedCharacter = choice.id
        selectedURL = choice.url
        mount(choice.player)
    }

    private func mount(_ opened: CharacterPlayer) {
        opened.setWireframe(wireframe)
        player = opened
        func rows(_ parts: [ExportPart]) -> [Row] {
            parts.map { Row(part: $0, visible: !opened.hiddenParts.contains($0.id)) }
        }
        groups = opened.captureScene?.slots.map { PartGroup(id: $0.id, number: $0.number, rows: rows($0.parts)) }
            ?? [PartGroup(id: "", number: nil, rows: rows(opened.parts))]
        seconds = opened.time
        duration = opened.duration
    }

    private static func logImportFailure(_ error: Error, stage: String, viewer: PlayerExample?, url: URL? = nil) {
        let failure = error as NSError
        let viewerName = viewer?.rawValue ?? "automatic viewer selection"
        importLogger.error("""
            \(stage, privacy: .public) failed in \(viewerName, privacy: .public) \
            with \(failure.domain, privacy: .public) code \(failure.code, privacy: .public). \
            File \(url?.path ?? "unavailable", privacy: .private). \(String(describing: failure), privacy: .private)
            """)
    }

    private func load(
        selecting url: URL? = nil,
        logFailure: (@MainActor (Error) -> Void)? = nil,
        _ operation: @escaping @MainActor () async throws -> Void
    ) {
        loading?.cancel()
        pendingModelURL = url
        opening = true
        errorMessage = nil
        loading = Task { [weak self] in
            do { try await operation() }
            catch {
                guard !Task.isCancelled else { return }
                logFailure?(error)
                self?.errorMessage = error.localizedDescription
            }
            guard !Task.isCancelled else { return }
            self?.pendingModelURL = nil
            self?.opening = false
            self?.loading = nil
        }
    }

    func confidence(in group: PartGroup) -> Float? {
        player?.captureScene?.confidence(of: group.id, at: seconds)
    }

    func setPart(_ id: String, visible: Bool) {
        guard let group = groups.firstIndex(where: { group in group.rows.contains { $0.id == id } }),
              let row = groups[group].rows.firstIndex(where: { $0.id == id }) else { return }
        groups[group].rows[row].visible = visible
        player?.setVisible(visible, partID: id)
    }

    func setWireframe(_ value: Bool) {
        wireframe = value
        player?.setWireframe(value)
    }

    var frameNumber: Int? {
        recording?.frame(at: seconds) ?? player?.captureScene?.frame(at: seconds)
    }

    func seekFrame(_ frame: Int) {
        guard let rate = recording?.frameRate ?? player?.captureScene?.frameRate else { return }
        pause()
        seek(Double(frame) / rate)
    }

    func seek(_ value: Double) {
        guard let player else { return }
        player.seek(to: value)
        player.synchronizeAudio(playing: playing, discontinuity: true)
        seconds = player.time
        clockStart = ProcessInfo.processInfo.systemUptime - seconds
        if follow { updateViewportCamera?() }
    }

    func togglePlayback() {
        guard let player, player.duration > 0 else { return }
        if playing { pause(); return }
        if seconds >= player.duration { seek(0) }
        clockStart = ProcessInfo.processInfo.systemUptime - seconds
        playing = true
        player.synchronizeAudio(playing: true, discontinuity: true)
        playback = Task { [weak self] in
            var lastPublication = -Double.infinity
            while !Task.isCancelled {
                guard let self, let player = self.player else { return }
                let now = ProcessInfo.processInfo.systemUptime
                var time = now - clockStart
                let wrapped = time >= player.duration
                if wrapped {
                    guard loop else { seek(player.duration); pause(); return }
                    time.formTruncatingRemainder(dividingBy: player.duration)
                    clockStart = now - time
                }
                player.seek(to: time)
                player.synchronizeAudio(playing: true, discontinuity: wrapped)
                if follow { updateViewportCamera?() }
                if now - lastPublication >= 1.0 / 15 {
                    seconds = player.time
                    lastPublication = now
                }
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            }
        }
    }

    func pause() {
        playback?.cancel()
        playback = nil
        playing = false
        player?.synchronizeAudio(playing: false)
        seconds = player?.time ?? 0
    }

    func close() {
        loading?.cancel()
        loading = nil
        opening = false
        pause()
        player = nil
        selectedURL = nil
        pendingModelURL = nil
        recording = nil
        characters = []
        selectedCharacter = nil
        groups = []
        seconds = 0
        duration = 0
    }

    func frameAll() {
        follow = false
        zoom = 1
        lift = 0
    }

    func resetView() {
        frameAll()
        tilt = 0
        yaw = 0
    }

    isolated deinit {
        loading?.cancel()
        playback?.cancel()
    }
}
