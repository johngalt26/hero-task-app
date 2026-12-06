import SwiftUI
import SwiftData

struct PlanListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.vpTheme) private var theme
    @Query(sort: \Plan.createdAt, order: .reverse) private var plans: [Plan]
    @State private var showingNewPlan = false
    @State private var query = ""
    @State private var planToDelete: Plan?
    @State private var showDeleteConfirm = false

    private var filtered: [Plan] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return plans }
        return plans.filter { $0.title.lowercased().contains(q) }
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Kế hoạch")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(theme.text)
                        .padding(.top, 8)

                    searchBar

                    if filtered.isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: 12) {
                            ForEach(filtered) { plan in
                                NavigationLink(value: plan) {
                                    PlanCard(plan: plan)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        planToDelete = plan
                                        showDeleteConfirm = true
                                    } label: {
                                        Label("Xoá", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .vpHideNavBar()
        .navigationDestination(for: Plan.self) { plan in
            PlanDetailView(plan: plan)
        }
        .sheet(isPresented: $showingNewPlan) { NewPlanSheet() }
        .confirmationDialog("Xoá kế hoạch?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Xoá", role: .destructive) {
                if let plan = planToDelete { modelContext.delete(plan) }
            }
            Button("Huỷ", role: .cancel) { }
        } message: {
            if let plan = planToDelete {
                Text("'\(plan.title)' và \(plan.safeTasks.count) task sẽ bị xoá vĩnh viễn.")
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(theme.text2)
            TextField("Tìm kế hoạch", text: $query)
                .textFieldStyle(.plain)
                .foregroundStyle(theme.text)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.text3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(theme.cardAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 44))
                .foregroundStyle(theme.text2)
            Text(plans.isEmpty ? "Chưa có plan nào" : "Không tìm thấy plan")
                .font(.headline).foregroundStyle(theme.text)
            if plans.isEmpty {
                Text("Nhấn nút mic để bắt đầu plan đầu tiên.")
                    .font(.subheadline).foregroundStyle(theme.text2)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }
}

extension View {
    func vpHideNavBar() -> some View {
        #if os(iOS)
        return self.toolbar(.hidden, for: .navigationBar)
        #else
        return self
        #endif
    }
}

private struct PlanCard: View {
    let plan: Plan
    @Environment(\.vpTheme) private var theme

    var body: some View {
        let total = plan.safeTasks.count
        let done = plan.safeTasks.filter(\.isCompleted).count
        let pct = total == 0 ? 0 : Double(done) / Double(total)

        GlassCard {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(LinearGradient(colors: [theme.accent.opacity(0.18), theme.accent2.opacity(0.08)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 48, height: 48)
                    Image(systemName: "waveform")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.accent)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(plan.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(theme.text)
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        Text("\(done)/\(total) việc")
                            .font(.caption).foregroundStyle(theme.text2)
                        Text("·").foregroundStyle(theme.text3)
                        Text(plan.createdAt.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption).foregroundStyle(theme.text2)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.cardAlt).frame(height: 6)
                            Capsule().fill(theme.accent)
                                .frame(width: max(6, geo.size.width * pct), height: 6)
                        }
                    }
                    .frame(height: 6)
                    .padding(.top, 4)
                }
            }
            .padding(16)
        }
    }
}

#Preview {
    NavigationStack { PlanListView() }
        .modelContainer(for: [Plan.self, PlanTask.self], inMemory: true)
}
