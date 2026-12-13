import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// 写真・動画に記録のステッカーを重ねて、保存・共有する画面
struct ShareComposerView: View {
    let run: RunSnapshot

    enum Mode: String, CaseIterable, Identifiable {
        case photo, video
        var id: String { rawValue }
        var title: String { self == .photo ? "写真" : "動画" }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .photo
    @State private var style = OverlayStyle()
    @State private var videoModel = VideoComposerModel()
    @State private var toast: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Picker("モード", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch mode {
                    case .photo:
                        PhotoComposerSection(run: run, style: $style, showToast: showToast)
                    case .video:
                        VideoComposerSection(run: run, style: $style, model: videoModel, showToast: showToast)
                    }
                }
                .padding(16)
                .padding(.bottom, 30)
            }
            .background(Color.black)
            .navigationTitle("シェア")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .onChange(of: mode) { _, _ in videoModel.pause() }
        .onDisappear { videoModel.pause() }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private func showToast(_ message: String) {
        withAnimation(.snappy) { toast = message }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(.snappy) { toast = nil }
        }
    }
}

// MARK: - 写真

private struct PhotoComposerSection: View {
    let run: RunSnapshot
    @Binding var style: OverlayStyle
    let showToast: (String) -> Void

    @State private var photo: UIImage?
    @State private var photoVersion = 0
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var aspect: ShareAspect = .feed
    @State private var rendered: UIImage?

    private struct RenderKey: Equatable {
        let style: OverlayStyle
        let aspect: ShareAspect
        let version: Int
    }

    var body: some View {
        VStack(spacing: 24) {
            preview
            HStack(spacing: 10) {
                SourceButton(title: "カメラ", systemImage: "camera.fill") { showCamera = true }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    SourceLabel(title: "ライブラリ", systemImage: "photo.on.rectangle")
                }
                SourceButton(title: "写真なし", systemImage: "square.dashed") {
                    photo = nil
                    pickerItem = nil
                    photoVersion += 1
                }
            }
            OverlayStylePicker(run: run, style: $style)
            ChipPicker(title: "SIZE", items: ShareAspect.allCases, selection: $aspect, tint: style.color.color) { $0.title }
            actions
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(media: .photo, onImage: { image in
                setPhoto(image)
            }, onClose: {
                showCamera = false
            })
            .ignoresSafeArea()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    setPhoto(image)
                }
            }
        }
        .task(id: RenderKey(style: style, aspect: aspect, version: photoVersion)) {
            // スライダーを動かしている間は書き出しを待つ
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            rendered = render()
        }
    }

    private var preview: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * aspect.size.height / aspect.size.width
            OverlayCanvas(run: run, photo: photo, style: style, size: CGSize(width: width, height: height))
                .background(photo == nil ? Color(white: 0.12) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .aspectRatio(aspect.size.width / aspect.size.height, contentMode: .fit)
        .frame(maxWidth: aspect == .story ? 280 : .infinity)
        .shadow(color: .black.opacity(0.6), radius: 20)
        .animation(.snappy, value: aspect)
    }

    @ViewBuilder
    private var actions: some View {
        if let rendered {
            VStack(spacing: 12) {
                ShareLink(item: Image(uiImage: rendered),
                          preview: SharePreview("Paceprint", image: Image(uiImage: rendered))) {
                    PrimaryActionLabel(title: "Instagram などに共有", systemImage: "square.and.arrow.up",
                                       tint: style.color.color)
                }
                if photo == nil {
                    OutlineActionButton(title: "ステッカーとしてコピー", systemImage: "doc.on.doc") {
                        if let png = rendered.pngData() {
                            UIPasteboard.general.setData(png, forPasteboardType: UTType.png.identifier)
                            showToast("コピーしました。ストーリーズで貼り付けできます")
                        }
                    }
                } else {
                    OutlineActionButton(title: "写真に保存", systemImage: "arrow.down.to.line") {
                        UIImageWriteToSavedPhotosAlbum(rendered, nil, nil, nil)
                        showToast("写真に保存しました")
                    }
                }
            }
        }
    }

    private func setPhoto(_ image: UIImage) {
        photo = image.downscaled(maxDimension: 2400)
        photoVersion += 1
    }

    @MainActor
    private func render() -> UIImage? {
        let renderer = ImageRenderer(content:
            OverlayCanvas(run: run, photo: photo, style: style, size: aspect.size)
        )
        renderer.scale = 1
        renderer.isOpaque = photo != nil
        return renderer.uiImage
    }
}

// MARK: - 動画

private struct VideoComposerSection: View {
    let run: RunSnapshot
    @Binding var style: OverlayStyle
    @Bindable var model: VideoComposerModel
    let showToast: (String) -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false

    var body: some View {
        VStack(spacing: 24) {
            preview
            HStack(spacing: 10) {
                SourceButton(title: "撮影", systemImage: "video.fill") { showCamera = true }
                PhotosPicker(selection: $pickerItem, matching: .videos) {
                    SourceLabel(title: "ライブラリ", systemImage: "film.stack")
                }
            }
            if model.hasVideo {
                timelineSection
            }
            OverlayStylePicker(run: run, style: $style)
            if model.hasVideo {
                exportSection
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(media: .video, onVideo: { url in
                Task { await model.load(url: url) }
            }, onClose: {
                showCamera = false
            })
            .ignoresSafeArea()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { @MainActor in
                model.isLoading = true
                if let movie = try? await item.loadTransferable(type: PickedMovie.self) {
                    await model.load(url: movie.url)
                } else {
                    model.isLoading = false
                    model.errorMessage = "動画を読み込めませんでした"
                }
            }
        }
        .alert("エラー", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: プレビュー

    @ViewBuilder
    private var preview: some View {
        if model.isLoading {
            placeholder {
                ProgressView()
                Text("動画を読み込み中…")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
            }
        } else if model.hasVideo {
            GeometryReader { geo in
                let width = geo.size.width
                let height = width * model.videoSize.height / model.videoSize.width
                ZStack {
                    PlayerLayerView(player: model.player)
                    StickerPreview(model: model, run: run, style: style,
                                   size: CGSize(width: width, height: height))
                    if !model.isPlaying {
                        Image(systemName: "play.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 70, height: 70)
                            .glassEffect(.regular, in: Circle())
                    }
                }
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(Rectangle())
                .onTapGesture { model.togglePlay() }
            }
            .aspectRatio(model.videoSize.width / model.videoSize.height, contentMode: .fit)
            .frame(maxWidth: model.isPortrait ? 280 : .infinity)
            .shadow(color: .black.opacity(0.6), radius: 20)
        } else {
            placeholder {
                Image(systemName: "film")
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.secondary)
                Text("動画を撮影するか、\nライブラリから選んでください")
                    .font(.system(size: 13))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    private func placeholder<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 12) { content() }
            .frame(maxWidth: 240)
            .aspectRatio(9 / 16, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(white: 0.12))
                    .frame(maxWidth: 240)
            )
    }

    // MARK: タイムライン

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionLabel("TIMELINE")
                Spacer()
                Toggle("フェード", isOn: $model.fade)
                    .font(.system(size: 13, weight: .semibold))
                    .fixedSize()
                    .tint(style.color.color)
            }

            HStack(spacing: 12) {
                Button {
                    model.togglePlay()
                } label: {
                    Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(.white))
                }
                .buttonStyle(PressableStyle())
                CurrentTimeLabel(model: model)
                Spacer()
            }

            StickerTimeline(model: model, tint: style.color.color)

            HStack(spacing: 6) {
                Image(systemName: "sparkles.rectangle.stack")
                    .foregroundStyle(style.color.color)
                Text("ステッカー表示")
                    .foregroundStyle(Theme.secondary)
                Spacer()
                Text("\(clock(model.stickerIn)) 〜 \(clock(model.stickerOut))")
                    .monospacedDigit()
            }
            .font(.system(size: 13, weight: .semibold))

            HStack(spacing: 8) {
                quickButton("最初から", systemImage: "backward.end.fill") { model.setIn(0) }
                quickButton("ここから", systemImage: "arrow.right.to.line") { model.setIn(model.currentTime) }
                quickButton("ここまで", systemImage: "arrow.left.to.line") { model.setOut(model.currentTime) }
                quickButton("最後まで", systemImage: "forward.end.fill") { model.setOut(model.duration) }
            }

            Text("枠の左右のつまみをドラッグして、ステッカーを出す時間を決めます。コマの部分をなぞると再生位置を動かせます。")
                .font(.system(size: 11))
                .foregroundStyle(Theme.tertiary)
        }
        .padding(16)
        .background(CardBackground())
    }

    private func quickButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.08)))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: 書き出し

    @ViewBuilder
    private var exportSection: some View {
        if model.isExporting {
            HStack(spacing: 10) {
                ProgressView()
                Text("動画を書き出し中…（長い動画は時間がかかります）")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
        } else if let url = model.exportedURL, model.isExportCurrent(style: style) {
            VStack(spacing: 12) {
                ShareLink(item: url) {
                    PrimaryActionLabel(title: "Instagram などに共有", systemImage: "square.and.arrow.up",
                                       tint: style.color.color)
                }
                OutlineActionButton(title: "動画を保存", systemImage: "arrow.down.to.line") {
                    UISaveVideoAtPathToSavedPhotosAlbum(url.path, nil, nil, nil)
                    showToast("動画を保存しました")
                }
            }
        } else {
            Button {
                Task { await model.export(run: run, style: style) }
            } label: {
                PrimaryActionLabel(title: "ステッカー付き動画を作成", systemImage: "wand.and.stars",
                                   tint: style.color.color)
            }
            .buttonStyle(PressableStyle())
        }
    }

    private func clock(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        return String(format: "%d:%04.1f", m, seconds - Double(m * 60))
    }
}

/// 再生中のプレビューに重ねるステッカー（毎フレーム透明度だけ変わる）
private struct StickerPreview: View {
    let model: VideoComposerModel
    let run: RunSnapshot
    let style: OverlayStyle
    let size: CGSize

    var body: some View {
        OverlayCanvas(run: run, photo: nil, style: style, size: size)
            .opacity(model.stickerOpacity(at: model.currentTime))
            .allowsHitTesting(false)
    }
}

private struct CurrentTimeLabel: View {
    let model: VideoComposerModel

    var body: some View {
        Text("\(clock(model.currentTime)) / \(clock(model.duration))")
            .font(.system(size: 14, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(Theme.secondary)
    }

    private func clock(_ seconds: Double) -> String {
        let t = max(0, Int(seconds))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
}

// MARK: - デザイン・色・フォントの選択

struct OverlayStylePicker: View {
    let run: RunSnapshot
    @Binding var style: OverlayStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("DESIGN")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(OverlayTemplate.allCases) { template in
                            let selected = style.template == template
                            Button {
                                withAnimation(.snappy) { style.template = template }
                            } label: {
                                VStack(spacing: 6) {
                                    OverlayCanvas(run: run, photo: nil,
                                                  style: OverlayStyle(template: template, color: style.color, font: style.font, textScale: style.textScale),
                                                  size: CGSize(width: 88, height: 110))
                                        .background(Color(white: 0.14))
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .stroke(selected ? style.color.color : Color.clear, lineWidth: 2.5)
                                        )
                                    Text(template.title)
                                        .font(.caps(9, weight: .bold))
                                        .foregroundStyle(selected ? .white : Theme.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("COLOR")
                HStack(spacing: 14) {
                    ForEach(OverlayColor.allCases) { color in
                        let selected = style.color == color
                        Button {
                            withAnimation(.snappy) { style.color = color }
                        } label: {
                            Circle()
                                .fill(color.color)
                                .frame(width: 30, height: 30)
                                .padding(4)
                                .overlay(Circle().stroke(selected ? Color.white : Color.clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel("TEXT SIZE")
                    Spacer()
                    Text("\(Int((style.textScale * 100).rounded()))%")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondary)
                }
                HStack(spacing: 12) {
                    Image(systemName: "textformat.size.smaller")
                        .foregroundStyle(Theme.secondary)
                    Slider(value: $style.textScale, in: OverlayStyle.textScaleRange, step: 0.05)
                        .tint(style.color.color)
                    Image(systemName: "textformat.size.larger")
                        .foregroundStyle(Theme.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("FONT")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(OverlayFont.allCases) { font in
                            let selected = style.font == font
                            Button {
                                withAnimation(.snappy) { style.font = font }
                            } label: {
                                VStack(spacing: 4) {
                                    Text("10.02")
                                        .font(font.display(26))
                                        .lineLimit(1)
                                    Text(font.title)
                                        .font(.system(size: 10, weight: .semibold))
                                        .opacity(0.7)
                                }
                                .foregroundStyle(selected ? Color.black : Color.white)
                                .frame(minWidth: 76)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(selected ? style.color.color : Color.white.opacity(0.08))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 共通の部品

private struct ChipPicker<T: Hashable>: View {
    let title: String
    let items: [T]
    @Binding var selection: T
    let tint: Color
    let label: (T) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items, id: \.self) { item in
                        let selected = selection == item
                        Button {
                            withAnimation(.snappy) { selection = item }
                        } label: {
                            Text(label(item))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(selected ? Color.black : Color.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(selected ? tint : Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SourceLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 20))
            Text(title)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .frame(height: 70)
        .background(CardBackground())
    }
}

private struct SourceButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SourceLabel(title: title, systemImage: systemImage)
        }
        .buttonStyle(PressableStyle())
    }
}

private struct PrimaryActionLabel: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Capsule().fill(tint))
    }
}

private struct OutlineActionButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Capsule().stroke(Theme.stroke, lineWidth: 1.5))
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - カメラ

/// カメラで写真・動画を撮る（UIKit のカメラ画面をそのまま使う）
struct CameraPicker: UIViewControllerRepresentable {
    enum Media { case photo, video }

    var media: Media = .photo
    var onImage: (UIImage) -> Void = { _ in }
    var onVideo: (URL) -> Void = { _ in }
    var onClose: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        let hasCamera = UIImagePickerController.isSourceTypeAvailable(.camera)
        picker.sourceType = hasCamera ? .camera : .photoLibrary
        if media == .video {
            picker.mediaTypes = [UTType.movie.identifier]
            picker.videoQuality = .typeHigh
            picker.videoMaximumDuration = 180
            if hasCamera { picker.cameraCaptureMode = .video }
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let url = info[.mediaURL] as? URL {
                // 一時ファイルは消えることがあるのでコピーしておく
                let destination = FileManager.default.temporaryDirectory
                    .appendingPathComponent("recorded-\(UUID().uuidString).\(url.pathExtension.isEmpty ? "mov" : url.pathExtension)")
                if (try? FileManager.default.copyItem(at: url, to: destination)) != nil {
                    parent.onVideo(destination)
                } else {
                    parent.onVideo(url)
                }
            } else if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.onClose()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onClose()
        }
    }
}
