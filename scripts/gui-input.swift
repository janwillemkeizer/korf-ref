#!/usr/bin/env swift

import CoreGraphics
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("gui-input: \(message)\n").utf8))
    exit(2)
}

guard (CommandLine.arguments.count == 4 || CommandLine.arguments.count == 6),
      let x = Double(CommandLine.arguments[1]),
      let y = Double(CommandLine.arguments[2]),
      let holdMs = UInt32(CommandLine.arguments[3]) else {
    fail("usage: gui-input.swift <screen-x> <screen-y> <hold-ms> [click-count gap-ms]")
}

let clickCount = CommandLine.arguments.count == 6 ? Int(CommandLine.arguments[4]) ?? 0 : 1
let gapMs = CommandLine.arguments.count == 6 ? UInt32(CommandLine.arguments[5]) ?? 0 : 0
guard clickCount > 0 else {
    fail("click-count must be positive")
}

let point = CGPoint(x: x, y: y)
for clickIndex in 0..<clickCount {
    guard let moved = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left),
          let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left),
          let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left) else {
        fail("could not create mouse events")
    }

    moved.post(tap: .cghidEventTap)
    usleep(50_000)
    down.post(tap: .cghidEventTap)
    usleep(holdMs * 1_000)
    up.post(tap: .cghidEventTap)
    if clickIndex + 1 < clickCount {
        usleep(gapMs * 1_000)
    }
}
