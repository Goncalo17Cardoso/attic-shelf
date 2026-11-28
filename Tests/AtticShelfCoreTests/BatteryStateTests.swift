import Testing
@testable import AtticShelfCore

@Suite struct BatteryStateTests {
    @Test func charging() {
        let state = BatteryState.from(powerSource: [
            "Current Capacity": 60, "Max Capacity": 100, "Is Charging": true,
            "Power Source State": "AC Power", "Time to Full Charge": 45, "Time to Empty": 0,
        ], smartBattery: nil)
        #expect(state?.status == .charging)
        #expect(state?.minutesRemaining == 45)
        #expect(state?.percent == 60)
    }

    @Test func chargedOnAC() {
        let state = BatteryState.from(powerSource: [
            "Current Capacity": 100, "Max Capacity": 100, "Is Charging": false,
            "Power Source State": "AC Power", "Time to Full Charge": 0,
        ], smartBattery: nil)
        #expect(state?.status == .charged)
        #expect(state?.minutesRemaining == nil)
    }

    @Test func onBatteryCalculating() {
        let state = BatteryState.from(powerSource: [
            "Current Capacity": 80, "Max Capacity": 100, "Is Charging": false,
            "Power Source State": "Battery Power", "Time to Empty": -1,
        ], smartBattery: nil)
        #expect(state?.status == .onBattery)
        #expect(state?.minutesRemaining == nil)
    }

    @Test func health() {
        let state = BatteryState.from(
            powerSource: ["Current Capacity": 50, "Max Capacity": 100, "Power Source State": "Battery Power"],
            smartBattery: ["CycleCount": 78, "AppleRawMaxCapacity": 4500, "DesignCapacity": 5000]
        )
        #expect(state?.healthPercent == 90)
        #expect(state?.cycleCount == 78)
    }

    @Test func missingCapacityIsNil() {
        #expect(BatteryState.from(powerSource: ["Power Source State": "AC Power"], smartBattery: nil) == nil)
    }
}
