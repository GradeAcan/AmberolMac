import SwiftUI
import AppKit

struct ContentView: View {
    let appDelegate: FollowURL
    @StateObject private var engine = AudioEngine()
    
    @State private var isTargeted = false

    var body: some View {
        ZStack {
            if let art = engine.currentSong?.artwork {
                Image(nsImage: art)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .blur(radius: 40)
                    .opacity(0.5)
            } else {
                LinearGradient(colors: [.black, Color(nsColor: .windowBackgroundColor)], startPoint: .top, endPoint: .bottom)
            }

            HStack(spacing: 0) {
                // Playlist à gauche
                VStack(alignment: .leading, spacing: 8) {
                    Text("Playlist")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.horizontal, 16)
                        .padding(.top, 16)

                    List(Array(engine.playlist.enumerated()), id: \.offset) { index, song in
                        HStack(spacing: 10) {
                            if let art = song.artwork {
                                Image(nsImage: art)
                                    .resizable()
                                    .frame(width: 32, height: 32)
                                    .cornerRadius(6)
                            } else {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.primary.opacity(0.1))
                                    .frame(width: 32, height: 32)
                                    .overlay(Image(systemName: "music.note").font(.system(size: 12)))
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title)
                                    .font(.system(size: 12, weight: index == engine.currentIndex ? .bold : .medium))
                                    .foregroundColor(index == engine.currentIndex ? .accentColor : .primary)
                                    .lineLimit(1)
                                Text(song.artist)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            engine.currentIndex = index
                        }
                        .padding(.vertical, 2)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
                .frame(width: 240, height: 500)
                .background(Color.black.opacity(0.25))

                Divider().background(Color.white.opacity(0.15))

                // Lecteur principal à droite
                VStack(spacing: 16) {
                    Spacer()

                    ZStack {
                        if let art = engine.currentSong?.artwork {
                            Image(nsImage: art)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .cornerRadius(14)
                                .shadow(color: .black.opacity(0.5), radius: 14, x: 0, y: 6)
                        } else {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.white.opacity(0.1))
                                .overlay(
                                    Image(systemName: "music.note")
                                        .font(.system(size: 50))
                                        .foregroundColor(.white.opacity(0.4))
                                )
                        }
                    }
                    .frame(width: 180, height: 180)

                    VStack(spacing: 4) {
                        Text(engine.currentSong?.title ?? "Aucune piste")
                            .font(.system(size: 15, weight: .bold))
                            .lineLimit(1)

                        Text(engine.currentSong?.artist ?? "Glisse des fichiers ici")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                    .padding(.horizontal)

                    VStack(spacing: 4) {
                        Slider(value: Binding(
                            get: { engine.progress },
                            set: { newValue in engine.seek(to: newValue) }
                        ), in: 0...(engine.duration > 0 ? engine.duration : 1.0))
                        .accentColor(.white)

                        HStack {
                            Text(formatTime(engine.progress))
                            Spacer()
                            Text(formatTime(engine.duration))
                        }
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.white.opacity(0.5))
                    }
                    .padding(.horizontal, 24)

                    // Commandes principales de lecture
                    HStack(spacing: 24) {
                        Button(action: { engine.skipPrevious() }) {
                            Image(systemName: "backward.fill").font(.system(size: 18))
                        }
                        .buttonStyle(.plain)

                        Button(action: { engine.togglePlayPause() }) {
                            Image(systemName: engine.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 40))
                                .foregroundColor(.white)
                        }
                        .buttonStyle(.plain)

                        Button(action: { engine.skipNext() }) {
                            Image(systemName: "forward.fill").font(.system(size: 18))
                        }
                        .buttonStyle(.plain)
                    }

                    // Boutons QoL en bas (Shuffle & Repeat inspirés d'Amberol)
                    HStack(spacing: 20) {
                        Button(action: { engine.toggleShuffle() }) {
                            Image(systemName: "shuffle")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(engine.isShuffle ? .accentColor : .white.opacity(0.6))
                        }
                        .buttonStyle(.plain)

                        Button(action: { engine.cycleRepeatMode() }) {
                            Image(systemName: repeatIconName(for: engine.repeatMode))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(engine.repeatMode != .off ? .accentColor : .white.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.bottom, 8)

                    Spacer()
                }
                .frame(width: 320, height: 500)
            }
        }
        .frame(width: 560, height: 500)
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            var urls: [URL] = []
            let group = DispatchGroup()

            for provider in providers {
                group.enter()
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    if let url = url { urls.append(url) }
                    group.leave()
                }
            }

            group.notify(queue: .main) {
                if !urls.isEmpty {
                    engine.addFiles(urls: urls)
                }
            }
            return true
        }
        .onAppear {
            appDelegate.engine = engine
            appDelegate.engineDidBecomeReady()
        }   
    }

    func formatTime(_ seconds: Double) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }

    func repeatIconName(for mode: RepeatMode) -> String {
        switch mode {
        case .off, .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}
