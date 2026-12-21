import SwiftUI
import VPSButlerCore

struct RootView: View {
    @Environment(AppState.self) private var state
    @State private var lockPassword = ""
    @State private var confirmDiscard = false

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
                    .navigationSplitViewColumnWidth(min: 180, ideal: 200)
                    .listStyle(.sidebar)
                } detail: {
                    VStack(spacing: 0) {
                        toolbar
                        Divider()
                        detail
                    }
                    .butlerBackground()
                }
            }
        }
        .preferredColorScheme(colorScheme)
        .sheet(isPresented: $state.showingEditor) {
            ServerEditorView()
                .environment(state)
                .frame(minWidth: 760, minHeight: 640)
        }
        .sheet(isPresented: $state.showingRenewal) {
            RenewalSheet()
                .environment(state)
                .frame(minWidth: 480, minHeight: 460)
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
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 18)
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

    private var toolbar: some View {
        HStack(spacing: 12) {
            Text(state.selectedSidebar.title)
                .font(.title2.weight(.semibold))
            Spacer()
            TextField("搜索名称、IP、服务商、地区或标签", text: Bindable(state).searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 360)
            Button {
                state.openNewServer()
            } label: {
                Label("添加服务器", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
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
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 42))
            Text("VPS 管家已锁定")
                .font(.title2.weight(.semibold))
            SecureField("输入锁定密码", text: $lockPassword)
                .textFieldStyle(.roundedBorder)
                .frame(width: 260)
                .onSubmit(unlock)
            Button("解锁", action: unlock)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .butlerBackground()
    }

    private func unlock() {
        if state.unlock(password: lockPassword) {
            lockPassword = ""
        } else {
            state.errorMessage = "密码不正确。"
        }
    }
}
