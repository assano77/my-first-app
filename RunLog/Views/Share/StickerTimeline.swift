import SwiftUI
import AVFoundation
import UIKit
import UniformTypeIdentifiers

/// 動画のコマ + ステッカーの表示範囲（左右のハンドル）+ 再生位置
struct StickerTimeline: View {
    @Bindable var model: VideoComposerModel
    let tint: Color

    private let stripHeight: CGFloat = 56
    private let handleWidth: CGFloat = 18

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                thumbnailStrip(width: width)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named("timeline"))
                            .onChanged { value in
                                model.pause()
                                model.seek(to: time(atX: value.location.x, width: width))
                            }
                    )

                // 表示範囲の外は暗くする
                Rectangle()
                    .fill(Color.black.opacity(0.6))
                    .frame(width: x(model.stickerIn, width), height: stripHeight)
                    .allowsHitTesting(false)
                Rectangle()
                    .fill(Color.black.opacity(0.6))
                    .frame(width: max(0, width - x(model.stickerOut, width)), height: stripHeight)
                    .offset(x: x(model.stickerOut, width))
                    .allowsHitTesting(false)

                // 表示範囲の枠
                RoundedRectangle(cornerRadius: 6)
                    .stroke(tint, lineWidth: 3)
                    .frame(width: max(0, x(model.stickerOut, width) - x(model.stickerIn, width)),
                           height: stripHeight)
                    .offset(x: x(model.stickerIn, width))
                    .allowsHitTesting(false)

                // 開始ハンドル
                handle
                    .offset(x: x(model.stickerIn, width) - handleWidth / 2)
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named("timeline"))
                            .onChanged { value in
                                model.pause()
                                model.setIn(time(atX: value.location.x, width: width))
                                model.seek(to: model.stickerIn)
                            }
                    )

                // 終了ハンドル
                handle
                    .offset(x: x(model.stickerOut, width) - handleWidth / 2)
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named("timeline"))
                            .onChanged { value in
                                model.pause()
                                model.setOut(time(atX: value.location.x, width: width))
                                model.seek(to: model.stickerOut)
                            }
                    )

                PlayheadView(model: model, width: width, height: stripHeight + 12)
                    .offset(y: -6)
                    .allowsHitTesting(false)
            }
            .coordinateSpace(.named("timeline"))
        }
        .frame(height: stripHeight)
        .padding(.vertical, 6)
        .padding(.horizontal, handleWidth / 2)
    }

    private func thumbnailStrip(width: CGFloat) -> some View {
        let count = model.thumbnails.count
        return HStack(spacing: 0) {
            ForEach(Array(model.thumbnails.enumerated()), id: \.offset) { _, image in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width / CGFloat(max(count, 1)), height: stripHeight)
                    .clipped()
            }
        }
        .frame(width: width, height: stripHeight, alignment: .leading)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var handle: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(tint)
            .frame(width: handleWidth, height: stripHeight)
            .overlay(
                Capsule()
                    .fill(Color.black.opacity(0.5))
                    .frame(width: 3, height: 18)
            )
            .contentShape(Rectangle().inset(by: -12))
    }

    private func x(_ time: Double, _ width: CGFloat) -> CGFloat {
        CGFloat(time / max(model.duration, 0.001)) * width
    }

    private func time(atX x: CGFloat, width: CGFloat) -> Double {
        Double(min(max(0, x), width) / max(width, 1)) * model.duration
    }
}

/// 再生位置の縦線（ここだけが毎フレーム更新される）
private struct PlayheadView: View {
    let model: VideoComposerModel
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let position = CGFloat(model.currentTime / max(model.duration, 0.001)) * width
        RoundedRectangle(cornerRadius: 1.5)
            .fill(Color.white)
            .frame(width: 3, height: height)
            .shadow(color: .black.opacity(0.5), radius: 2)
            .offset(x: position - 1.5)
    }
}

/// 動画のプレビュー（操作ボタンなし）
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        uiView.playerLayer.player = player
    }

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

/// PhotosPicker から動画ファイルを受け取る
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("picked-\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: destination)
            return PickedMovie(url: destination)
        }
    }
}
