#!/usr/bin/env swift

import AppKit
import Foundation
import Vision

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("gui-ocr: \(message)\n").utf8))
    exit(2)
}

guard CommandLine.arguments.count == 2 else {
    fail("usage: gui-ocr.swift <image.png>")
}

let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let image = NSImage(contentsOf: url),
      let data = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: data),
      let cgImage = bitmap.cgImage else {
    fail("could not read image: \(url.path)")
}

let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.usesLanguageCorrection = false
request.recognitionLanguages = ["nl-NL", "en-US"]

do {
    try VNImageRequestHandler(cgImage: cgImage).perform([request])
} catch {
    fail("text recognition failed: \(error)")
}

let observations = request.results ?? []
let sorted = observations.sorted {
    let firstRow = $0.boundingBox.midY
    let secondRow = $1.boundingBox.midY
    if abs(firstRow - secondRow) > 0.03 {
        return firstRow > secondRow
    }
    return $0.boundingBox.minX < $1.boundingBox.minX
}

for observation in sorted {
    if let candidate = observation.topCandidates(1).first {
        print(candidate.string)
    }
}
