import Foundation
struct FS { static func fractionLength(_ r: ClosedRange<Int>) -> FS { FS() } }
struct NS { static var number: NS { NS() }; func precision(_ f: FS) -> NS { self }; func locale(_ l: Locale) -> NS { self } }
extension Double { func formatted(_ n: NS) -> String { String(self) } }
extension URL { static var temporaryDirectory: URL { URL(fileURLWithPath: "/tmp") }; static var documentsDirectory: URL { URL(fileURLWithPath: "/tmp") }; func appending(path: String) -> URL { appendingPathComponent(path) }; func path() -> String { path } }
extension URL { func path(percentEncoded: Bool) -> String { path } }
extension URL { func startAccessingSecurityScopedResource() -> Bool { true }; func stopAccessingSecurityScopedResource() {} }
