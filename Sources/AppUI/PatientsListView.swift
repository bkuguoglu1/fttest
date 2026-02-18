import SwiftUI
import Domain
import Persistence

public struct PatientsListView: View {
    @StateObject private var vm: PatientsListViewModel
    private let stack: CoreDataStack

    public init(stack: CoreDataStack) {
        self.stack = stack
        _vm = StateObject(wrappedValue: PatientsListViewModel(stack: stack))
    }

    public var body: some View {
        NavigationStack {
            List {
                if vm.filtered.isEmpty {
                    Text("No patients").foregroundStyle(.secondary)
                } else {
                    ForEach(vm.filtered, id: \.id) { p in
                        NavigationLink(destination: PatientDetailView(stack: stack, patient: p)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(p.familyName), \(p.givenName)").font(.headline)
                                if let notes = p.notes, !notes.isEmpty { Text(notes).font(.subheadline).foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
            }
            .searchable(text: $vm.query, prompt: "Search patients")
            .navigationTitle("Patients")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Seed Demo") { Task { await vm.seedDemo() } }
                }
            }
        }
    }
}
