import AppKit
import SwiftUI
import VPSButlerCore

struct RootView: View {
    @Environment(AppState.self) private var state
    @State private var lockPassword = ""

    var body: some View {
        @Bindable var state = state
        Group {
            if state.isLocked {
                lockScreen
            } else {
                NavigationSplitView {
                    List(SidebarItem.allCases, selection: $state.selectedSidebar) { item in
                        Label(item.title, systemImage: item.icon)
                            .tag(item)
                    }
                    .navigationSplitViewColumnWidth(min: 168, ideal: 188, max: 220)
                    .listStyle(.sidebar)
                    .scrollContentBackground(.hidden)
                    .background {
                        ZStack {
                            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                            Color(nsColor: .windowBackgroundColor).opacity(0.18)
                        }
                        .ignoresSafeArea()
                    }
                } detail: {
                    detail
                        .butlerBackground()
                        .navigationTitle(state.selectedSidebar.title)
                        .toolbarBackground(.ultraThinMaterial, for: .windowToolbar)
                        .toolbar {
                            ToolbarItem(placement: .automatic) {
                                GlassSearchField(
                                    placeholder: "搜索名称、IP、服务商或标签",
                                    text: $state.searchText,
                                    width: 260
                                )
                            }
                            ToolbarItem(placement: .primaryAction) {
                                Button {
                                    state.openNewServer()
                                } label: {
                                    Label("添加服务器", systemImage: "plus")
                                }
                                .buttonStyle(GlassButtonStyle(prominent: true))
                            }
                        }
                }
                .navigationSplitViewStyle(.balanced)
            }
        }
        .background(WindowChrome())
        .buttonStyle(GlassButtonStyle())
        .preferredColorScheme(colorScheme)
        .onAppear { applyAppearance() }
        .onChange(of: state.settings.appearance) { _, _ in
            applyAppearance()
        }
        .sheet(isPresented: $state.showingEditor) {
            ServerEditorView()
                .environment(state)
                .frame(minWidth: 700, minHeight: 500)
                .glassSheet()
        }
        .sheet(isPresented: $state.showingRenewal) {
            RenewalSheet()
                .environment(state)
                .frame(minWidth: 480, minHeight: 420)
                .glassSheet()
        }
        .alert("出错了", isPresented: Binding(
            get: { state.errorMessage != nil },
            set: { if !$0 { state.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
        .overlay(alignment: .bottom) {
            if let banner = state.banner {
                Text(banner)
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background {
                        VisualEffectView(material: .hudWindow, blendingMode: .withinWindow)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                    }
                    .padding(.bottom, 16)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                            if state.banner == banner { state.banner = nil }
                        }
                    }
            }
        }
        .onChange(of: state.selectedSidebar) { _, _ in
            state.hideSecrets()
        }
    }

    private var colorScheme: ColorScheme? {
        switch state.settings.appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch state.selectedSidebar {
        case .overview: OverviewView()
        case .servers: ServersView()
        case .costs: CostsView()
        case .renewals: RenewalsView()
        case .commands: CommandsView()
        case .settings: SettingsView()
        }
    }

    private var lockScreen: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.fill")
                .font(.system(size: 28))
                .foregroundStyle(Color.butlerSecondary)
            Text("VPS 管家已锁定")
                .font(.title3.weight(.semibold))
            GlassField {
                SecureField("输入锁定密码", text: $lockPassword)
            }
            .frame(width: 240)
            .onSubmit(unlock)
            Button("解锁", action: unlock)
                .buttonStyle(GlassButtonStyle(prominent: true))
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .butlerBackground()
    }

    private func applyAppearance() {
        switch state.settings.appearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func unlock() {
        if state.unlock(password: lockPassword) {
            lockPassword = ""
        } else {
            state.errorMessage = "密码不正确。"
        }
    }
}
