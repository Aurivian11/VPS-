import AppKit
import SwiftUI
import UniformTypeIdentifiers
import VPSButlerCore

struct SettingsView: View {
    @Environment(AppState.self) private var state
    @State private var lockPassword = ""
    @State private var confirmClear = false
    @State private var restoreTarget: URL?
    @State private var previewText = ""
    @State private var importing = false

    var body: some View {
        @Bindable var state = state
        Form {
            Section("外观") {
                Picker("主题", selection: Binding(
                    get: { state.settings.appearance },
                    set: { value in state.updateSettings { $0.appearance = value } }
                )) {
                    ForEach(AppearanceMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            }

            Section("到期提醒") {
                Toggle("本机通知", isOn: Binding(
                    get: { state.settings.localRemindersEnabled },
                    set: { value in state.updateSettings { $0.localRemindersEnabled = value } }
                ))
                Stepper("每天 \(state.settings.reminderHour):00 后检查", value: Binding(
                    get: { state.settings.reminderHour },
                    set: { value in state.updateSettings { $0.reminderHour = value } }
                ), in: 0...23)
                Text("对开启提醒的机器，在到期前 7 天、前 1 天和当天各提醒一次。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("立即检查一次") {
                    Task { await state.runReminderPass() }
                }
            }

            Section("Telegram") {
                Toggle("启用 Telegram 到期提醒和查询", isOn: Binding(
                    get: { state.settings.telegram.enabled },
                    set: { value in state.updateSettings { $0.telegram.enabled = value } }
                ))
                SecureField("Bot Token", text: Binding(
                    get: { state.settings.telegram.botToken },
                    set: { value in state.updateSettings { $0.telegram.botToken = value } }
                ))
                TextField("私聊 Chat ID", text: Binding(
                    get: { state.settings.telegram.chatId },
                    set: { value in state.updateSettings { $0.telegram.chatId = value } }
                ))
                Text("应用运行时会轮询私聊指令：检查、到期 30、开销、帮助。回复不含 IP 和密码。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("本机锁定") {
                if state.settings.lockEnabled {
                    Text("已开启启动锁定。")
                    Button("关闭锁定") { state.setLock(password: "", enabled: false) }
                } else {
                    SecureField("设置锁定密码", text: $lockPassword)
                    Button("开启锁定") {
                        guard lockPassword.count >= 4 else {
                            state.errorMessage = "锁定密码至少 4 位。"
                            return
                        }
                        state.setLock(password: lockPassword, enabled: true)
                        lockPassword = ""
                    }
                }
            }

            Section("备份与恢复") {
                Text("资料库使用 AES-256-GCM 加密，密钥保存在本机应用目录。每日自动备份保留 7 份，手动和恢复前备份保留 30 份。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("立即手动备份") {
                    do {
                        let url = try state.makeBackup(kind: "manual")
                        state.banner = "已备份到 \(url.lastPathComponent)"
                    } catch {
                        state.errorMessage = error.localizedDescription
                    }
                }
                Button("导出加密备份…") { exportBackup() }
                Button("从文件恢复…") { importing = true }
                ForEach(state.backupFiles, id: \.path) { url in
                    HStack {
                        Text(url.lastPathComponent).font(.caption.monospaced())
                        Spacer()
                        Button("预览") {
                            do {
                                let preview = try state.previewBackup(url)
                                previewText = "服务器 \(preview.serverCount) 台，指令 \(preview.commandCount) 条"
                                restoreTarget = url
                            } catch {
                                state.errorMessage = "无法预览该备份，可能不是本机密钥加密的文件。"
                            }
                        }
                    }
                }
                if let restoreTarget {
                    Text(previewText)
                    Button("确认恢复 \(restoreTarget.lastPathComponent)") {
                        do {
                            try state.restoreBackup(restoreTarget)
                            self.restoreTarget = nil
                        } catch {
                            state.errorMessage = error.localizedDescription
                        }
                    }
                }
            }

            Section("数据") {
                Button("载入示例数据") { state.loadSampleData() }
                Button("清空服务器和指令", role: .destructive) { confirmClear = true }
                LabeledContent("资料库位置", value: (try? VaultPaths.supportDirectory().path) ?? "")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .padding(8)
        .onAppear { state.refreshBackups() }
        .alert("清空全部业务数据？", isPresented: $confirmClear) {
            Button("清空", role: .destructive) { state.clearAllData() }
            Button("取消", role: .cancel) {}
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data, .item]) { result in
            switch result {
            case .success(let url):
                restoreTarget = url
                do {
                    let preview = try state.previewBackup(url)
                    previewText = "服务器 \(preview.serverCount) 台，指令 \(preview.commandCount) 条"
                } catch {
                    state.errorMessage = "无法读取该备份。"
                }
            case .failure(let error):
                state.errorMessage = error.localizedDescription
            }
        }
    }

    private func exportBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "vps-butler-backup.vpsvault"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            do { try state.exportBackup(to: url) }
            catch { state.errorMessage = error.localizedDescription }
        }
    }
}
