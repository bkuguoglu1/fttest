import SwiftUI
import DeviceKit
import Domain
import Persistence

public struct CalibrationWizardView: View {
    @StateObject private var vm: CalibrationWizardViewModel
    @State private var appliedText: String = ""
    @State private var measuredText: String = ""

    public init(stack: CoreDataStack, deviceId: Identifier, deviceManager: DeviceManaging) {
        _vm = StateObject(wrappedValue: CalibrationWizardViewModel(stack: stack, deviceId: deviceId, deviceManager: deviceManager))
    }

    public var body: some View {
        Form {
            Section("Add calibration point") {
                HStack {
#if os(iOS) || os(tvOS) || os(visionOS)
                    TextField("Applied (N)", text: $appliedText)
                        .keyboardType(.decimalPad)
                    TextField("Measured (N)", text: $measuredText)
                        .keyboardType(.decimalPad)
#else
                    TextField("Applied (N)", text: $appliedText)
                    TextField("Measured (N)", text: $measuredText)
#endif
                    Button("Add") {
                        if let a = Double(appliedText), let m = Double(measuredText) {
                            vm.addPoint(appliedN: a, measuredN: m)
                            appliedText = ""; measuredText = ""
                        }
                    }
                }
                Toggle("Prefer quadratic fit", isOn: $vm.preferQuadratic)
            }
            Section("Points") {
                List(vm.points, id: \.appliedN) { p in
                    HStack { Text(String(format: "%.2f N", p.appliedN)); Spacer(); Text(String(format: "%.2f N", p.rawN)) }
                }
            }
            Section("Fit") {
                Button("Fit") { vm.fit() }
                if let fitted = vm.fitted {
                    VStack(alignment: .leading) {
                        Text(String(format: "RMSE: %.3f N", vm.rmse))
                        if let a = fitted.quadratic { Text(String(format: "a: %.6f", a)) }
                        Text(String(format: "b: %.6f", fitted.slope))
                        Text(String(format: "c: %.6f", fitted.intercept))
                        Text("Degree: \(fitted.degree)")
                    }
                }
                if let warn = vm.warning { Text(warn).foregroundStyle(.orange) }
            }
            Section {
                Button("Save Calibration") { Task { try? await vm.save() } }
                    .disabled(vm.fitted == nil)
            }
        }
        .navigationTitle("Calibration")
    }
}
