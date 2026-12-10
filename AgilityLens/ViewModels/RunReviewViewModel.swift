import AVFoundation
import Foundation
import Observation

enum ReviewTab: String, CaseIterable, Identifiable {
    case obstacles = "Obstacles"
    case coach = "Coach"

    var id: String { rawValue }
}

@Observable
@MainActor
final class RunReviewViewModel {
    let run: AgilityRun
    let player: AVPlayer

    var selectedTab: ReviewTab = .obstacles
    var isPlaying: Bool = false
    var currentTime: Double = 0.0
    var duration: Double = 1.0
    var playbackSpeed: Double = 1.0
    var selectedObstacleID: UUID?
    var isVideoMissing: Bool = false

    static let availableSpeeds: [Double] = [0.25, 0.5, 1.0]

    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?

    init(run: AgilityRun) {
        self.run = run
        let videoURL = run.videoURL
        if FileManager.default.fileExists(atPath: videoURL.path) {
            let item = AVPlayerItem(url: videoURL)
            item.audioTimePitchAlgorithm = .timeDomain
            self.player = AVPlayer(playerItem: item)
            self.isVideoMissing = false
        } else {
            self.player = AVPlayer()
            self.isVideoMissing = true
        }

        configureObservers()
        loadDuration()
    }

    func cleanup() {
        player.pause()
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    private func configureObservers() {
        let interval = CMTime(seconds: 0.05, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let sec = time.seconds
                if sec.isFinite {
                    self.currentTime = max(0, sec)
                }
                self.isPlaying = self.player.rate > 0.01
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isPlaying = false
            }
        }
    }

    private func loadDuration() {
        guard let asset = player.currentItem?.asset else { return }
        Task {
            if let loadedDuration = try? await asset.load(.duration),
               loadedDuration.seconds.isFinite,
               loadedDuration.seconds > 0 {
                self.duration = loadedDuration.seconds
            }
        }
    }

    func togglePlayPause() {
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            if currentTime >= duration - 0.05 {
                seek(to: 0, autoPlay: true)
            } else {
                player.defaultRate = Float(playbackSpeed)
                player.rate = Float(playbackSpeed)
                isPlaying = true
            }
        }
    }

    func setSpeed(_ speed: Double) {
        playbackSpeed = speed
        player.defaultRate = Float(speed)
        if isPlaying {
            player.rate = Float(speed)
        }
    }

    func step(by deltaSeconds: Double) {
        let target = min(max(0, currentTime + deltaSeconds), duration)
        seek(to: target, autoPlay: false)
    }

    func seek(to seconds: Double, autoPlay: Bool? = nil) {
        let clamped = min(max(0, seconds), max(duration, 0.1))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        currentTime = clamped
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let shouldPlay = autoPlay ?? self.isPlaying
                if shouldPlay {
                    self.player.defaultRate = Float(self.playbackSpeed)
                    self.player.rate = Float(self.playbackSpeed)
                    self.isPlaying = true
                } else {
                    self.player.pause()
                    self.isPlaying = false
                }
            }
        }
    }

    /// Tapping an obstacle seeks to max(0, startSec - 1.0) and switches to 0.25x slow motion for visual verification.
    func jumpToObstacle(_ obstacle: ObstacleResult) {
        selectedObstacleID = obstacle.id
        playbackSpeed = 0.25
        player.defaultRate = 0.25
        let target = max(0, obstacle.startSec - 1.0)
        seek(to: target, autoPlay: true)
    }

    /// Tapping a coaching timestamp chip jumps directly to that moment (preserving current speed or playing at 0.5x if paused).
    func jumpToTimestamp(_ timestampSec: Double) {
        seek(to: max(0, timestampSec), autoPlay: true)
    }
}
