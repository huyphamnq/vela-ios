import Foundation
import ImageIO
import UIKit
import Vision

enum ReceiptOCRError: LocalizedError, Sendable {
    case invalidImage
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return L10n.t("Không thể đọc ảnh đã chọn.", en: "Could not read the selected image.")
        case .noTextFound:
            return L10n.t("Không tìm thấy văn bản trên biên lai.", en: "No readable text found on the receipt.")
        }
    }
}

enum ReceiptOCRService {
    static func recognizeText(from imageData: Data) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: imageData), let cgImage = image.cgImage else {
                throw ReceiptOCRError.invalidImage
            }

            let orientation = cgOrientation(from: image.imageOrientation)
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["vi-VN", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            try handler.perform([request])

            let lines = (request.results ?? []).compactMap { observation in
                observation.topCandidates(1).first?.string
            }
            let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !joined.isEmpty else {
                throw ReceiptOCRError.noTextFound
            }
            return joined
        }.value
    }

    private static func cgOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
