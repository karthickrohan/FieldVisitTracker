import SwiftUI
import PhotosUI
import AVFoundation

struct ShopPhoto: View {
    @Binding var photo: Data?
    @Binding var loading: Bool
    @State private var selection: PhotosPickerItem?
    @State private var camera = false
    @State private var error: String?

    var body: some View {
        Section("Shop photo · Optional") {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 210)
                    .accessibilityLabel("Attached shop photo")
            }
            if loading {
                ProgressView("Preparing photo…")
            } else {
                HStack {
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label(photo == nil ? "Choose photo" : "Replace", systemImage: "photo")
                    }
                    Spacer()
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Camera", systemImage: "camera") {
                            Task {
                                if await AVCaptureDevice.requestAccess(for: .video) {
                                    camera = true
                                } else {
                                    error = "Allow camera access in Settings or choose a saved photo."
                                }
                            }
                        }
                    }
                    if photo != nil {
                        Button("Remove photo", systemImage: "trash", role: .destructive) {
                            photo = nil
                        }.labelStyle(.iconOnly)
                    }
                }.buttonStyle(.borderless)
            }
        }
        .fullScreenCover(isPresented: $camera) {
            Camera { image in
                camera = false
                if let image { attach(image) }
            }.ignoresSafeArea()
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            loading = true
            Task {
                defer { selection = nil; loading = false }
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    attach(image)
                } else {
                    error = "Try a different photo or download it to this device first."
                }
            }
        }
        .alert("Photo unavailable", isPresented: .init(get: { error != nil }, set: { _ in error = nil })) {
            Button("OK") {}
        } message: { Text(error ?? "") }
    }

    private func attach(_ image: UIImage) {
        guard let data = Self.jpeg(image) else {
            error = "Unable to prepare this image. Choose another photo."
            return
        }
        photo = data
    }

    static func jpeg(_ image: UIImage) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(image.scale, 1280 / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).jpegData(withCompressionQuality: 0.78) { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

private struct Camera: UIViewControllerRepresentable {
    let finish: (UIImage?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finish) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let finish: (UIImage?) -> Void
        init(_ finish: @escaping (UIImage?) -> Void) { self.finish = finish }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            finish(info[.originalImage] as? UIImage)
        }
    }
}
