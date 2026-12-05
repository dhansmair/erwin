import ErwinCore
import Foundation
import Testing

@testable import ErwinConfig

@Suite("SampleConfig")
struct SampleConfigTests {
  private let directory = "/tmp/erwin-sample-\(UUID().uuidString.prefix(8))"

  @Test func itIsTheSampleInTheDocs() throws {
    let docs = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("docs/erwin.toml")
    #expect(SampleConfig.contents == (try Data(contentsOf: docs)))
  }

  @Test func itHoldsTheDefaults() throws {
    let text = try #require(String(bytes: SampleConfig.contents, encoding: .utf8))
    #expect(try Config.parse(text) == Config())
  }

  @Test func aMissingFileIsWrittenWithItsDirectory() throws {
    defer { try? FileManager.default.removeItem(atPath: directory) }
    let path = directory + "/erwin/erwin.toml"

    #expect(try SampleConfig.writeIfMissing(at: path))
    #expect(FileManager.default.contents(atPath: path) == SampleConfig.contents)
  }

  @Test func aFileThatIsThereIsLeftAlone() throws {
    defer { try? FileManager.default.removeItem(atPath: directory) }
    let path = directory + "/erwin.toml"
    try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
    try "[gaps]\ninner = 8\n".write(toFile: path, atomically: true, encoding: .utf8)

    #expect(try !SampleConfig.writeIfMissing(at: path))
    #expect(try String(contentsOfFile: path, encoding: .utf8) == "[gaps]\ninner = 8\n")
  }
}
