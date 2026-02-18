import SwiftUI
import Persistence
import DeviceKit
import Domain

public struct ConnectDeviceView: View {
    public init() {}
    @State private var stack = CoreDataStack(kind: .inMemory)
    public var body: some View {
        TabView {
            NavigationStack {
                PatientsListView(stack: stack)
                    .navigationTitle("Patients")
            }
            .tabItem { Label("Patients", systemImage: "person.3") }

            NavigationStack {
                TestSetupView(stack: stack)
                    .navigationTitle("New Test")
            }
            .tabItem { Label("New Test", systemImage: "waveform.path.ecg") }

            NavigationStack {
                CalibrationWizardView(stack: stack, deviceId: UUID(), deviceManager: MockDeviceManager())
                    .navigationTitle("Calibration")
            }
            .tabItem { Label("Calibration", systemImage: "wrench.and.screwdriver") }

            NavigationStack {
                DemoDashboardView()
                    .navigationTitle("Demo Dashboard")
            }
            .tabItem { Label("Demo", systemImage: "chart.xyaxis.line") }
        }
    }
}

#Preview {
    ConnectDeviceView()
}
