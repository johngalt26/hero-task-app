import SwiftUI

struct ProgressRing<Content: View>: View {
    var progress: Double
    var size: CGFloat = 84
    var stroke: CGFloat = 9
    var color: Color
    var trackColor: Color
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: stroke)
            Circle()
                .trim(from: 0, to: max(0.0001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.45), value: progress)
            content()
        }
        .frame(width: size, height: size)
    }
}

extension ProgressRing where Content == EmptyView {
    init(progress: Double, size: CGFloat = 84, stroke: CGFloat = 9, color: Color, trackColor: Color) {
        self.init(progress: progress, size: size, stroke: stroke, color: color, trackColor: trackColor) { EmptyView() }
    }
}

struct PriorityChip: View {
    let priority: TaskPriority
    @Environment(\.vpTheme) private var theme

    var body: some View {
        let c = theme.priorityColors(priority)
        return HStack(spacing: 4) {
            Circle().fill(c.fg).frame(width: 6, height: 6)
            Text(priority.label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(c.fg)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(c.bg, in: Capsule())
    }
}

struct BigButton: View {
    enum Variant { case primary, secondary, danger }
    var title: String
    var icon: String? = nil
    var variant: Variant = .primary
    var disabled: Bool = false
    var action: () -> Void
    @Environment(\.vpTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title).font(.body.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(fg)
            .background(bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }

    private var bg: Color {
        switch variant {
        case .primary: return theme.accent
        case .secondary: return theme.cardAlt
        case .danger: return theme.red.opacity(theme.dark ? 0.22 : 0.12)
        }
    }

    private var fg: Color {
        switch variant {
        case .primary: return .white
        case .secondary: return theme.text
        case .danger: return theme.red
        }
    }
}

struct GlassCard<Content: View>: View {
    var radius: CGFloat = 20
    @ViewBuilder var content: () -> Content
    @Environment(\.vpTheme) private var theme

    var body: some View {
        content()
            .background(theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(theme.sep, lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(theme.dark ? 0.4 : 0.05), radius: 18, y: 8)
    }
}

struct StreakPill: View {
    let count: Int
    @Environment(\.vpTheme) private var theme
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill").font(.caption2)
            Text("\(count)").font(.caption.weight(.bold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .foregroundStyle(theme.orange)
        .background(theme.orange.opacity(theme.dark ? 0.18 : 0.12), in: Capsule())
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    @Environment(\.vpTheme) private var theme
    var body: some View {
        HStack {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(theme.text2)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.text2)
            }
        }
    }
}

enum GlassTab: String, CaseIterable {
    case today, plans, settings
    var label: String {
        switch self {
        case .today: return "Hôm nay"
        case .plans: return "Kế hoạch"
        case .settings: return "Cài đặt"
        }
    }
    var icon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .plans: return "rectangle.stack.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct GlassTabBar: View {
    @Binding var active: GlassTab
    var onPlus: () -> Void
    @Environment(\.vpTheme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(GlassTab.allCases, id: \.self) { tab in
                    let on = active == tab
                    Button {
                        withAnimation(.snappy(duration: 0.22)) { active = tab }
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 17, weight: .semibold))
                            Text(tab.label)
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(on ? theme.accent : theme.text2)
                        .frame(width: 64, height: 48)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(theme.glassBorder, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.18), radius: 18, y: 8)

            Button(action: onPlus) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(
                        LinearGradient(colors: [theme.accent, theme.accent2], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: Circle()
                    )
                    .shadow(color: theme.accent.opacity(0.5), radius: 14, y: 6)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }
}

struct EmptyToday: View {
    var onTapMic: () -> Void
    @Environment(\.vpTheme) private var theme
    @State private var breathe = false

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                // Outer ring (breathing)
                Circle()
                    .stroke(theme.accent.opacity(0.18), lineWidth: 1.5)
                    .frame(width: 170, height: 170)
                    .scaleEffect(breathe ? 1.06 : 1.0)
                    .opacity(breathe ? 0.55 : 1.0)
                Circle()
                    .fill(LinearGradient(colors: [theme.accent.opacity(0.18), theme.accent2.opacity(0.05)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 140, height: 140)
                Image(systemName: "waveform")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [theme.accent, theme.accent2],
                                                    startPoint: .top, endPoint: .bottom))
                    .scaleEffect(breathe ? 1.04 : 1.0)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    breathe = true
                }
            }

            VStack(spacing: 6) {
                Text("Chưa có gì hôm nay")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(theme.text)
                Text("Nhấn mic để bắt đầu nói plan đầu tiên.")
                    .font(.subheadline)
                    .foregroundStyle(theme.text2)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 40)

            Button(action: onTapMic) {
                Label("Nói plan", systemImage: "mic.fill")
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 22).padding(.vertical, 12)
                    .background(theme.accent, in: Capsule())
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }
}
