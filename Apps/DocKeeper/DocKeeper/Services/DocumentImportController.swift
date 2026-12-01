import Foundation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// The scanner hands off immutable images that are not mutated during PDF conversion.
private struct ScannedPagesSnapshot: @unchecked Sendable {
    let pages: [UIImage]
}

private struct PreparedDocumentImport: Sendable {
    let localPDFPath: String
    let thumbnailData: Data?
}

private actor DocumentImportService {
    func readFile(at url: URL) throws -> Data {
        try Task.checkCancellation()
        let data = try Data(contentsOf: url)
        try Task.checkCancellation()
        return data
    }

    func makePDF(from snapshot: ScannedPagesSnapshot) throws -> Data {
        try Task.checkCancellation()
        let data = try DocumentFileStore.makePDF(from: snapshot.pages)
        try Task.checkCancellation()
        return data
    }

    func makePDF(fromPhotoData data: Data) throws -> Data {
        try Task.checkCancellation()
        guard let image = UIImage(data: data) else {
            throw DocumentFileStoreError.invalidImage
        }
        return try makePDF(from: ScannedPagesSnapshot(pages: [image]))
    }

    func prepareDocument(pdfData: Data) throws -> PreparedDocumentImport {
        try Task.checkCancellation()
        let path = try DocumentFileStore.savePDF(pdfData)
        DocumentFileStore.registerDraftPDF(path)
        let thumbnail = DocumentFileStore.thumbnail(forPDFData: pdfData)
        return PreparedDocumentImport(localPDFPath: path, thumbnailData: thumbnail)
    }

    func discardDocument(atPath path: String) {
        if (try? DocumentFileStore.deletePDF(forRelativePath: path)) != nil {
            DocumentFileStore.unregisterDraftPDF(path)
        }
    }
}

@MainActor
final class DocumentImportController: ObservableObject {
    @Published private(set) var isProcessing = false
    @Published private(set) var processingMessage = "Preparing document…"
    @Published var draft: DocumentDraft?
    @Published var errorMessage: String?

    private let importService = DocumentImportService()
    private let ocrService = VisionOCRService()

    func importScannedPages(_ pages: [UIImage]) async {
        guard beginProcessing(message: "Building your PDF…") else { return }
        defer { isProcessing = false }
        let snapshot = ScannedPagesSnapshot(pages: pages)
        do {
            let data = try await importService.makePDF(from: snapshot)
            await process(pdfData: data, suggestedTitle: "Scanned document \(Self.scanDateFormatter.string(from: .now))")
        } catch {
            present(error)
        }
    }

    func importPhoto(_ selection: PhotosPickerItem) async {
        guard beginProcessing(message: "Loading your photo…") else { return }
        defer { isProcessing = false }
        do {
            guard let data = try await selection.loadTransferable(type: Data.self) else {
                throw DocumentFileStoreError.invalidImage
            }
            try Task.checkCancellation()
            processingMessage = "Converting your photo to PDF…"
            let pdfData = try await importService.makePDF(fromPhotoData: data)
            await process(pdfData: pdfData, suggestedTitle: "Imported photo")
        } catch {
            present(error)
        }
    }

    func importFile(at url: URL) async {
        guard beginProcessing(message: "Reading your document…") else { return }
        defer { isProcessing = false }
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }

        let suggestedTitle = url.deletingPathExtension().lastPathComponent
        let type = UTType(filenameExtension: url.pathExtension.lowercased())
        do {
            let data = try await importService.readFile(at: url)
            try Task.checkCancellation()
            if type?.conforms(to: .pdf) == true {
                await process(pdfData: data, suggestedTitle: suggestedTitle)
            } else if type?.conforms(to: .image) == true {
                processingMessage = "Converting your image to PDF…"
                let pdfData = try await importService.makePDF(fromPhotoData: data)
                await process(pdfData: pdfData, suggestedTitle: suggestedTitle)
            } else {
                throw DocumentFileStoreError.invalidPDF
            }
        } catch {
            present(error)
        }
    }

    private func beginProcessing(message: String) -> Bool {
        guard !isProcessing else { return false }
        isProcessing = true
        processingMessage = message
        return true
    }

    private func process(pdfData: Data, suggestedTitle: String) async {
        processingMessage = "Saving a private local copy…"
        var savedPath: String?
        do {
            try Task.checkCancellation()
            let prepared = try await importService.prepareDocument(pdfData: pdfData)
            savedPath = prepared.localPDFPath

            processingMessage = "Recognizing text on this device…"
            var text = ""
            var warning: String?
            do {
                text = try await ocrService.recognizeText(inPDFData: pdfData)
                if text.isEmpty {
                    warning = "No selectable text was found. You can still search the details you add."
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                warning = "Text recognition could not finish: \(error.localizedDescription)"
            }

            try Task.checkCancellation()
            draft = DocumentDraft(
                localPDFPath: prepared.localPDFPath,
                suggestedTitle: suggestedTitle.isEmpty ? "Untitled document" : suggestedTitle,
                thumbnailData: prepared.thumbnailData,
                ocrText: text,
                processingWarning: warning
            )
        } catch {
            if let savedPath {
                await importService.discardDocument(atPath: savedPath)
            }
            present(error)
        }
    }

    private func present(_ error: Error) {
        if error is CancellationError || Task.isCancelled { return }
        errorMessage = error.localizedDescription
    }

    private static let scanDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
