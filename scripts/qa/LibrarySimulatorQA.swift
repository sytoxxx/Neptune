import Foundation
import ImageIO
import UniformTypeIdentifiers
import SwiftUI

@main
struct LibraryQA: App {
    @State private var output = "Running library lifecycle checks…"

    var body: some Scene {
        WindowGroup {
            Text(output)
                .monospaced()
                .padding()
                .task { await execute() }
        }
    }

    @MainActor private func execute() async {
        let resultFile = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("qa-result.txt")
        let library = Library()
        var checks: [String] = []
        func check(_ condition: Bool, _ label: String) {
            checks.append("\(condition ? "PASS" : "FAIL") \(label)")
        }
        let restart = CommandLine.arguments.contains("--verify-restart")
        if restart {
            check(library.state.documents.count == 4, "restored four local documents after process restart")
            if let folder = library.state.folders.first, let doc = library.documents(in: folder.id).first {
                check(doc.name == "Alpine Field Notes", "restored name and folder membership")
                check(library.state.pending.contains(where: { $0.id == doc.id }), "restored pending archive")
                let original = library.storage?.original(doc)
                library.delete(doc)
                check(library.documents(in: folder.id).isEmpty, "deleted document from folder")
                check(original.map { !FileManager.default.fileExists(atPath: $0.path) } == true, "removed original after committing deletion")
                check(library.state.pending.allSatisfy { $0.id != doc.id }, "removed pending transfer")
                check(library.state.watch.isEmpty, "no Watch success was simulated")
            } else {
                check(false, "restored folder and document")
            }
        } else {
            let fixtureDirectory = resultFile.deletingLastPathComponent()
            do {
                try makeFixtures(in: fixtureDirectory)
            } catch {
                output = "FAIL synthetic fixture creation: \(error.localizedDescription)\n"
                try? output.write(to: resultFile, atomically: true, encoding: .utf8)
                return
            }
            for name in ["fixture.pdf", "fixture.png", "fixture.jpg"] {
                let url = fixtureDirectory.appendingPathComponent(name)
                let previous = library.state.documents.count
                await library.importFile(url, folder: nil)
                check(library.state.documents.count == previous + 1, "production importFile accepted \(name)")
            }
            let original = fixtureDirectory.appendingPathComponent("fixture.png")
            let previous = library.state.documents.count
            if let data = try? Data(contentsOf: original) {
                await library.importPhoto(data, folder: nil)
                check(library.state.documents.count == previous + 1, "production importPhoto accepted PNG bytes")
                let saved = library.state.documents.last.flatMap { library.storage?.original($0) }
                check(saved.flatMap { try? Data(contentsOf: $0) } == data, "photo original bytes preserved")
            } else {
                check(false, "load synthetic PNG")
            }
            for name in ["corrupted.pdf", "unsupported.txt"] {
                let url = fixtureDirectory.appendingPathComponent(name)
                let previous = library.state.documents.count
                library.error = nil
                await library.importFile(url, folder: nil)
                check(library.error != nil && library.state.documents.count == previous, "rejected \(name) with an error")
            }
            if let doc = library.state.documents.first {
                library.addFolder("Fieldwork")
                library.rename(doc, "Alpine Field Notes")
                library.move(doc, library.state.folders.first?.id)
                check(library.state.documents.first?.name == "Alpine Field Notes", "renamed PDF")
                check(library.state.documents.first?.folder != nil, "moved PDF into a folder")
                await library.send(doc)
                if let pending = library.state.pending.first, let storage = library.storage {
                    let staged = storage.root.appendingPathComponent(UUID().uuidString)
                    let manifest = try? Archive.unpack(storage.package(pending), to: staged)
                    check(manifest?.document.id == doc.id && manifest?.pages.count == 1, "queued an intact real PDF tile archive")
                } else {
                    check(false, "queued an intact real PDF tile archive")
                }
                check(library.state.watch.isEmpty, "no Watch success was simulated")
            }
        }
        output = checks.joined(separator: "\n") + "\n"
        try? output.write(to: resultFile, atomically: true, encoding: .utf8)
    }

    private func makeFixtures(in directory: URL) throws {
        var mediaBox = CGRect(x: 0, y: 0, width: 240, height: 320)
        let pdfURL = directory.appendingPathComponent("fixture.pdf")
        guard let pdf = CGContext(pdfURL as CFURL, mediaBox: &mediaBox, nil),
              let image = CGContext(data: nil, width: 240, height: 320, bitsPerComponent: 8,
                                    bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw NeptuneError.invalid }
        pdf.beginPDFPage(nil)
        for context in [pdf, image] {
            context.setFillColor(red: 0.04, green: 0.13, blue: 0.27, alpha: 1)
            context.fill(mediaBox)
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 20, y: 250, width: 200, height: 8))
            context.fill(CGRect(x: 20, y: 230, width: 150, height: 4))
        }
        pdf.endPDFPage()
        pdf.closePDF()
        guard let pixels = image.makeImage() else { throw NeptuneError.invalid }
        for (filename, type) in [("fixture.png", UTType.png), ("fixture.jpg", UTType.jpeg)] {
            let url = directory.appendingPathComponent(filename)
            guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)
            else { throw NeptuneError.invalid }
            CGImageDestinationAddImage(destination, pixels, nil)
            guard CGImageDestinationFinalize(destination) else { throw NeptuneError.invalid }
        }
        try Data("Synthetic damaged PDF".utf8).write(to: directory.appendingPathComponent("corrupted.pdf"))
        try Data("Synthetic unsupported text".utf8).write(to: directory.appendingPathComponent("unsupported.txt"))
    }
}
