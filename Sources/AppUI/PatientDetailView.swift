import SwiftUI
import Domain
import Persistence
import Charts
import ChartsUI

public struct PatientDetailView: View {
    @StateObject private var vm: PatientDetailViewModel
    @FocusState private var notesFocused: Bool
    @State private var notesFirstResponder: Bool = false
    @State private var mode: DetailMode = .sessions
    private let stack: CoreDataStack

    public init(stack: CoreDataStack, patient: Patient) {
        self.stack = stack
        _vm = StateObject(wrappedValue: PatientDetailViewModel(stack: stack, patient: patient))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Notes
                Section {
                    FocusableTextView(text: $vm.notes, isFirstResponder: $notesFirstResponder)
                        .frame(minHeight: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.quaternary, lineWidth: 1)
                        )
                } header: { Text("Notes").font(.headline) }

                HStack {
                    Spacer()
                    NavigationLink("Compare Tests") {
                        CompareTestsView(stack: stack, patient: vm.patient)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Picker("Detail Mode", selection: $mode) {
                    ForEach(DetailMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if mode == .sessions {
                    Section {
                        ForEach(vm.sessions, id: \.id) { s in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(s.date.formatted(date: .abbreviated, time: .shortened)).bold()
                                if let items = vm.testItemsBySession[s.id] {
                                    ForEach(items, id: \.id) { item in
                                        NavigationLink {
                                            TestDetailView(item: item)
                                        } label: {
                                            testSummaryRow(for: item)
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                            Divider()
                        }
                    } header: { Text("Sessions").font(.headline) }
                } else {
                    Section {
                        ForEach(vm.categoryGroups) { group in
                            Section {
                                if group.sideGroups.count > 1 {
                                    NavigationLink {
                                        CategoryComparisonView(group: group)
                                    } label: {
                                        Label("Compare all sides", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                                            .font(.subheadline)
                                    }
                                }

                                ForEach(group.sideGroups) { side in
                                    NavigationLink {
                                        CategoryDetailView(title: "\(group.title) – \(side.title)", items: side.items)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack {
                                                Text(side.title).font(.subheadline)
                                                Spacer()
                                                Text(side.latestDate.formatted(date: .abbreviated, time: .shortened))
                                                    .foregroundStyle(.secondary)
                                            }
                                            HStack(spacing: 12) {
                                                Label("\(side.items.count) runs", systemImage: "list.number")
                                                Label(String(format: "Avg %.2f N", side.averagePeak), systemImage: "chart.line.uptrend.xyaxis")
                                            }
                                            .font(.caption)
                                        }
                                        .padding(.vertical, 6)
                                    }
                                }
                            } header: {
                                Text(group.title).font(.headline)
                            }
                        }
                    }
                }

                // Trend chart
                Section {
                    Chart(vm.peakTrend, id: \.0) { pt in
                        LineMark(
                            x: .value("Date", pt.0),
                            y: .value("Peak", pt.1)
                        )
                        PointMark(
                            x: .value("Date", pt.0),
                            y: .value("Peak", pt.1)
                        )
                    }
                    .frame(height: 200)
                } header: { Text("Peak Trend").font(.headline) }

            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { notesFocused = false; notesFirstResponder = false }
            }
        }
        .navigationTitle("\(vm.patient.familyName), \(vm.patient.givenName)")
    }
}

func testSummaryRow(for item: PatientDetailViewModel.TestItem) -> some View {
    VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 12) {
            Image(systemName: "waveform")
            Text(item.test.startedAt.formatted(date: .abbreviated, time: .shortened))
            if let end = item.test.endedAt {
                Text("→ \(end.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary)
            }
            Spacer()
            Text(String(format: "Peak %.2f N", item.result.peak)).font(.caption)
        }
        if let label = item.test.label, !label.isEmpty {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
        if let part = item.test.bodyPart, !part.isEmpty {
            let side = item.test.side.map { "\($0)-" } ?? ""
            Text("\(side)\(part)").font(.caption).foregroundStyle(.secondary)
        }
    }
}

private enum DetailMode: String, CaseIterable {
    case sessions = "Sessions"
    case categories = "Categories"
}

private struct CategoryDetailView: View {
    let title: String
    let items: [PatientDetailViewModel.TestItem]

    var body: some View {
        List {
            ForEach(items.sorted(by: { $0.test.startedAt > $1.test.startedAt })) { item in
                NavigationLink {
                    TestDetailView(item: item)
                } label: {
                    testSummaryRow(for: item)
                }
            }
        }
        .navigationTitle(title)
        .toolbar {
            if !items.isEmpty {
                NavigationLink("Compare") {
                    MultiTestComparisonView(tests: items.map { makeTestData(from: $0, prefix: title) })
                }
            }
        }
    }
}

private struct TestDetailView: View {
    let item: PatientDetailViewModel.TestItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                metrics
                LiveForceChart(
                    samples: item.samples,
                    t0Ms: item.result.t0Ms,
                    tPeakMs: item.result.tPeakMs,
                    tEndMs: nil,
                    threshold: 0
                )
                .frame(height: 220)
            }
            .padding()
        }
        .navigationTitle(item.test.label ?? "Test")
    }

    private var metrics: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            gridRow(label: "Peak", value: String(format: "%.2f N", item.result.peak))
            gridRow(label: "Time to Peak", value: "\(item.result.timeToPeakMs) ms")
            gridRow(label: "Impulse", value: String(format: "%.2f N·s", item.result.impulse))
            gridRow(label: "RFD", value: String(format: "%.2f N/s", item.result.rfd))
            gridRow(label: "Fatigue", value: String(format: "%.0f%%", item.result.fatigueIndex * 100))
            if let part = item.test.bodyPart {
                gridRow(label: "Body Part", value: part)
            }
            if let side = item.test.side {
                gridRow(label: "Side", value: side)
            }
        }
    }

    private func gridRow(label: String, value: String) -> some View {
        GridRow {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline)
        }
    }
}

private struct CategoryComparisonView: View {
    let group: PatientDetailViewModel.CategoryGroup

    var body: some View {
        MultiTestComparisonView(tests: group.sideGroups.flatMap { side in
            side.items.map { makeTestData(from: $0, prefix: "\(side.title) · \(group.title)") }
        })
        .navigationTitle("Compare \(group.title)")
    }
}

private func makeTestData(from item: PatientDetailViewModel.TestItem, prefix: String) -> TestData {
    let label = "\(prefix) – \(item.test.startedAt.formatted(date: .abbreviated, time: .shortened))"
    return TestData(id: item.id, date: item.test.startedAt, label: label, result: item.result, samples: item.samples)
}
