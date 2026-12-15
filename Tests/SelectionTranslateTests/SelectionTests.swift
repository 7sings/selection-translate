import Foundation
import Testing
@testable import SelectionTranslate

@Test func scope() {
    #expect(SelectionPolicy.accepts(bundleID: "is.follow", foloOnly: true))
    #expect(!SelectionPolicy.accepts(bundleID: "com.apple.Safari", foloOnly: true))
    #expect(SelectionPolicy.accepts(bundleID: "com.apple.Safari", foloOnly: false))
    #expect(!SelectionPolicy.accepts(bundleID: nil, foloOnly: false))
}

@Test func mouseGestures() {
    let origin = CGPoint(x: 260, y: 320)
    #expect(!SelectionPolicy.isSelection(start: origin, end: origin, clicks: 1))
    #expect(!SelectionPolicy.isSelection(start: origin, end: CGPoint(x: 262, y: 318), clicks: 1))
    #expect(SelectionPolicy.isSelection(start: origin, end: origin, clicks: 2))
    #expect(SelectionPolicy.isSelection(start: origin, end: CGPoint(x: 30, y: 321), clicks: 1))
}

@Test func rejectsEmptySelections() {
    for value: String? in [nil, "", "   \n", "——", "12.34"] {
        #expect(SelectionPolicy.usable(value) == nil)
    }
    #expect(SelectionPolicy.usable("  字\n词 ") == "字\n词")
    #expect(SelectionPolicy.usable(" Swift 6 ") == "Swift 6")
}

@Test func staysOnDisplay() {
    for display in [CGRect(x: 0, y: 60, width: 1440, height: 800),
                    CGRect(x: -1920, y: -120, width: 1920, height: 1080)] {
        for x in [display.minX, display.midX, display.maxX - 1] {
            for y in [display.minY, display.midY, display.maxY - 1] {
                let point = CGPoint(x: x, y: y)
                let frame = SelectionPolicy.buttonFrame(at: point, inside: display)
                #expect(display.contains(frame))
                #expect(!frame.contains(point))
            }
        }
    }
}

@Test func shortEnglishText() {
    for text in ["shift", "orchestration", "write code", "The weather is nice today.",
                 "I think the bigger shift isn’t simply that AI is writing more code."] {
        #expect(Passage.language(text) == "en")
    }
}

@Test func detectsLanguage() {
    #expect(Passage.language("Bonjour tout le monde, comment allez-vous aujourd’hui ?") == "fr")
    #expect(Passage.language("これはテストの文章です。") == "ja")
    #expect(Passage.language("这是一段中文。") == "zh-Hans")
}

@Test func keepsParagraphs() {
    let text = "one\n\ntwo\nthree"
    #expect(Passage.chunks(text).joined(separator: "\n") == text)
}

@Test func longSelection() {
    for text in [String(repeating: "The code is ready. ", count: 150),
                 String(repeating: "🧑‍🌾🖐🏻", count: 950)] {
        let pieces = Passage.chunks(text)
        #expect(pieces.joined() == text)
        #expect(pieces.allSatisfy { $0.count <= 900 })
    }
}
