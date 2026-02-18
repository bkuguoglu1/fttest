import SwiftUI
import ChartsUI
import StreamKit

public struct DemoDashboardView: View {
    @StateObject private var vm = DemoDashboardViewModel()

    public init() {}

    public var body: some View {
        NavigationStack {
            List(vm.items, id: \.id) { item in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(item.patient.familyName), \(item.patient.givenName)").font(.headline)
                        Spacer()
                        Text(item.session.date.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 16) {
                        Label(String(format: "Peak %.2f N", item.result.peak), systemImage: "arrow.up.right")
                        Label(String(format: "TTP %.0f ms", Double(item.result.timeToPeakMs)), systemImage: "timer")
                        Label(String(format: "RFD %.2f N/s", item.result.rfd), systemImage: "speedometer")
                    }
                    .font(.caption)
                    if let label = item.test.label, !label.isEmpty {
                        Text(label).font(.subheadline).foregroundStyle(.secondary)
                    }
                    LiveForceChart(
                        samples: item.samples,
                        t0Ms: item.result.t0Ms,
                        tPeakMs: item.result.tPeakMs,
                        tEndMs: nil,
                        threshold: 0
                    )
                    .frame(height: 140)
                }
                .padding(.vertical, 8)
            }
            .navigationTitle("Demo Dashboard")
        }
    }
}

#Preview {
    DemoDashboardView()
}
