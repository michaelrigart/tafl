import Foundation
import Testing
@testable import TaflCore

final class MemoryStoreTests {
    let directory: URL
    let file: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("tafl-memory-\(UUID().uuidString)", isDirectory: true)
        file = directory.appendingPathComponent("state", isDirectory: true).appendingPathComponent("memory.json")
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    func sampleMemory() -> WindowMemory {
        let w1 = WindowHandle(pid: 100, windowID: 1, isStable: true)
        let w2 = WindowHandle(pid: 200, windowID: 7, isStable: true)
        var memory = WindowMemory()
        memory.openChain(w1, before: rect(100, 100, 400, 300), on: displayB)
        memory.recordPlaced(
            w1,
            PlacedRecord(
                action: .leftHalf,
                layout: "Desk",
                placement: .leftHalf,
                cycleStep: 2,
                achieved: rect(0, 25, 500, 775),
                display: displayA.identity
            )
        )
        memory.recordPlaced(
            w2,
            PlacedRecord(
                action: nil,
                layout: nil,
                placement: nil,
                cycleStep: 0,
                achieved: rect(10, 35, 400, 300),
                display: displayB.identity
            )
        )
        memory.recordLastKnown(w1, frame: rect(100, 100, 400, 300), display: displayA, setup: DisplaySetup([displayA]))
        memory.recordLastKnown(w2, frame: rect(1200, 150, 800, 600), display: displayB, setup: DisplaySetup([displayA, displayB]))
        memory.activeLayout = "Desk"
        memory.lastDisplays = [displayA, displayB]
        memory.savedAt = Date(timeIntervalSince1970: 1_800_000_000)
        return memory
    }

    /// A file written before Tafl kept a save date still loads, without one.
    @Test func aFileWithoutASaveDateStillLoads() throws {
        let store = MemoryStore(fileURL: file)
        var memory = sampleMemory()
        memory.savedAt = nil
        try store.save(memory)
        let object = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(object["savedAt"] == nil)
        #expect(store.load() == .loaded(memory))
    }

    @Test func missingFileIsFresh() {
        #expect(MemoryStore(fileURL: file).load() == .fresh)
    }

    @Test func roundTrips() throws {
        let store = MemoryStore(fileURL: file)
        let memory = sampleMemory()
        try store.save(memory)
        #expect(store.load() == .loaded(memory))
        let loaded = try #require({ if case .loaded(let m) = store.load() { m } else { nil } }())
        #expect(loaded.lastDisplays == [displayA, displayB])
        #expect(loaded.lastSetup == DisplaySetup([displayA, displayB]))
    }

    @Test func fileIsVersionedReadableJSON() throws {
        let store = MemoryStore(fileURL: file)
        try store.save(sampleMemory())
        let object = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(object["version"] as? Int == 1)
        let placed = try #require(object["placed"] as? [[String: Any]])
        #expect(placed.count == 2)
        #expect(placed[0]["window"] != nil && placed[0]["record"] != nil)
    }

    @Test func outputIsStable() throws {
        let store = MemoryStore(fileURL: file)
        try store.save(sampleMemory())
        let first = try Data(contentsOf: file)
        for _ in 0..<5 {
            try store.save(sampleMemory())
            #expect(try Data(contentsOf: file) == first)
        }
    }

    @Test func saveCreatesTheDirectory() throws {
        #expect(!FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path))
        try MemoryStore(fileURL: file).save(WindowMemory())
        #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test func saveLeavesNoTemporaryFiles() throws {
        try MemoryStore(fileURL: file).save(sampleMemory())
        let names = try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
        #expect(names == ["memory.json"])
    }

    @Test func unknownVersionIsRefusedAndNeverOverwritten() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = Data(#"{"version": 2}"#.utf8)
        try original.write(to: file)
        let store = MemoryStore(fileURL: file)
        #expect(store.load() == .refused(version: 2))
        #expect(throws: MemoryStoreError.self) { try store.save(sampleMemory()) }
        #expect(try Data(contentsOf: file) == original)
        #expect(store.load() == .refused(version: 2))
    }

    @Test func corruptFileIsMovedAside() throws {
        let directory = file.deletingLastPathComponent()
        let corrupt = directory.appendingPathComponent("memory.corrupt.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("older".utf8).write(to: corrupt)
        try Data("{not json".utf8).write(to: file)
        let store = MemoryStore(fileURL: file)
        #expect(store.load() == .recoveredFromCorrupt)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(try Data(contentsOf: corrupt) == Data("{not json".utf8))
        #expect(store.load() == .fresh)
        try store.save(sampleMemory())
        #expect(store.load() == .loaded(sampleMemory()))
    }

    @Test func fileWithoutAVersionIsCorrupt() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"placed": []}"#.utf8).write(to: file)
        #expect(MemoryStore(fileURL: file).load() == .recoveredFromCorrupt)
        #expect(FileManager.default.fileExists(atPath: file.deletingLastPathComponent().appendingPathComponent("memory.corrupt.json").path))
    }

    @Test func unstableHandlesAreNotSaved() throws {
        let stable = WindowHandle(pid: 100, windowID: 1, isStable: true)
        let unstable = WindowHandle(pid: 100, windowID: 2, isStable: false)
        var memory = WindowMemory()
        let setup = DisplaySetup([displayA])
        for window in [stable, unstable] {
            memory.openChain(window, before: rect(100, 100, 400, 300), on: displayA)
            memory.recordPlaced(
                window,
                PlacedRecord(action: .maximize, layout: nil, placement: .maximize, cycleStep: 0, achieved: v, display: displayA.identity)
            )
            memory.recordLastKnown(window, frame: rect(100, 100, 400, 300), display: displayA, setup: setup)
        }
        let store = MemoryStore(fileURL: file)
        try store.save(memory)
        guard case .loaded(let loaded) = store.load() else {
            Issue.record("expected a loaded memory")
            return
        }
        #expect(Set(loaded.placed.keys) == [stable])
        #expect(Set(loaded.restore.keys) == [stable])
        #expect(loaded.lastKnown(stable, setup: setup) != nil)
        #expect(loaded.lastKnown(unstable, setup: setup) == nil)
    }

    @Test func wellFormedFileOfTheWrongShapeIsCorrupt() throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = Data(#"{"version": 1, "placed": "nope"}"#.utf8)
        try bytes.write(to: file)
        #expect(MemoryStore(fileURL: file).load() == .recoveredFromCorrupt)
        let corrupt = file.deletingLastPathComponent().appendingPathComponent("memory.corrupt.json")
        #expect(try Data(contentsOf: corrupt) == bytes)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func aDirectoryInPlaceOfTheFileIsMovedAside() throws {
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        #expect(MemoryStore(fileURL: file).load() == .recoveredFromCorrupt)
        var isDirectory: ObjCBool = false
        let corrupt = file.deletingLastPathComponent().appendingPathComponent("memory.corrupt.json")
        #expect(FileManager.default.fileExists(atPath: corrupt.path, isDirectory: &isDirectory) && isDirectory.boolValue)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func aDirectoryInPlaceOfTheFileIsNeverOverwritten() throws {
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        #expect(throws: MemoryStoreError.unreadable) { try MemoryStore(fileURL: file).save(sampleMemory()) }
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: file.path, isDirectory: &isDirectory) && isDirectory.boolValue)
    }

    @Test func anUnreadableFileThatCannotBeMovedIsUnavailableAndNeverOverwritten() throws {
        let parent = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let original = Data("precious".utf8)
        try original.write(to: file)
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)
        try manager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: parent.path)
        defer {
            try? manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: parent.path)
            try? manager.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        }
        let store = MemoryStore(fileURL: file)
        #expect(store.load() == .unavailable)
        #expect(throws: MemoryStoreError.unreadable) { try store.save(sampleMemory()) }
        try manager.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        #expect(try Data(contentsOf: file) == original)
    }

    @Test func emptySetupsDoNotSurviveASave() throws {
        let stable = WindowHandle(pid: 100, windowID: 1, isStable: true)
        let unstable = WindowHandle(pid: 100, windowID: 2, isStable: false)
        let onlyUnstable = DisplaySetup([displayB])
        var memory = WindowMemory()
        memory.recordLastKnown(stable, frame: rect(100, 100, 400, 300), display: displayA, setup: DisplaySetup([displayA]))
        memory.recordLastKnown(unstable, frame: rect(100, 100, 400, 300), display: displayB, setup: onlyUnstable)
        let store = MemoryStore(fileURL: file)
        try store.save(memory)
        var expected = memory
        expected.forget(unstable)
        #expect(expected.lastKnown[onlyUnstable] == nil)
        #expect(store.load() == .loaded(expected))
    }
}

private enum JSONValue: Decodable {
    case object([String: JSONValue])
    case array([JSONValue])
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if container.decodeNil() {
            self = .null
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "not JSON")
        }
    }

    var typeName: String {
        switch self {
        case .object: "object"
        case .array: "array"
        case .string: "string"
        case .number: "number"
        case .bool: "bool"
        case .null: "null"
        }
    }

    func collectPaths(at path: String, into paths: inout Set<String>) {
        paths.insert("\(path): \(typeName)")
        switch self {
        case .object(let members):
            for (key, value) in members { value.collectPaths(at: path.isEmpty ? key : "\(path).\(key)", into: &paths) }
        case .array(let elements):
            for element in elements { element.collectPaths(at: "\(path)[]", into: &paths) }
        default:
            break
        }
    }
}

extension MemoryStoreTests {
    /// The file's keys, JSON types and stored case names are what an older Tafl must decode.
    @Test func theFileFormatIsPinnedToItsVersion() throws {
        let message: Comment = """
            The memory file's format changed. A new key must be decoded only if present, so older files \
            still load; then update this list, with no bump. A new or renamed Action or NamedPlacement \
            case, a removed or renamed key an older Tafl requires, or a changed type or encoding can't be \
            decoded by an older Tafl: bump WindowMemory.fileVersion. A bump first needs MemoryStore to \
            read or move aside the version before, because today it refuses it and Tafl then stops saving \
            window memory.
            """
        #expect(WindowMemory.fileVersion == 1, message)
        let actions: Set<String> = [
            "bottom-half",
            "bottom-left",
            "bottom-right",
            "center",
            "center-third",
            "center-two-thirds",
            "display-down",
            "display-left",
            "display-right",
            "display-under-pointer",
            "display-up",
            "first-third",
            "first-two-thirds",
            "larger",
            "last-third",
            "last-two-thirds",
            "left-half",
            "maximize",
            "maximize-height",
            "restore",
            "right-half",
            "smaller",
            "top-half",
            "top-left",
            "top-right",
        ]
        #expect(Set(Action.allCases.map(\.rawValue)) == actions, message)
        let placements: Set<String> = [
            "bottom-half",
            "bottom-left",
            "bottom-right",
            "center-third",
            "center-two-thirds",
            "first-third",
            "first-two-thirds",
            "last-third",
            "last-two-thirds",
            "left-half",
            "maximize",
            "right-half",
            "top-half",
            "top-left",
            "top-right",
        ]
        #expect(Set(NamedPlacement.allCases.map(\.rawValue)) == placements, message)

        try MemoryStore(fileURL: file).save(sampleMemory())
        let root = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: file))
        var paths: Set<String> = []
        root.collectPaths(at: "", into: &paths)
        let expectedPaths: Set<String> = [
            ": object",
            "activeLayout: string",
            "lastDisplays: array",
            "lastDisplays[].frame.origin.x: number",
            "lastDisplays[].frame.origin.y: number",
            "lastDisplays[].frame.origin: object",
            "lastDisplays[].frame.size.height: number",
            "lastDisplays[].frame.size.width: number",
            "lastDisplays[].frame.size: object",
            "lastDisplays[].frame: object",
            "lastDisplays[].identity.model: number",
            "lastDisplays[].identity.name: string",
            "lastDisplays[].identity.serial: number",
            "lastDisplays[].identity.vendor: number",
            "lastDisplays[].identity: object",
            "lastDisplays[].visibleFrame.origin.x: number",
            "lastDisplays[].visibleFrame.origin.y: number",
            "lastDisplays[].visibleFrame.origin: object",
            "lastDisplays[].visibleFrame.size.height: number",
            "lastDisplays[].visibleFrame.size.width: number",
            "lastDisplays[].visibleFrame.size: object",
            "lastDisplays[].visibleFrame: object",
            "lastDisplays[]: object",
            "lastKnown: array",
            "lastKnown[].displays: array",
            "lastKnown[].displays[].model: number",
            "lastKnown[].displays[].name: string",
            "lastKnown[].displays[].serial: number",
            "lastKnown[].displays[].vendor: number",
            "lastKnown[].displays[]: object",
            "lastKnown[].frames: array",
            "lastKnown[].frames[].frame.display.model: number",
            "lastKnown[].frames[].frame.display.name: string",
            "lastKnown[].frames[].frame.display.serial: number",
            "lastKnown[].frames[].frame.display.vendor: number",
            "lastKnown[].frames[].frame.display: object",
            "lastKnown[].frames[].frame.recorded.displayFrame.origin.x: number",
            "lastKnown[].frames[].frame.recorded.displayFrame.origin.y: number",
            "lastKnown[].frames[].frame.recorded.displayFrame.origin: object",
            "lastKnown[].frames[].frame.recorded.displayFrame.size.height: number",
            "lastKnown[].frames[].frame.recorded.displayFrame.size.width: number",
            "lastKnown[].frames[].frame.recorded.displayFrame.size: object",
            "lastKnown[].frames[].frame.recorded.displayFrame: object",
            "lastKnown[].frames[].frame.recorded.frame.origin.x: number",
            "lastKnown[].frames[].frame.recorded.frame.origin.y: number",
            "lastKnown[].frames[].frame.recorded.frame.origin: object",
            "lastKnown[].frames[].frame.recorded.frame.size.height: number",
            "lastKnown[].frames[].frame.recorded.frame.size.width: number",
            "lastKnown[].frames[].frame.recorded.frame.size: object",
            "lastKnown[].frames[].frame.recorded.frame: object",
            "lastKnown[].frames[].frame.recorded.visibleFrame.origin.x: number",
            "lastKnown[].frames[].frame.recorded.visibleFrame.origin.y: number",
            "lastKnown[].frames[].frame.recorded.visibleFrame.origin: object",
            "lastKnown[].frames[].frame.recorded.visibleFrame.size.height: number",
            "lastKnown[].frames[].frame.recorded.visibleFrame.size.width: number",
            "lastKnown[].frames[].frame.recorded.visibleFrame.size: object",
            "lastKnown[].frames[].frame.recorded.visibleFrame: object",
            "lastKnown[].frames[].frame.recorded: object",
            "lastKnown[].frames[].frame.relative.height: number",
            "lastKnown[].frames[].frame.relative.width: number",
            "lastKnown[].frames[].frame.relative.x: number",
            "lastKnown[].frames[].frame.relative.y: number",
            "lastKnown[].frames[].frame.relative: object",
            "lastKnown[].frames[].frame: object",
            "lastKnown[].frames[].window.isStable: bool",
            "lastKnown[].frames[].window.pid: number",
            "lastKnown[].frames[].window.windowID: number",
            "lastKnown[].frames[].window: object",
            "lastKnown[].frames[]: object",
            "lastKnown[]: object",
            "placed: array",
            "placed[].record.achieved.origin.x: number",
            "placed[].record.achieved.origin.y: number",
            "placed[].record.achieved.origin: object",
            "placed[].record.achieved.size.height: number",
            "placed[].record.achieved.size.width: number",
            "placed[].record.achieved.size: object",
            "placed[].record.achieved: object",
            "placed[].record.action: string",
            "placed[].record.cycleStep: number",
            "placed[].record.display.model: number",
            "placed[].record.display.name: string",
            "placed[].record.display.serial: number",
            "placed[].record.display.vendor: number",
            "placed[].record.display: object",
            "placed[].record.layout: string",
            "placed[].record.placement: string",
            "placed[].record: object",
            "placed[].window.isStable: bool",
            "placed[].window.pid: number",
            "placed[].window.windowID: number",
            "placed[].window: object",
            "placed[]: object",
            "restore: array",
            "restore[].record.chainOpen: bool",
            "restore[].record.display.model: number",
            "restore[].record.display.name: string",
            "restore[].record.display.serial: number",
            "restore[].record.display.vendor: number",
            "restore[].record.display: object",
            "restore[].record.displayFrame.origin.x: number",
            "restore[].record.displayFrame.origin.y: number",
            "restore[].record.displayFrame.origin: object",
            "restore[].record.displayFrame.size.height: number",
            "restore[].record.displayFrame.size.width: number",
            "restore[].record.displayFrame.size: object",
            "restore[].record.displayFrame: object",
            "restore[].record.frame.origin.x: number",
            "restore[].record.frame.origin.y: number",
            "restore[].record.frame.origin: object",
            "restore[].record.frame.size.height: number",
            "restore[].record.frame.size.width: number",
            "restore[].record.frame.size: object",
            "restore[].record.frame: object",
            "restore[].record.visibleFrame.origin.x: number",
            "restore[].record.visibleFrame.origin.y: number",
            "restore[].record.visibleFrame.origin: object",
            "restore[].record.visibleFrame.size.height: number",
            "restore[].record.visibleFrame.size.width: number",
            "restore[].record.visibleFrame.size: object",
            "restore[].record.visibleFrame: object",
            "restore[].record: object",
            "restore[].window.isStable: bool",
            "restore[].window.pid: number",
            "restore[].window.windowID: number",
            "restore[].window: object",
            "restore[]: object",
            "savedAt: number",
            "version: number",
        ]
        #expect(paths == expectedPaths, message)
    }
}
