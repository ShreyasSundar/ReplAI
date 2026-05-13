import Vision
import UIKit

actor OCRService {
    func extractMessages(from image: UIImage) async throws -> [ConversationMessage] {
        let (cgImage, orientation) = await MainActor.run {
            (image.cgImage, CGImagePropertyOrientation(image.imageOrientation))
        }
        guard let cgImage else { throw OCRError.invalidImage }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                // Vision origin is bottom-left; higher midY = top of screen = older message.
                let sorted = observations.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
                let messages: [ConversationMessage] = sorted.compactMap { obs in
                    guard let text = obs.topCandidates(1).first?.string, !text.isEmpty else { return nil }
                    let sender = ConversationMessage.Sender.classify(normalizedMidX: obs.boundingBox.midX)
                    return ConversationMessage(text: text, sender: sender)
                }
                continuation.resume(returning: messages)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["en-US"]

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    func extractText(from image: UIImage) async throws -> String {
        let messages = try await extractMessages(from: image)
        return messages.map(\.text).joined(separator: "\n")
    }

    func extractThreadHeader(from image: UIImage) async throws -> String? {
        let (cgImage, orientation) = await MainActor.run {
            (image.cgImage, CGImagePropertyOrientation(image.imageOrientation))
        }
        guard let cgImage else { throw OCRError.invalidImage }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let candidates: [ContextCardUpdater.HeaderCandidate] = observations.compactMap { obs in
                    guard let text = obs.topCandidates(1).first?.string, !text.isEmpty else { return nil }
                    return ContextCardUpdater.HeaderCandidate(
                        text: text,
                        midX: obs.boundingBox.midX,
                        midY: obs.boundingBox.midY
                    )
                }
                continuation.resume(returning: ContextCardUpdater.selectHeader(from: candidates))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["en-US"]

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

enum OCRError: Error {
    case invalidImage
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
