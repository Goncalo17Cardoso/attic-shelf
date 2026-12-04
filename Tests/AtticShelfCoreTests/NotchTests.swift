import CoreGraphics
import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct NotchGeometryTests {
    @Test func notchBetweenTheTwoMenuBarAreas() {
        let rect = NotchGeometry.notchRect(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            leftArea: CGRect(x: 0, y: 950, width: 663, height: 32),
            rightArea: CGRect(x: 848, y: 950, width: 664, height: 32),
            topInset: 32
        )
        #expect(rect == CGRect(x: 663, y: 950, width: 185, height: 32))
    }

    @Test func noNotchWithoutTopInset() {
        #expect(NotchGeometry.notchRect(screenFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080), leftArea: nil, rightArea: nil, topInset: 0) == nil)
    }

    @Test func secondaryScreenOffset() {
        let rect = NotchGeometry.notchRect(
            screenFrame: CGRect(x: 1920, y: 0, width: 1512, height: 982),
            leftArea: CGRect(x: 1920, y: 950, width: 663, height: 32),
            rightArea: CGRect(x: 2768, y: 950, width: 664, height: 32),
            topInset: 32
        )
        #expect(rect?.minX == 2583)
        #expect(rect?.width == 185)
    }
}

@Suite struct NotchSupportTests {
    @Test func macsWithNotchButNoOfficialIsland() {
        #expect(NotchSupport.automaticallyEnabled(modelIdentifier: "Mac16,8", hasNotch: true))
        #expect(NotchSupport.automaticallyEnabled(modelIdentifier: "MacBookPro18,3", hasNotch: true))
        #expect(NotchSupport.automaticallyEnabled(modelIdentifier: "Mac15,12", hasNotch: true))
    }

    @Test func unknownOrNewerModelsStayOff() {
        #expect(!NotchSupport.automaticallyEnabled(modelIdentifier: "Mac18,1", hasNotch: true))
    }

    @Test func noNotchNeverEnabled() {
        #expect(!NotchSupport.automaticallyEnabled(modelIdentifier: "Mac16,8", hasNotch: false))
        #expect(!NotchSupport.isEnabled(setting: true, modelIdentifier: "Mac16,8", hasNotch: false))
    }

    @Test func settingOverridesAutomaticChoice() {
        #expect(NotchSupport.isEnabled(setting: true, modelIdentifier: "Mac18,1", hasNotch: true))
        #expect(!NotchSupport.isEnabled(setting: false, modelIdentifier: "Mac16,8", hasNotch: true))
        #expect(NotchSupport.isEnabled(setting: nil, modelIdentifier: "Mac16,8", hasNotch: true))
    }
}

@Suite struct FileShelfTests {
    let a = URL(fileURLWithPath: "/tmp/a.pdf")
    let b = URL(fileURLWithPath: "/tmp/b.png")

    @Test func addKeepsOrderAndSkipsDuplicates() {
        var shelf = FileShelf()
        shelf.add([a, b, a])
        #expect(shelf.items == [a, b])
        shelf.add([a])
        #expect(shelf.items == [a, b])
    }

    @Test func removeAndClear() {
        var shelf = FileShelf()
        shelf.add([a, b])
        shelf.remove(a)
        #expect(shelf.items == [b])
        shelf.clear()
        #expect(shelf.items.isEmpty)
    }

    @Test func missingFilesArePruned() throws {
        let real = FileManager.default.temporaryDirectory.appending(path: "shelf-\(UUID().uuidString).txt")
        try Data("x".utf8).write(to: real)
        var shelf = FileShelf()
        shelf.add([real, URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString)")])
        shelf.pruneMissing()
        #expect(shelf.items == [real])
    }
}

@Suite struct NotchHoverTests {
    // Notch on a 982 pt high screen: x 663…848, y 950…982 (AppKit coordinates).
    let collapsed = CGRect(x: 663, y: 950, width: 185, height: 32)
    let expanded = CGRect(x: 495.5, y: 786, width: 520, height: 196)

    @Test func entersWhenPointerIsOnTheNotch() {
        #expect(NotchHover.shouldExpand(pointer: CGPoint(x: 700, y: 970), collapsed: collapsed, expanded: expanded, isExpanded: false))
        #expect(!NotchHover.shouldExpand(pointer: CGPoint(x: 600, y: 970), collapsed: collapsed, expanded: expanded, isExpanded: false))
    }

    @Test func staysOpenAnywhereOverThePanel() {
        #expect(NotchHover.shouldExpand(pointer: CGPoint(x: 520, y: 800), collapsed: collapsed, expanded: expanded, isExpanded: true))
    }

    @Test func closesWhenPointerLeavesThePanel() {
        #expect(!NotchHover.shouldExpand(pointer: CGPoint(x: 520, y: 700), collapsed: collapsed, expanded: expanded, isExpanded: true))
        #expect(!NotchHover.shouldExpand(pointer: CGPoint(x: 1200, y: 970), collapsed: collapsed, expanded: expanded, isExpanded: true))
    }

    @Test func topEdgeOfTheScreenCounts() {
        // The pointer can't go above the screen, so the very top row must open it.
        #expect(NotchHover.shouldExpand(pointer: CGPoint(x: 750, y: 982), collapsed: collapsed, expanded: expanded, isExpanded: false))
    }
}
