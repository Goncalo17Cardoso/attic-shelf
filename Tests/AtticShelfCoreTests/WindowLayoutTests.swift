import CoreGraphics
import Testing
@testable import AtticShelfCore

@Suite struct WindowLayoutTests {
    let visible = CGRect(x: 0, y: 25, width: 1440, height: 875)
    let current = CGRect(x: 10, y: 40, width: 800, height: 600)

    func frame(_ position: WindowPosition, in visible: CGRect? = nil) -> CGRect {
        WindowLayout.frame(for: position, visibleFrame: visible ?? self.visible, current: current)
    }

    @Test func halves() {
        #expect(frame(.leftHalf) == CGRect(x: 0, y: 25, width: 720, height: 875))
        #expect(frame(.rightHalf) == CGRect(x: 720, y: 25, width: 720, height: 875))
        #expect(frame(.topHalf) == CGRect(x: 0, y: 25, width: 1440, height: 437))
        #expect(frame(.bottomHalf) == CGRect(x: 0, y: 462, width: 1440, height: 438))
    }

    @Test func quarters() {
        #expect(frame(.topLeft) == CGRect(x: 0, y: 25, width: 720, height: 437))
        #expect(frame(.bottomRight) == CGRect(x: 720, y: 462, width: 720, height: 438))
    }

    @Test func maximizeAndCenter() {
        #expect(frame(.maximize) == visible)
        #expect(frame(.center) == CGRect(x: 320, y: 162, width: 800, height: 600))
    }

    @Test func centerClampsOversizedWindow() {
        let big = WindowLayout.frame(for: .center, visibleFrame: visible, current: CGRect(x: 0, y: 0, width: 3000, height: 2000))
        #expect(big == visible)
    }

    @Test func oddWidthHasNoGapOrOverlap() {
        let odd = CGRect(x: 0, y: 25, width: 1441, height: 875)
        let left = frame(.leftHalf, in: odd)
        let right = frame(.rightHalf, in: odd)
        #expect(left.width + right.width == 1441)
        #expect(left.maxX == right.minX)
    }

    @Test func secondaryScreens() {
        let above = WindowLayout.axVisibleFrame(screenVisibleFrame: CGRect(x: 0, y: 900, width: 1920, height: 1055), primaryScreenHeight: 900)
        #expect(above == CGRect(x: 0, y: -1055, width: 1920, height: 1055))
        let left = WindowLayout.axVisibleFrame(screenVisibleFrame: CGRect(x: -1920, y: 0, width: 1920, height: 1080), primaryScreenHeight: 900)
        #expect(left.minX == -1920)
        #expect(left.minY == -180)
    }

    @Test func screenWithLargestOverlapWins() {
        let screens = [CGRect(x: 0, y: 0, width: 1440, height: 900), CGRect(x: 1440, y: 0, width: 1920, height: 1080)]
        let straddling = CGRect(x: 1300, y: 100, width: 600, height: 400)
        #expect(WindowLayout.screenIndex(containing: straddling, screens: screens) == 1)
        #expect(WindowLayout.screenIndex(containing: CGRect(x: 5000, y: 0, width: 10, height: 10), screens: screens) == nil)
    }

    @Test func actionMapping() {
        #expect(WindowPosition(.bottomLeft) == .bottomLeft)
        #expect(WindowPosition(.clipboard) == nil)
    }
}
