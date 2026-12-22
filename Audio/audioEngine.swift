import SwiftUI
import AppKit
import AVFoundation
import MediaPlayer

@MainActor
final class AudioEngine: ObservableObject {
    @Published var playlist: [Song] = []
    @Published var currentIndex: Int? = nil {
        didSet {
            if let index = currentIndex, playlist.indices.contains(index) {
                playSong(playlist[index])
            }
        }
    }
    @Published var isPlaying = false
    @Published var progress: Double = 0.0
    @Published var duration: Double = 1.0
    @Published var isReady = false

    @Published var repeatMode: RepeatMode = .off
    @Published var isShuffle = false

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var playerItemObserver: NSObjectProtocol?

    var currentSong: Song? {
        guard let index = currentIndex, playlist.indices.contains(index) else { return nil }
        return playlist[index]
    }

    init() {
        setupRemoteTransportControls()
        isReady = true
    }

    deinit {
        if let observer = timeObserver, let player = player {
            player.removeTimeObserver(observer)
        }
        if let observer = playerItemObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func addFiles(urls: [URL]) {
        Task {
            var loadedSongs: [(url: URL, title: String, artist: String, artworkData: Data?)] = []

            for url in urls {
                let asset = AVURLAsset(url: url)
                var title = url.deletingPathExtension().lastPathComponent
                var artist = "Artiste Inconnu"
                var artworkData: Data? = nil

                do {
                    let metadata = try await asset.load(.metadata)
                    for item in metadata {
                        guard let commonKey = item.commonKey?.rawValue else { continue }
                        if commonKey == "title", let val = try? await item.load(.stringValue) {
                            title = val
                        } else if commonKey == "artist", let val = try? await item.load(.stringValue) {
                            artist = val
                        } else if commonKey == "artwork", let data = try? await item.load(.dataValue) {
                            artworkData = data
                        }
                    }
                } catch {}

                loadedSongs.append((url, title, artist, artworkData))
            }

            let newSongs = loadedSongs.map { item in
                Song(
                    url: item.url,
                    title: item.title,
                    artist: item.artist,
                    artwork: item.artworkData.flatMap { NSImage(data: $0) }
                )
            }

            await MainActor.run {
                let wasEmpty = self.playlist.isEmpty
                self.playlist.append(contentsOf: newSongs)
                if wasEmpty && !self.playlist.isEmpty { //
                    self.currentIndex = 0
                }
            }
        }
    }

    func playSong(_ song: Song) {
        // Nettoyage des observateurs précédents
        if let observer = timeObserver, let player = player {
            player.removeTimeObserver(observer)
            timeObserver = nil
        }

        let asset = AVURLAsset(url: song.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let playerItem = AVPlayerItem(asset: asset)

        if player == nil {
            player = AVPlayer(playerItem: playerItem)
        } else {
            player?.seek(to: .zero)
            player?.replaceCurrentItem(with: playerItem)
        }

        player?.play()
        isPlaying = true

        setupPlayerItemObserver(for: playerItem)

        Task {
            let finalDuration: Double

            do {
                let durationTime = try await asset.load(.duration)
                let seconds = CMTimeGetSeconds(durationTime)

                print("🎵 File:", song.url.lastPathComponent)
                print("🎵 Reported duration:", seconds)

                if durationTime.isNumeric,
                   seconds.isFinite,
                   seconds > 0 {
                    finalDuration = seconds
                } else {
                    finalDuration = 1.0
                }
            } catch {
                finalDuration = 1.0
            }

            await MainActor.run {
                self.duration = finalDuration
                self.updateNowPlayingInfo()
            }

        }

        setupTimeObserver()
        updateNowPlayingInfo()
    }

    private func setupPlayerItemObserver(for item: AVPlayerItem) {
        if let observer = playerItemObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        playerItemObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleTrackFinished()}
        }
    }

    private func handleTrackFinished() {
        switch repeatMode {
        case .one:
            if let song = currentSong {
                playSong(song)
            }
        case .all:
            if isShuffle {
                playRandTrack()
            } else {
                guard let index = currentIndex else { return }
                if index + 1 < playlist.count {
                    currentIndex = index + 1
                } else {
                    currentIndex = 0 // Boucle au début
                }
            }
        case .off:
            if isShuffle {
                playRandTrack()
            } else {
                guard let index = currentIndex else { return }
                if index + 1 < playlist.count {
                    currentIndex = index + 1
                } else {
                    isPlaying = false
                }
            }
        }
    }

    private func playRandTrack() {
        guard !playlist.isEmpty else { return } //continue if playlist is not empty, else return from the function
        if playlist.count == 1 {
            currentIndex = 0
            return
        }
        var nextIndex = Int.random(in: 0..<playlist.count)
        if nextIndex == currentIndex {
            nextIndex = (nextIndex + 1) % playlist.count
        }
        currentIndex = nextIndex
    }


    private func setupTimeObserver() {
        let interval = CMTime(
            seconds: 1,
            preferredTimescale: CMTimeScale(NSEC_PER_SEC)
        )

        timeObserver = player?.addPeriodicTimeObserver(
            forInterval: interval,
            queue: .main
        ) { [weak self] time in
            guard time.isNumeric else { return }

            let currentTime = CMTimeGetSeconds(time)
            guard currentTime.isFinite else { return }

            Task { @MainActor [weak self] in
                guard let self = self else { return }

                self.progress = max(
                    0,
                    min(currentTime, self.duration)
                )

                var nowPlayingInfo =
                    MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]

                nowPlayingInfo[
                    MPNowPlayingInfoPropertyElapsedPlaybackTime
                ] = self.progress

                MPNowPlayingInfoCenter.default().nowPlayingInfo =
                    nowPlayingInfo
            }
        }
    }

    func togglePlayPause() {
        guard let player = player else {
            if let index = currentIndex {
                playSong(playlist[index])
            } else if !playlist.isEmpty {
                currentIndex = 0
            }
            return
        }
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
        updateNowPlayingInfo()
    }

    func seek(to seconds: Double) {
        let targetTime = CMTime(seconds: seconds, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player?.seek(to: targetTime)
    }

    func skipNext() {
        guard !playlist.isEmpty else { return } //if playlist is empty, return, else continue
        if isShuffle {
            playRandTrack()
        } else {
            guard let index = currentIndex else {
                currentIndex = 0
                return
            }
            if index + 1 < playlist.count {
                currentIndex = index + 1
            } else {
                currentIndex = 0
            }
        }
    }

    func skipPrevious() {
        guard !playlist.isEmpty else { return }
        guard let index = currentIndex else {
            currentIndex = 0
            return
        }
        if index > 0 {
            currentIndex = index - 1
        } else {
            currentIndex = playlist.count - 1
        }
    }

    func toggleShuffle() {
        isShuffle.toggle()
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    private func setupRemoteTransportControls() {
        let commandCenter = MPRemoteCommandCenter.shared()

        commandCenter.playCommand.isEnabled = true
        commandCenter.playCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            Task { @MainActor in
                if !self.isPlaying { self.togglePlayPause() }
            }
            return .success
        }

        commandCenter.pauseCommand.isEnabled = true
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            Task { @MainActor in
                if self.isPlaying { self.togglePlayPause() }
            }
            return .success
        }

        commandCenter.togglePlayPauseCommand.isEnabled = true
        commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            Task { @MainActor in
                self.togglePlayPause()
            }
            return .success
        }

        commandCenter.nextTrackCommand.isEnabled = true
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            Task { @MainActor in self.skipNext() }
            return .success
        }

        commandCenter.previousTrackCommand.isEnabled = true
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            Task { @MainActor in self.skipPrevious() }
            return .success
        }

        commandCenter.changePlaybackPositionCommand.isEnabled = true
        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self = self, let positionEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self.seek(to: positionEvent.positionTime) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        var nowPlayingInfo = [String: Any]()
        nowPlayingInfo[MPMediaItemPropertyTitle] = currentSong?.title ?? "AmberolMac"
        nowPlayingInfo[MPMediaItemPropertyArtist] = currentSong?.artist ?? "Artiste Inconnu"
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = progress
        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = duration
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0

        if let artwork = currentSong?.artwork {
            let artworkObj = MPMediaItemArtwork(boundsSize: artwork.size) { _ in artwork }
            nowPlayingInfo[MPMediaItemPropertyArtwork] = artworkObj
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
    }
}
