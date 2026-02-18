import SwiftUI
import Domain
import Persistence

public struct TestSetupView: View {
    @StateObject private var vm: TestSetupViewModel
    @State private var navigateLive = false
    @State private var saved: TestSetupViewModel.SavedContext?

    public init(stack: CoreDataStack) {
        _vm = StateObject(wrappedValue: TestSetupViewModel(stack: stack))
    }

    public var body: some View {
        Form {
            Section("Patient") {
                Picker("Select", selection: $vm.selectedPatient) {
                    ForEach(vm.patients, id: \.id) { p in
                        Text("\(p.familyName), \(p.givenName)").tag(Optional(p))
                    }
                }
            }
            Section("Protocol") {
                Picker("Preset", selection: $vm.selectedPreset) {
                    ForEach(presets, id: \.self) { pr in
                        Text(pr.name).tag(pr)
                    }
                }
                Stepper(value: $vm.selectedPreset.durationSec, in: 1...120) { Text("Duration: \(vm.selectedPreset.durationSec) s") }
                HStack { Text("Threshold"); Slider(value: $vm.selectedPreset.thresholdN, in: 0...10, step: 0.05); Text(String(format: "%.2f N", vm.selectedPreset.thresholdN)).frame(width: 80) }
                HStack { Text("Sample Rate"); Slider(value: $vm.selectedPreset.sampleRateHz, in: 50...1000, step: 10); Text("\(Int(vm.selectedPreset.sampleRateHz)) Hz").frame(width: 80) }
                Picker("Side", selection: $vm.selectedSide) {
                    ForEach(TestSide.allCases, id: \.self) { s in Text(s.rawValue).tag(s) }
                }
                TextField("Units", text: Binding(get: { vm.selectedPreset.units }, set: { vm.selectedPreset.units = $0 }))
            }
            Section("Notes") {
                TextField("Optional", text: $vm.notes, axis: .vertical)
            }
            Section {
                Button("Continue") {
                    Task {
                        do {
                            let ctx = try await vm.saveAndCreateTest(deviceId: UUID())
                            self.saved = ctx
                            self.navigateLive = true
                        } catch {
                        }
                    }
                }.disabled(vm.selectedPatient == nil)
            }
        }
        .navigationDestination(isPresented: $navigateLive) {
            if let s = saved {
                LiveTestView(previewMode: false, initialThreshold: s.preset.thresholdN, sampleRateHz: s.preset.sampleRateHz, units: s.preset.units, side: s.side.rawValue)
            } else {
                EmptyView()
            }

        }
        .navigationTitle("Test Setup")
    }

    private var presets: [TestProtocolPreset] {
        [
            .init(name: "Default", durationSec: 10, thresholdN: 0.5, units: "N", sampleRateHz: 200),
            .init(name: "Fast", durationSec: 5, thresholdN: 0.7, units: "N", sampleRateHz: 500),
            .init(name: "Slow", durationSec: 20, thresholdN: 0.3, units: "N", sampleRateHz: 100)
        ]
    }
}

#Preview {
    NavigationStack { TestSetupView(stack: CoreDataStack()) }
}
