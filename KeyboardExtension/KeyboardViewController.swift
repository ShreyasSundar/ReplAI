import SwiftUI
import UIKit
import os

class KeyboardViewController: UIInputViewController {
    private let log = Logger(subsystem: "com.PersonalAI.ReplAI.KeyboardExtension", category: "kb")

    override func viewDidLoad() {
        super.viewDidLoad()
        log.info("viewDidLoad hasFullAccess=\(self.hasFullAccess, privacy: .public)")

        let pickerView = DraftPickerView(
            hasFullAccess: hasFullAccess,
            onInsert: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
                self?.advanceToNextInputMode()
            }
        )

        let hosting = UIHostingController(rootView: pickerView)
        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])

        let h = view.heightAnchor.constraint(equalToConstant: 280)
        h.priority = .init(999)
        h.isActive = true
    }
}
