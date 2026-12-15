import AppKit
let app = NSApplication.shared
let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
let input = CommandLine.arguments.dropFirst().first ?? "I think the bigger shift is that we are changing the way we write software."
board.setString(input, forType: .string)
let ok = NSPerformService("翻译成中文",board)
print("NSPerformService",ok,"original preserved",board.string(forType:.string) == input)
guard ok, board.string(forType: .string) == input else { exit(1) }
