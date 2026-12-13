import AVFoundation
import SwiftUI
import UIKit
import Observation

/// 動画の再生・タイムライン・書き出しの状態
@Observable
final class VideoComposerModel {
    static let fadeDuration = 0.3
    static let minimumRange = 0.5

    @ObservationIgnored let player = AVPlayer()

    private(set) var url: URL?
    private(set) var duration: Double = 0
    private(set) var currentTime: Double = 0
    private(set) var isPlaying = false
    private(set) var stickerIn: Double = 0
    private(set) var stickerOut: Double = 0
    var fade = true
    private(set) var thumbnails: [UIImage] = []
    /// 回転を反映した動画のサイズ
    private(set) var videoSize = CGSize(width: 1080, height: 1920)
    var isLoading = false
    private(set) var isExporting = false
    private(set) var exportedURL: URL?
    private(set) var exportedKey: String?
    var errorMessage: String?

    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    init() {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30),
                                                      queue: .main) { [weak self] time in
            guard let self, time.seconds.isFinite, self.isPlaying else { return }
            self.currentTime = time.seconds
        }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification,
                                                             object: nil, queue: .main) { [weak self] note in
            guard let self, (note.object as? AVPlayerItem) === self.player.currentItem else { return }
            self.isPlaying = false
            self.currentTime = self.duration
        }
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    var hasVideo: Bool { url != nil }
    var isPortrait: Bool { videoSize.height >= videoSize.width }

    // MARK: - 読み込み

    @MainActor
    func load(url: URL) async {
        isLoading = true
        defer { isLoading = false }
        pause()

        let asset = AVURLAsset(url: url)
        do {
            let seconds = try await asset.load(.duration).seconds
            guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                errorMessage = "動画を読み込めませんでした"
                return
            }
            let natural = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let rect = CGRect(origin: .zero, size: natural).applying(transform)

            self.url = url
            duration = seconds
            videoSize = CGSize(width: abs(rect.width), height: abs(rect.height))
            stickerIn = 0
            stickerOut = seconds
            currentTime = 0
            exportedURL = nil
            exportedKey = nil
            thumbnails = []
            player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
            thumbnails = await Self.makeThumbnails(asset: asset, duration: seconds, count: 10)
        } catch {
            errorMessage = "動画を読み込めませんでした"
        }
    }

    private static func makeThumbnails(asset: AVAsset, duration: Double, count: Int) async -> [UIImage] {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 240, height: 240)
        var images: [UIImage] = []
        for i in 0..<count {
            let time = CMTime(seconds: duration * (Double(i) + 0.5) / Double(count), preferredTimescale: 600)
            if let result = try? await generator.image(at: time) {
                images.append(UIImage(cgImage: result.image))
            }
        }
        return images
    }

    // MARK: - 再生

    func togglePlay() {
        if isPlaying {
            pause()
        } else {
            if currentTime >= duration - 0.05 { seek(to: 0) }
            player.play()
            isPlaying = true
        }
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func seek(to time: Double) {
        let clamped = min(max(0, time), duration)
        currentTime = clamped
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }

    // MARK: - ステッカーの表示時間

    func setIn(_ time: Double) {
        stickerIn = min(max(0, time), max(0, stickerOut - Self.minimumRange))
    }

    func setOut(_ time: Double) {
        stickerOut = max(min(duration, time), min(duration, stickerIn + Self.minimumRange))
    }

    /// プレビュー用のステッカーの透明度（書き出しと同じルール）
    func stickerOpacity(at time: Double) -> Double {
        guard time >= stickerIn, time <= stickerOut else { return 0 }
        guard fade else { return 1 }
        let ramp = min(Self.fadeDuration, (stickerOut - stickerIn) / 2)
        guard ramp > 0 else { return 1 }
        let fadeIn = stickerIn <= 0.01 ? 1 : min(1, (time - stickerIn) / ramp)
        let fadeOut = stickerOut >= duration - 0.01 ? 1 : min(1, (stickerOut - time) / ramp)
        return max(0, min(fadeIn, fadeOut))
    }

    // MARK: - 書き出し

    func exportKey(style: OverlayStyle) -> String {
        "\(url?.lastPathComponent ?? "")|\(stickerIn)|\(stickerOut)|\(fade)|\(style.hashValue)"
    }

    func isExportCurrent(style: OverlayStyle) -> Bool {
        exportedURL != nil && exportedKey == exportKey(style: style)
    }

    @MainActor
    func export(run: RunSnapshot, style: OverlayStyle) async {
        guard let url else { return }
        pause()
        isExporting = true
        defer { isExporting = false }

        let renderer = ImageRenderer(content:
            OverlayCanvas(run: run, photo: nil, style: style, size: videoSize)
        )
        renderer.scale = 1
        renderer.isOpaque = false
        guard let overlay = renderer.cgImage else {
            errorMessage = "ステッカーの作成に失敗しました"
            return
        }

        do {
            let output = try await VideoExporter.export(input: url, overlay: overlay, renderSize: videoSize,
                                                        start: stickerIn, end: stickerOut, fade: fade)
            exportedURL = output
            exportedKey = exportKey(style: style)
        } catch {
            errorMessage = "動画の書き出しに失敗しました（\(error.localizedDescription)）"
        }
    }
}
