import SwiftUI
import VPSButlerCore

struct CommandsView: View {
    @Environment(AppState.self) private var state
    @State private var editing: CommandRecord?
    @State private var query = ""

    var body: some View {
        let commands = state.vault.commands.filter { command in
            let q = (query.isEmpty ? state.searchText : query).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if q.isEmpty { return true }
            return [command.title, command.category, command.command, command.note].joined(separator: " ").lowercased().contains(q)
        }

        VStack(spacing: 0) {
            HStack {
                GlassSearchField(placeholder: "搜索指令", text: $query)
                Button("添加指令") { editing = CommandRecord() }
                    .buttonStyle(GlassButtonStyle(prominent: true))
            }
            .padding(12)

            if commands.isEmpty {
                EmptyState(title: "指令库是空的", detail: "这里只保存和复制命令，不会连接服务器执行。", actionTitle: "添加指令") {
                    editing = CommandRecord()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(commands) { command in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(command.title).font(.headline)
                                if !command.category.isEmpty {
                                    Text(command.category)
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(.quaternary, in: Capsule())
                                }
                                Spacer()
                                Button("复制") { state.copy(command.command, label: "指令") }
                                Button("编辑") { editing = command }
                                Button("删除", role: .destructive) { state.deleteCommand(command.id) }
                            }
                            .buttonStyle(GlassButtonStyle(compact: true))
                            Text(command.command)
                                .font(.body.monospaced())
                                .textSelection(.enabled)
                            if !command.note.isEmpty {
                                Text(command.note).font(.caption).foregroundStyle(Color.butlerSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .scrollContentBackground(.hidden)
                .listStyle(.inset)
            }
        }
        .sheet(item: $editing) { command in
            CommandEditor(command: command)
                .environment(state)
                .frame(width: 520, height: 560)
                .glassSheet()
        }
    }
}

struct CommandEditor: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State var command: CommandRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(command.title.isEmpty ? "添加指令" : "编辑指令")
                .font(.title2.weight(.semibold))
            LabeledGlassField(title: "标题") { TextField("标题", text: $command.title) }
            LabeledGlassField(title: "分类") { TextField("分类", text: $command.category) }
            VStack(alignment: .leading, spacing: 4) {
                Text("命令")
                    .font(.caption)
                    .foregroundStyle(Color.butlerSecondary)
                TextEditor(text: $command.command)
                    .font(.body.monospaced())
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 140)
                    .padding(8)
                    .background { GlassFill(radius: 8, role: .control) }
            }
            LabeledGlassField(title: "备注") { TextField("备注", text: $command.note, axis: .vertical) }
            Text("保存后只能复制，应用不会执行这些命令。")
                .font(.caption)
                .foregroundStyle(Color.butlerSecondary)
            HStack {
                Spacer()
                Button("取消") { dismiss() }
                Button("保存") {
                    let title = command.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    let body = command.command.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty, !body.isEmpty else {
                        state.errorMessage = "请填写指令标题和内容。"
                        return
                    }
                    command.title = title
                    state.upsertCommand(command)
                    dismiss()
                }
                .buttonStyle(GlassButtonStyle(prominent: true))
            }
        }
        .padding(20)
    }
}
