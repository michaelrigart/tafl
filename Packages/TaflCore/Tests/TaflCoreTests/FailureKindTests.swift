import Testing
@testable import TaflCore

struct FailureKindTests {
    @Test func categoriesAreDistinctAndCarryNoAppName() {
        let app = "Safari"
        let kinds: [FailureKind] = [
            .noWindow, .notResponding(app: app), .sizeRefused(app: app), .cannotMove, .fullscreen,
            .movedDuringPlacement, .noDisplayThatWay, .permissionMissing,
        ]
        let categories = kinds.map(\.category)
        #expect(categories.allSatisfy { !$0.isEmpty && !$0.contains(app) })
        #expect(Set(categories).count == kinds.count)
        #expect(Set(categories) == FailureKind.categories)
        #expect(FailureKind.notResponding(app: app).message.contains(app))
    }
}
