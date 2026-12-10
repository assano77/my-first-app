import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// 写真を選んで記録を重ね、保存・共有する画面
struct ShareComposerView: View {
    let run: RunSnapshot

    @Environment(\.dismiss) private var dismiss
    @State private var photo: UIImage?
    @State private var photoVersion = 0
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var template: OverlayTemplate = .bold
    @State private var aspect: ShareAspect = .feed
    @State private var rendered: UIImage?
    @State private var toast: String?

    private struct RenderKey: Equatable {
        let template: OverlayTemplate
        let aspect: ShareAspect
        let version: Int
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    preview
                    sourceButtons
                    picker(title: "デザイン", items: OverlayTemplate.allCases, selection: $template) { $0.title }
                    picker(title: "サイズ", items: ShareAspect.allCases, selection: $aspect) { $0.title }
                    actions
                }
                .padding(16)
                .padding(.bottom, 30)
            }
            .background(Color.black)
            .navigationTitle("シェア画像")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(onPick: { image in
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
        .task(id: RenderKey(template: template, aspect: aspect, version: photoVersion)) {
            rendered = render()
        }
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

    // MARK: - プレビュー

    private var preview: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * aspect.size.height / aspect.size.width
            OverlayCanvas(run: run, photo: photo, template: template,
                          size: CGSize(width: width, height: height))
                .background(photo == nil ? Color(white: 0.12) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .aspectRatio(aspect.size.width / aspect.size.height, contentMode: .fit)
        .frame(maxWidth: aspect == .story ? 280 : .infinity)
        .shadow(color: .black.opacity(0.6), radius: 20)
        .animation(.snappy, value: aspect)
    }

    // MARK: - 写真の選択

    private var sourceButtons: some View {
        HStack(spacing: 10) {
            sourceButton("カメラ", systemImage: "camera.fill") {
                showCamera = true
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                sourceLabel("ライブラリ", systemImage: "photo.on.rectangle")
            }
            sourceButton("写真なし", systemImage: "square.dashed") {
                photo = nil
                pickerItem = nil
                photoVersion += 1
            }
        }
    }

    private func sourceButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            sourceLabel(title, systemImage: systemImage)
        }
        .buttonStyle(PressableStyle())
    }

    private func sourceLabel(_ title: String, systemImage: String) -> some View {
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

    private func picker<T: Hashable>(title: String, items: [T], selection: Binding<T>,
                                     label: @escaping (T) -> String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(title)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items, id: \.self) { item in
                        let selected = selection.wrappedValue == item
                        Button {
                            withAnimation(.snappy) { selection.wrappedValue = item }
                        } label: {
                            Text(label(item))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(selected ? .black : .white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule().fill(selected ? Theme.accent : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 保存・共有

    @ViewBuilder
    private var actions: some View {
        if let rendered {
            VStack(spacing: 12) {
                ShareLink(item: Image(uiImage: rendered),
                          preview: SharePreview("RunLog", image: Image(uiImage: rendered))) {
                    Label("Instagram などに共有", systemImage: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Capsule().fill(Theme.accent))
                }

                if photo == nil {
                    actionButton("ステッカーとしてコピー", systemImage: "doc.on.doc") {
                        if let png = rendered.pngData() {
                            UIPasteboard.general.setData(png, forPasteboardType: UTType.png.identifier)
                            showToast("コピーしました。ストーリーズで貼り付けできます")
                        }
                    }
                } else {
                    actionButton("写真に保存", systemImage: "arrow.down.to.line") {
                        UIImageWriteToSavedPhotosAlbum(rendered, nil, nil, nil)
                        showToast("写真に保存しました")
                    }
                }
            }
        }
    }

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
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

    // MARK: - 処理

    private func setPhoto(_ image: UIImage) {
        photo = image.downscaled(maxDimension: 2400)
        photoVersion += 1
    }

    @MainActor
    private func render() -> UIImage? {
        let renderer = ImageRenderer(content:
            OverlayCanvas(run: run, photo: photo, template: template, size: aspect.size)
        )
        renderer.scale = 1
        renderer.isOpaque = photo != nil
        return renderer.uiImage
    }

    private func showToast(_ message: String) {
        withAnimation(.snappy) { toast = message }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(.snappy) { toast = nil }
        }
    }
}

/// カメラで撮影する（UIKit のカメラ画面をそのまま使う）
struct CameraPicker: UIViewControllerRepresentable {
    var onPick: (UIImage) -> Void
    var onClose: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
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
            if let image = info[.originalImage] as? UIImage {
                parent.onPick(image)
            }
            parent.onClose()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onClose()
        }
    }
}
