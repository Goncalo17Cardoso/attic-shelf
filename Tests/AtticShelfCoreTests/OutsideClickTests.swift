import CoreGraphics
import Testing
@testable import AtticShelfCore

@Suite struct OutsideClickTests {
    // Panel at AppKit (1000, 500, 340, 600) on a primary screen 1117 pt high.
    let panel = CGRect(x: 1000, y: 500, width: 340, height: 600)

    @Test func convertsAppKitFrameToEventCoordinates() {
        let converted = OutsideClick.eventFrame(appKitFrame: panel, primaryScreenHeight: 1117)
        #expect(converted == CGRect(x: 1000, y: 17, width: 340, height: 600))
    }

    @Test func clickInsidePanelPassesThrough() {
        let frame = OutsideClick.eventFrame(appKitFrame: panel, primaryScreenHeight: 1117)
        #expect(!OutsideClick.isOutside(CGPoint(x: 1100, y: 300), panels: [frame]))
    }

    @Test func clickOnDesktopIsOutside() {
        let frame = OutsideClick.eventFrame(appKitFrame: panel, primaryScreenHeight: 1117)
        #expect(OutsideClick.isOutside(CGPoint(x: 200, y: 700), panels: [frame]))
    }

    @Test func noPanelsMeansNothingIsOutside() {
        #expect(!OutsideClick.isOutside(CGPoint(x: 200, y: 700), panels: []))
    }
}
