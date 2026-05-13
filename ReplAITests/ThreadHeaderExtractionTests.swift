import XCTest
import UIKit
@testable import ReplAI

final class ThreadHeaderExtractionTests: XCTestCase {
    private func renderImage(text: String, at point: CGPoint, size: CGSize = CGSize(width: 390, height: 844)) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .semibold),
                .foregroundColor: UIColor.black
            ]
            text.draw(at: point, withAttributes: attrs)
        }
    }

    func test_extractThreadHeader_topCenter_returnsText() async throws {
        let image = renderImage(text: "Alice", at: CGPoint(x: 175, y: 30))
        let ocr = OCRService()
        let header = try await ocr.extractThreadHeader(from: image)
        XCTAssertEqual(header, "Alice")
    }

    func test_extractThreadHeader_centerMid_returnsNil() async throws {
        let image = renderImage(text: "Middle text", at: CGPoint(x: 130, y: 400))
        let ocr = OCRService()
        let header = try await ocr.extractThreadHeader(from: image)
        XCTAssertNil(header)
    }

    func test_extractThreadHeader_topLeft_returnsNil() async throws {
        // top but off-center
        let image = renderImage(text: "9:41", at: CGPoint(x: 20, y: 20))
        let ocr = OCRService()
        let header = try await ocr.extractThreadHeader(from: image)
        XCTAssertNil(header)
    }
}
