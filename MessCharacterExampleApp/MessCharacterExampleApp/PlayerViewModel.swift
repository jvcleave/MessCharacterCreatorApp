import CharacterExportPlayer
import Foundation
import Observation

@MainActor @Observable
final class PlayerViewModel {
    struct Row: Identifiable {
        let part: ExportPart
        var visible: Bool
        var id: String { part.id }
    }

    private(set) var player: CharacterPlayer?
    private(set) var rows: [Row] = []
    private(set) var opening = false
    var errorMessage: String?
    private(set) var playing = false
    var loop = true
    private(set) var seconds: Double = 0
    private(set) var wireframe = false
    var sourceCamera = false
    var follow = false
    var yaw: Double = 0
    var tilt: Double = 0
    var lift: Double = 0
    var zoom: Double = 1

    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var playback: Task<Void, Never>?
    @ObservationIgnored private var clockStart: TimeInterval = 0
    @ObservationIgnored var updateFollowCamera: (() -> Void)?

    func open(_ url: URL) {
        loading?.cancel()
        opening = true
        errorMessage = nil
        loading = Task { [weak self] in
            do {
                let opened = try await CharacterPlayer.open(url)
                try Task.checkCancellation()
                guard let self else { return }
                pause()
                player = opened
                rows = opened.parts.map { Row(part: $0, visible: true) }
                seconds = 0
                wireframe = false
                sourceCamera = opened.hasSourceCamera
                resetView()
                opening = false
                loading = nil
            } catch {
                guard !Task.isCancelled, let self else { return }
                opening = false
                errorMessage = error.localizedDescription
                loading = nil
            }
        }
    }

    func setPart(_ id: String, visible: Bool) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].visible = visible
        player?.setVisible(visible, partID: id)
    }

    func setWireframe(_ value: Bool) {
        wireframe = value
        player?.setWireframe(value)
    }

    func seek(_ value: Double) {
        guard let player else { return }
        player.seek(to: value)
        seconds = player.time
        clockStart = ProcessInfo.processInfo.systemUptime - seconds
        if follow { updateFollowCamera?() }
    }

    func togglePlayback() {
        guard let player, player.duration > 0 else { return }
        if playing { pause(); return }
        if seconds >= player.duration { seek(0) }
        clockStart = ProcessInfo.processInfo.systemUptime - seconds
        playing = true
        playback = Task { [weak self] in
            var lastPublication = -Double.infinity
            while !Task.isCancelled {
                guard let self else { return }
                let now = ProcessInfo.processInfo.systemUptime
                var time = now - clockStart
                if time >= player.duration {
                    guard loop else { seek(player.duration); pause(); return }
                    time.formTruncatingRemainder(dividingBy: player.duration)
                    clockStart = now - time
                }
                player.seek(to: time)
                if follow { updateFollowCamera?() }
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
        seconds = player?.time ?? 0
    }

    func close() {
        loading?.cancel()
        loading = nil
        opening = false
        pause()
        player = nil
        rows = []
        seconds = 0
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
