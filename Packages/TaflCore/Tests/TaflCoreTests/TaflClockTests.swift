import Testing
@testable import TaflCore

@Test func systemClockMeasuresFromCreation() async throws {
    let clock = SystemClock()
    try await clock.sleep(for: .milliseconds(5))
    #expect(clock.now >= .milliseconds(5))
    #expect(clock.now < .seconds(5))
}
