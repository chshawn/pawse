import AVFoundation
import SwiftUI
import UIKit

/// Lightweight UIViewRepresentable hosting AVPlayerLayer without default AVKit chrome,
/// giving us exact control over slow-mo pills, ±0.25s step buttons, and frame-accurate scrubbing.
struct PlayerLayerContainerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerContainerUIView {
        let view = PlayerContainerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ uiView: PlayerContainerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }

    final class PlayerContainerUIView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

struct AgilityVideoPlayerView: View {
    @Bindable var viewModel: RunReviewViewModel

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if viewModel.isVideoMissing {
                    ContentUnavailableView(
                        "Video File Missing",
                        systemImage: "video.slash",
                        description: Text("The local video file for this run could not be found.")
                    )
                    .background(Color.black)
                    .foregroundStyle(.white)
                } else {
                    PlayerLayerContainerView(player: viewModel.player)
                        .onTapGesture {
                            viewModel.togglePlayPause()
                        }
                }

                // Speed badge overlay in top-right corner when in slow-motion
                if viewModel.playbackSpeed < 1.0 && !viewModel.isVideoMissing {
                    VStack {
                        HStack {
                            Spacer()
                            Text("\(String(format: "%.2gx", viewModel.playbackSpeed)) SLOW-MO")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.ultraThinMaterial, in: Capsule())
                                .foregroundStyle(.yellow)
                        }
                        Spacer()
                    }
                    .padding(10)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .background(Color.black)

            // Controls bar
            VStack(spacing: 8) {
                // Scrubber + timestamp display
                HStack(spacing: 10) {
                    Text(TimeFormatting.formatPlayerTime(viewModel.currentTime))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .frame(width: 68, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { viewModel.currentTime },
                            set: { newValue in
                                viewModel.seek(to: newValue, autoPlay: false)
                            }
                        ),
                        in: 0...max(viewModel.duration, 0.1)
                    )
                    .tint(.accentColor)

                    Text(TimeFormatting.formatPlayerTime(viewModel.duration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 68, alignment: .trailing)
                }

                // Playback + ±0.25s step + speed pills
                HStack(spacing: 10) {
                    Button {
                        viewModel.step(by: -0.25)
                    } label: {
                        Label("-0.25s", systemImage: "gobackward")
                            .font(.caption.weight(.semibold))
                            .labelStyle(.titleOnly)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color(.secondarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.togglePlayPause()
                    } label: {
                        Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                            .frame(width: 36, height: 32)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.step(by: 0.25)
                    } label: {
                        Label("+0.25s", systemImage: "goforward")
                            .font(.caption.weight(.semibold))
                            .labelStyle(.titleOnly)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color(.secondarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    // Speed pills: 0.25x, 0.5x, 1.0x
                    HStack(spacing: 4) {
                        ForEach(RunReviewViewModel.availableSpeeds, id: \.self) { speed in
                            let isSelected = abs(viewModel.playbackSpeed - speed) < 0.01
                            Button {
                                viewModel.setSpeed(speed)
                            } label: {
                                Text(speedLabel(speed))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        isSelected ? Color.accentColor : Color(.secondarySystemFill),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(isSelected ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemBackground))
        }
    }

    private func speedLabel(_ speed: Double) -> String {
        if speed == 1.0 { return "1.0x" }
        if speed == 0.5 { return "0.5x" }
        return "0.25x"
    }
}
