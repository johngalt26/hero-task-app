import SwiftUI

struct SettingsView: View {
    @Environment(\.vpTheme) private var theme
    @EnvironmentObject private var themeStore: ThemeStore
    @AppStorage("default_focus_minutes") private var defaultFocus: Int = 25
    @AppStorage("notifications_enabled") private var notificationsEnabled: Bool = true
    @AppStorage("icloud_sync_enabled") private var iCloudSync: Bool = true
    @State private var showingAPI = false

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Cài đặt")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(theme.text)
                        .padding(.top, 8)

                    group(title: "AI") {
                        row(icon: "key.fill", tint: theme.accent, label: "API Key & Provider", trailing: chevron) {
                            showingAPI = true
                        }
                    }

                    group(title: "Giao diện") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Màu nhấn")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(theme.text)
                                .padding(.horizontal, 14).padding(.top, 12)
                            HStack(spacing: 10) {
                                ForEach(Accent.allCases) { accent in
                                    let on = themeStore.accent == accent
                                    Button { themeStore.accent = accent } label: {
                                        ZStack {
                                            Circle()
                                                .fill(Color(hex: accent.primaryHex))
                                                .frame(width: 32, height: 32)
                                            if on {
                                                Circle().stroke(.white, lineWidth: 2.5).frame(width: 32, height: 32)
                                                Circle().stroke(theme.text, lineWidth: 1).frame(width: 38, height: 38)
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 14).padding(.bottom, 14)
                        }
                    }

                    group(title: "Focus") {
                        VStack(spacing: 0) {
                            HStack {
                                rowIcon("timer", tint: theme.orange)
                                Text("Thời lượng mặc định").font(.subheadline).foregroundStyle(theme.text)
                                Spacer()
                                Picker("", selection: $defaultFocus) {
                                    Text("15").tag(15); Text("25").tag(25); Text("45").tag(45); Text("60").tag(60)
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                            }
                            .padding(14)
                            divider
                            Toggle(isOn: $notificationsEnabled) {
                                HStack {
                                    rowIcon("bell.fill", tint: theme.red)
                                    Text("Thông báo khi xong").font(.subheadline).foregroundStyle(theme.text)
                                }
                            }
                            .toggleStyle(.switch)
                            .tint(theme.accent)
                            .padding(14)
                        }
                    }

                    group(title: "Đồng bộ") {
                        Toggle(isOn: $iCloudSync) {
                            HStack {
                                rowIcon("icloud.fill", tint: theme.accent)
                                Text("Đồng bộ iCloud").font(.subheadline).foregroundStyle(theme.text)
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(theme.accent)
                        .padding(14)
                    }

                    group(title: "Giới thiệu") {
                        HStack {
                            rowIcon("info.circle.fill", tint: theme.text2)
                            Text("Phiên bản").font(.subheadline).foregroundStyle(theme.text)
                            Spacer()
                            Text("1.0.0").font(.subheadline).foregroundStyle(theme.text2)
                        }
                        .padding(14)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .vpHideNavBar()
        .sheet(isPresented: $showingAPI) { APISettingsSheet() }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(theme.text3)
    }

    private var divider: some View { theme.sep.frame(height: 0.5) }

    private func rowIcon(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .padding(.trailing, 4)
    }

    @ViewBuilder
    private func row<Trailing: View>(icon: String, tint: Color, label: String,
                                     trailing: Trailing, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                rowIcon(icon, tint: tint)
                Text(label).font(.subheadline).foregroundStyle(theme.text)
                Spacer()
                trailing
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func group<Content: View>(title: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: title)
            GlassCard { content() }
        }
    }
}

struct APISettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.vpTheme) private var theme
    @AppStorage("llm_provider") private var provider: String = "openai"
    @AppStorage("openai_api_key") private var openaiKey: String = ""
    @AppStorage("anthropic_api_key") private var anthropicKey: String = ""
    @AppStorage("bridge_token") private var bridgeToken: String = ""

    var body: some View {
        NavigationStack {
            Form {
                #if os(iOS)
                Section("Claude bridge token") {
                    SecureField("BRIDGE_TOKEN", text: $bridgeToken).textContentType(.password)
                    Text("Chỉ cần khi chạy bridge với HOST=<LAN IP> và BRIDGE_TOKEN để dùng trên iPhone thật. Để trống khi dùng Simulator (localhost).")
                        .font(.caption).foregroundStyle(theme.text2)
                }
                #endif
                Section {
                    Picker("Provider", selection: $provider) {
                        Text("OpenAI").tag("openai")
                        Text("Anthropic").tag("anthropic")
                    }
                    .pickerStyle(.segmented)
                }
                if provider == "openai" {
                    Section("OpenAI key") {
                        SecureField("sk-…", text: $openaiKey).textContentType(.password)
                        Text("Lấy key tại platform.openai.com → API keys. Lưu local.")
                            .font(.caption).foregroundStyle(theme.text2)
                    }
                } else {
                    Section("Anthropic key") {
                        SecureField("sk-ant-…", text: $anthropicKey).textContentType(.password)
                        Text("Lấy key tại console.anthropic.com → API keys. Lưu local.")
                            .font(.caption).foregroundStyle(theme.text2)
                    }
                }
            }
            .navigationTitle("API")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
        }
    }
}

