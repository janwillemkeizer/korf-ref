#!/usr/bin/env swift

import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("gui-capture: \(message)\n").utf8))
    exit(2)
}

guard CommandLine.arguments.count == 2 else {
    fail("usage: gui-capture.swift <output.png>")
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let content: SCShareableContent
do {
    content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
} catch {
    fail("could not inspect windows; grant Screen Recording access: \(error)")
}

guard let simulatorWindow = content.windows.first(where: { window in
    let owner = window.owningApplication?.applicationName.lowercased() ?? ""
    return owner.contains("simulator") || owner.contains("connect iq")
}) else {
    fail("Connect IQ simulator window not found")
}

let filter = SCContentFilter(desktopIndependentWindow: simulatorWindow)
let configuration = SCStreamConfiguration()
configuration.width = Int(simulatorWindow.frame.width * 2)
configuration.height = Int(simulatorWindow.frame.height * 2)
configuration.showsCursor = false

let image: CGImage
do {
    image = try await SCScreenshotManager.captureImage(
        contentFilter: filter,
        configuration: configuration
    )
} catch {
    fail("could not capture Connect IQ simulator window: \(error)")
}

let bitmap = NSBitmapImageRep(cgImage: image)
guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fail("could not encode simulator window capture")
}

do {
    try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
} catch {
    fail("could not write capture: \(error)")
}
