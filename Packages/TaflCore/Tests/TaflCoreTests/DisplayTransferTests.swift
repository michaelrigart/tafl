import Testing
@testable import TaflCore

struct DisplayTransferTests {
    @Test func mappedTransfer() {
        #expect(DisplayTransfer.mapped(rect(100, 100, 400, 300), from: v, to: rect(1000, 0, 2000, 1550)) == rect(1200, 150, 800, 600))
    }

    @Test func mappingKeepsAFramePartlyOffScreenWhereItsShareSays() {
        let target = rect(1000, 0, 1000, 775)
        #expect(DisplayTransfer.mapped(rect(900, 700, 300, 200), from: v, to: target) == rect(1900, 675, 300, 200))
    }

    @Test func pullsOnScreen() {
        #expect(DisplayTransfer.pulledOnScreen(rect(900, 700, 300, 200), into: v) == rect(700, 600, 300, 200))
        #expect(DisplayTransfer.pulledOnScreen(rect(0, 0, 1200, 900), into: v) == rect(0, 25, 1000, 775))
    }

    @Test func framesInsideStayPut() {
        #expect(DisplayTransfer.pulledOnScreen(rect(100, 100, 300, 200), into: v) == rect(100, 100, 300, 200))
    }

    @Test func aSourceWithNoWidthOrHeightLeavesTheFrameWhereItIsForKeptOnScreenToJudge() {
        let frame = rect(900, 700, 300, 200)
        #expect(DisplayTransfer.mapped(frame, from: rect(0, 0, 0, 0), to: v) == frame)
        #expect(DisplayTransfer.mapped(frame, from: rect(0, 25, 0, 775), to: v) == frame)
        #expect(DisplayTransfer.mapped(frame, from: rect(0, 25, 1000, 0), to: v) == frame)
        let only = display(v)
        #expect(DisplayTransfer.keptOnScreen(frame, on: only, among: [only]) == rect(700, 600, 300, 200))
    }

    @Test func aFrameSpreadAcrossTwoDisplaysCountsOnBoth() {
        // A sixth of it on each display, with a gap between them: a third on screen in all.
        let left = display(rect(0, 0, 1000, 800))
        var right = display(rect(1400, 0, 1000, 800))
        right.identity.serial = 9
        let frame = rect(900, 100, 600, 100)
        #expect(DisplayTransfer.keptOnScreen(frame, on: left, among: [left, right]) == frame)
    }

    @Test func aFrameWithLessThanAQuarterOnScreenIsPulledOn() {
        let only = display(v)
        #expect(DisplayTransfer.keptOnScreen(rect(950, 100, 400, 300), on: only, among: [only]) == rect(600, 100, 400, 300))
        #expect(DisplayTransfer.keptOnScreen(rect(700, 100, 400, 300), on: only, among: [only]) == rect(700, 100, 400, 300))
        #expect(DisplayTransfer.keptOnScreen(rect(900, 100, 400, 300), on: only, among: [only]) == rect(900, 100, 400, 300))
    }

    struct CarryRow: CustomTestStringConvertible, Sendable {
        var name: String
        var frame: ScreenRect
        var recordedDisplay: ScreenRect?
        var recordedVisible: ScreenRect
        var now: Display
        var expected: ScreenRect

        var testDescription: String { name }
    }

    static func nowWith(frame: ScreenRect? = nil, visible: ScreenRect, of display: Display) -> Display {
        var changed = display
        if let frame { changed.frame = frame }
        changed.visibleFrame = visible
        return changed
    }

    static let carryRows: [CarryRow] = [
        CarryRow(
            name: "unchanged", frame: rect(1200, 150, 800, 600), recordedDisplay: displayB.frame,
            recordedVisible: displayB.visibleFrame, now: displayB, expected: rect(1200, 150, 800, 600)),
        CarryRow(
            name: "the Dock appeared", frame: rect(100, 100, 400, 300), recordedDisplay: displayA.frame,
            recordedVisible: v, now: nowWith(visible: rect(100, 25, 900, 775), of: displayA),
            expected: rect(100, 100, 400, 300)),
        CarryRow(
            name: "the menu bar grew and the Dock moved", frame: rect(1200, 150, 800, 600),
            recordedDisplay: displayB.frame, recordedVisible: displayB.visibleFrame,
            now: nowWith(visible: rect(1000, 60, 1900, 1490), of: displayB), expected: rect(1200, 150, 800, 600)),
        CarryRow(
            name: "moved", frame: rect(1500, 100, 400, 300), recordedDisplay: displayB.frame,
            recordedVisible: displayB.visibleFrame,
            now: nowWith(frame: rect(-2000, 0, 2000, 1550), visible: rect(-2000, 0, 2000, 1550), of: displayB),
            expected: rect(-1500, 100, 400, 300)),
        CarryRow(
            name: "moved and lost some reserved space", frame: rect(1500, 100, 400, 300),
            recordedDisplay: displayB.frame, recordedVisible: displayB.visibleFrame,
            now: nowWith(frame: rect(-2000, 0, 2000, 1550), visible: rect(-2000, 40, 2000, 1510), of: displayB),
            expected: rect(-1500, 100, 400, 300)),
        CarryRow(
            name: "changed size", frame: rect(1500, 100, 400, 300), recordedDisplay: displayB.frame,
            recordedVisible: displayB.visibleFrame,
            now: nowWith(frame: rect(1000, 0, 1000, 775), visible: rect(1000, 0, 1000, 775), of: displayB),
            expected: rect(1250, 50, 200, 150)),
        CarryRow(
            name: "partly off an unchanged display", frame: rect(2700, 100, 400, 300),
            recordedDisplay: displayB.frame, recordedVisible: displayB.visibleFrame, now: displayB,
            expected: rect(2700, 100, 400, 300)),
        CarryRow(
            name: "partly off a moved display", frame: rect(2900, 100, 400, 300), recordedDisplay: displayB.frame,
            recordedVisible: displayB.visibleFrame,
            now: nowWith(frame: rect(-5000, 0, 2000, 1550), visible: rect(-5000, 0, 2000, 1550), of: displayB),
            expected: rect(-3100, 100, 400, 300)),
        CarryRow(
            name: "partly off a resized display", frame: rect(2800, 100, 400, 300), recordedDisplay: displayB.frame,
            recordedVisible: displayB.visibleFrame,
            now: nowWith(frame: rect(1000, 0, 1000, 775), visible: rect(1000, 0, 1000, 775), of: displayB),
            expected: rect(1900, 50, 200, 150)),
        CarryRow(
            name: "no recorded display frame, visible frame unchanged", frame: rect(100, 100, 400, 300),
            recordedDisplay: nil, recordedVisible: v, now: displayA, expected: rect(100, 100, 400, 300)),
        CarryRow(
            name: "no recorded display frame, the Dock appeared", frame: rect(100, 100, 400, 300),
            recordedDisplay: nil, recordedVisible: v, now: nowWith(visible: rect(100, 25, 900, 775), of: displayA),
            expected: rect(190, 100, 360, 300)),
    ]

    @Test(arguments: carryRows)
    func carriedFollowsTheDisplayItWasRecordedOn(_ row: CarryRow) {
        let carried = DisplayTransfer.carried(
            row.frame, recordedDisplay: row.recordedDisplay, recordedVisible: row.recordedVisible, to: row.now)
        #expect(carried == row.expected)
    }
}
