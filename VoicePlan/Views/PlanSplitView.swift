// Deprecated by RootTabView in Phase 4a. Kept for potential macOS NavigationSplitView restoration in Phase 4b.
#if os(macOS)
import SwiftUI
import SwiftData

struct PlanSplitView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plan.createdAt, order: .reverse) private var plans: [Plan]
    @State private var selectedPlan: Plan?
    @State private var showingNewPlan = false

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedPlan) {
                ForEach(plans) { plan in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plan.title)
                            .font(.headline)
                            .lineLimit(2)
                        Text("\(plan.safeTasks.count) tasks")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                    .tag(plan)
                }
                .onDelete { offsets in
                    let toDelete = offsets.map { plans[$0] }
                    toDelete.forEach { modelContext.delete($0) }
                }
            }
            .navigationTitle("Hero Task")
            .toolbar {
                ToolbarItem {
                    Button {
                        showingNewPlan = true
                    } label: {
                        Label("Plan mới", systemImage: "plus")
                    }
                }
            }
            .frame(minWidth: 220)
        } detail: {
            if let plan = selectedPlan {
                PlanDetailView(plan: plan)
            } else {
                ContentUnavailableView(
                    "Chưa chọn plan",
                    systemImage: "mic.circle",
                    description: Text("Chọn plan bên trái hoặc nhấn + để tạo mới.")
                )
            }
        }
        .sheet(isPresented: $showingNewPlan) {
            NewPlanSheet()
                .frame(minWidth: 480, minHeight: 580)
        }
    }
}
#endif
