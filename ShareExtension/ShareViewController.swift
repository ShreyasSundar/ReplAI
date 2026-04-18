import UIKit
import SwiftUI
import UniformTypeIdentifiers

class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        loadImageAndTriage()
    }

    private func loadImageAndTriage() {
        guard let item = extensionContext?.inputItems.first as? NSExtensionItem,
              let attachment = item.attachments?.first else {
            close(); return
        }

        let imageType = UTType.image.identifier
        guard attachment.hasItemConformingToTypeIdentifier(imageType) else {
            close(); return
        }

        attachment.loadItem(forTypeIdentifier: imageType) { [weak self] data, _ in
            DispatchQueue.main.async {
                var image: UIImage?
                if let url = data as? URL {
                    image = UIImage(contentsOfFile: url.path)
                } else if let uiImage = data as? UIImage {
                    image = uiImage
                }
                guard let image else { self?.close(); return }
                self?.presentTriageSheet(for: image)
            }
        }
    }

    private func presentTriageSheet(for image: UIImage) {
        let triageView = ShareTriageView(image: image, onDismiss: { [weak self] in
            self?.close()
        })
        let host = UIHostingController(rootView: triageView)
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor)
        ])
        host.didMove(toParent: self)
    }

    private func close() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}
