import XCTest
import UIKit
@testable import ReplAI

final class OCRServiceTests: XCTestCase {
    private var service: OCRService!

    override func setUp() {
        super.setUp()
        service = OCRService()
    }

    func testExtractTextFromImageWithText() async throws {
        let image = makeTextImage("Hello World")
        let result = try await service.extractText(from: image)
        XCTAssertTrue(result.lowercased().contains("hello"), "Expected OCR to find 'hello', got: \(result)")
    }

    func testExtractTextThrowsOnInvalidImage() async {
        let empty = UIImage()  // no CGImage
        do {
            _ = try await service.extractText(from: empty)
            XCTFail("Expected OCRError.invalidImage")
        } catch OCRError.invalidImage {
            // pass
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testExtractTextFromBlankImageReturnsEmptyString() async throws {
        // A pure white image has no text — OCR should return empty string, not throw
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 100))
        let blank = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 100))
        }
        let result = try await service.extractText(from: blank)
        XCTAssertEqual(result, "", "Expected empty string for blank image, got: \(result)")
    }

    // MARK: - Helpers

    private func makeTextImage(_ text: String) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 100))
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 100))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 36),
                .foregroundColor: UIColor.black
            ]
            text.draw(at: CGPoint(x: 10, y: 20), withAttributes: attrs)
        }
    }
}
