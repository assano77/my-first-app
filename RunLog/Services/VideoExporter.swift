import AVFoundation
import UIKit

/// 動画にステッカー画像を焼き込んで書き出す
enum VideoExporter {
    enum ExportError: LocalizedError {
        case noVideoTrack
        case cannotCreate

        var errorDescription: String? {
            switch self {
            case .noVideoTrack: return "動画が見つかりません"
            case .cannotCreate: return "書き出しの準備に失敗しました"
            }
        }
    }

    /// - Parameters:
    ///   - start, end: ステッカーを表示する時間（秒）
    ///   - fade: フェードイン・アウトするか
    static func export(input: URL, overlay: CGImage, renderSize: CGSize,
                       start: Double, end: Double, fade: Bool) async throws -> URL {
        let asset = AVURLAsset(url: input)
        let duration = try await asset.load(.duration)
        guard let sourceVideo = try await asset.loadTracks(withMediaType: .video).first else {
            throw ExportError.noVideoTrack
        }

        // 1. 映像と音声をコピーした合成用トラックを作る
        let composition = AVMutableComposition()
        let fullRange = CMTimeRange(start: .zero, duration: duration)
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video,
                                                            preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw ExportError.cannotCreate
        }
        try videoTrack.insertTimeRange(fullRange, of: sourceVideo, at: .zero)
        for sourceAudio in try await asset.loadTracks(withMediaType: .audio) {
            if let audioTrack = composition.addMutableTrack(withMediaType: .audio,
                                                            preferredTrackID: kCMPersistentTrackID_Invalid) {
                try? audioTrack.insertTimeRange(fullRange, of: sourceAudio, at: .zero)
            }
        }

        // 2. 縦向き動画の回転を反映
        let transform = try await sourceVideo.load(.preferredTransform)
        let naturalSize = try await sourceVideo.load(.naturalSize)
        let frameRate = try await sourceVideo.load(.nominalFrameRate)
        let rotated = CGRect(origin: .zero, size: naturalSize).applying(transform)
        let fixedTransform = transform.concatenating(
            CGAffineTransform(translationX: -rotated.origin.x, y: -rotated.origin.y))

        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
        layerInstruction.setTransform(fixedTransform, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = fullRange
        instruction.layerInstructions = [layerInstruction]

        // 3. ステッカーのレイヤー（表示時間をアニメーションで制御）
        let size = CGSize(width: renderSize.width.rounded(), height: renderSize.height.rounded())
        let frame = CGRect(origin: .zero, size: size)
        let parentLayer = CALayer()
        parentLayer.frame = frame
        let videoLayer = CALayer()
        videoLayer.frame = frame
        let overlayLayer = CALayer()
        overlayLayer.frame = frame
        overlayLayer.contents = overlay
        overlayLayer.contentsGravity = .resize
        let animation = opacityAnimation(start: start, end: end, total: duration.seconds, fade: fade)
        overlayLayer.opacity = (animation.values?.first as? Float) ?? 0
        overlayLayer.add(animation, forKey: "sticker")
        parentLayer.addSublayer(videoLayer)
        parentLayer.addSublayer(overlayLayer)

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = size
        let fps = frameRate > 1 ? frameRate.rounded() : 30
        videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
        videoComposition.instructions = [instruction]
        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: videoLayer, in: parentLayer)

        // 4. 書き出し
        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent("Paceprint-\(UUID().uuidString).mov")
        guard let session = AVAssetExportSession(asset: composition,
                                                 presetName: AVAssetExportPresetHighestQuality) else {
            throw ExportError.cannotCreate
        }
        session.videoComposition = videoComposition
        try await session.export(to: output, as: .mov)
        return output
    }

    /// プレビューと同じルールで、ステッカーの透明度を時間で変える
    private static func opacityAnimation(start: Double, end: Double, total: Double, fade: Bool) -> CAKeyframeAnimation {
        let total = max(total, 0.01)
        let fromBeginning = start <= 0.01
        let toEnd = end >= total - 0.01
        let ramp = fade ? min(VideoComposerModel.fadeDuration, (end - start) / 2) : 1.0 / 60
        let inRamp = fromBeginning ? 0 : ramp
        let outRamp = toEnd ? 0 : ramp

        let times = [0, start, start + inRamp, end - outRamp, end, total]
            .map { NSNumber(value: min(max($0 / total, 0), 1)) }
        let startValue: Float = fromBeginning ? 1 : 0
        let endValue: Float = toEnd ? 1 : 0

        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.keyTimes = times
        animation.values = [startValue, startValue, 1, 1, endValue, endValue]
        animation.calculationMode = .linear
        animation.beginTime = AVCoreAnimationBeginTimeAtZero
        animation.duration = total
        animation.isRemovedOnCompletion = false
        animation.fillMode = .both
        return animation
    }
}
