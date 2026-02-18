import SwiftUI
import StreamKit
import ChartsUI
import DeviceKit

public struct LiveTestView: View {
    @StateObject private var vm: LiveTestViewModel
    private let previewMode: Bool
    private let initialThreshold: Double
    private let sampleRateHz: Double
    private let units: String
    private let side: String
    @State private var navigateResults = false
    @State private var smoothingEnabled: Bool = false
    @State private var smoothingWindow: Int = 5

    public init(previewMode: Bool = false, initialThreshold: Double = 0.5, sampleRateHz: Double = 200, units: String = "N", side: String = "R") {
        _vm = StateObject(wrappedValue: LiveTestViewModel(device: previewMode ? MockDeviceManager() : DeviceManager(), initialThreshold: initialThreshold, sampleRateHz: sampleRateHz, units: units, side: side))
        self.previewMode = previewMode
        self.initialThreshold = initialThreshold
        self.sampleRateHz = sampleRateHz
        self.units = units
        self.side = side
    }

    public var body: some View {
        VStack(spacing: 16) {
            // Instantaneous force gauge
            VStack {
                Text(String(format: "%.2f N", vm.instantaneousForce))
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                HStack {
                    Label(String(format: "Peak %.2f N", vm.peak), systemImage: "arrow.up.right")
                    Label(String(format: "Runtime %.2f s", Double(vm.runtimeMs)/1000.0), systemImage: "timer")
                }
                .font(.headline)
            }
            .padding()

            // Chart
            LiveForceChart(
                samples: vm.samplesWindow(),
                t0Ms: vm.t0Marker(),
                tPeakMs: nil,
                tEndMs: nil,
                threshold: vm.threshold,
                showImpulseFill: true,
                showRFDOverlay: true,
                showSmoothedOverlay: smoothingEnabled,
                smoothingWindow: smoothingWindow
            )

            // Controls
            HStack {
                Button("Arm") { vm.arm() }
                Button("Start") { vm.start() }
                Button("End") {
                    vm.end()
                    vm.endTestAndComputeResult()
                    navigateResults = vm.result != nil
                }
                Button("Tare") { vm.tare() }
            }
            .buttonStyle(.bordered)

            // Threshold slider
            VStack(alignment: .leading) {
                Text("Threshold: " + String(format: "%.2f N", vm.threshold))
                Slider(value: Binding(get: { vm.threshold }, set: { vm.setThreshold($0) }), in: 0...5, step: 0.05)
            }
            .padding(.horizontal)

            // Smoothing controls
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Smooth chart", isOn: $smoothingEnabled)
                if smoothingEnabled {
                    Stepper("Window: \(smoothingWindow) samples", value: $smoothingWindow, in: 3...31, step: 2)
                        .accessibilityLabel("Smoothing window")
                }
            }
            .padding(.horizontal)

            Spacer(minLength: 0)
        }
        .padding()
        .navigationTitle("Live Test")
        .navigationDestination(isPresented: $navigateResults) {
            if let res = vm.result {
                ResultsView(result: res, samples: vm.samplesWindow())
            }
        }
        .task {
            if previewMode, let mock = (_vm.wrappedValue as Any) as? MockDeviceManager {
                // optional: preload some replay if needed
                _ = mock
            }
        }
    }
}

#Preview {
    NavigationStack { LiveTestView(previewMode: true, initialThreshold: 0.6, sampleRateHz: 200, units: "N", side: "R") }
}
