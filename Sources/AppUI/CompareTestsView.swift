import SwiftUI
import Charts
import Domain
import Persistence
import StreamKit

public struct CompareTestsView: View {
    @StateObject private var vm: CompareTestsViewModel

    public init(stack: CoreDataStack, patient: Patient) {
        _vm = StateObject(wrappedValue: CompareTestsViewModel(stack: stack, patient: patient))
    }

    public var body: some View {
        VStack(spacing: 12) {
            // Selector
            testSelector

            // Overlay chart aligned at t0
            comparisonChart
        }
        .navigationTitle("Compare Tests")
    }

    private var testSelector: some View {
        List(selection: $vm.selectedTestIds) {
            ForEach(vm.tests, id: \.id) { t in
                testRow(for: t)
            }
        }
#if os(iOS) || os(tvOS) || os(visionOS)
        .environment(\.editMode, .constant(.active))
#endif
        .frame(height: 180)
    }

    private func testRow(for test: Test) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(test.startedAt.formatted(date: .abbreviated, time: .shortened))
                Spacer()
                if let end = test.endedAt {
                    Text("→ \(end.formatted(date: .omitted, time: .shortened))")
                        .foregroundStyle(.secondary)
                }
            }
            if let label = test.label, !label.isEmpty {
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            if let part = test.bodyPart, !part.isEmpty {
                let side = test.side.map { "\($0)-" } ?? ""
                Text("\(side)\(part)").font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .tag(test.id)
    }

    private var comparisonChart: some View {
        Chart {
            ForEach(Array(vm.selectedTestIds), id: \.self) { tid in
                if let samples = vm.samplesByTest[tid], let t0 = vm.t0ByTest[tid] {
                    let shifted = samples.map { TimedSample(timestampMs: $0.timestampMs - t0, value: $0.value) }
                    ForEach(shifted, id: \.timestampMs) { s in
                        LineMark(
                            x: .value("t (ms)", s.timestampMs),
                            y: .value("Force (N)", s.value)
                        )
                        .foregroundStyle(by: .value("Test", String(tid.uuidString.prefix(8))))
                    }
                }
            }
        }
        .chartYAxisLabel("Force (N)")
        .chartXAxisLabel("Aligned time (ms)")
        .frame(height: 260)
        .padding(.horizontal)
    }
}
