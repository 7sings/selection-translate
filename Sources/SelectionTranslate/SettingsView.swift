import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: SelectionController
    let sample: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("选词翻译", systemImage: "translate").font(.title2.bold())
                Spacer()
                Button("试译英文", action: sample)
            }
            Divider()
            Toggle("划词后显示「翻译」按钮", isOn: Binding(
                get: { controller.enabled }, set: { controller.setEnabled($0) }
            )).toggleStyle(.switch).font(.headline)
            if controller.enabled && !controller.trusted {
                Text("请在「系统设置 → 隐私与安全性 → 辅助功能」允许选词翻译读取选中文字。授权后会自动生效。")
                    .fixedSize(horizontal: false, vertical: true).lineSpacing(3)
                Button("打开辅助功能设置") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                }.buttonStyle(.borderedProminent)
            } else {
                Toggle("仅在 Folo 中使用", isOn: Binding(
                    get: { controller.foloOnly }, set: { controller.setFoloOnly($0) }
                )).disabled(!controller.enabled)
                Text(controller.enabled
                     ? "拖选文字或双击单词，点击旁边的「翻译」。关闭窗口后，仍可从菜单栏管理划词翻译。"
                     : "开启后需授权辅助功能，应用会在菜单栏运行。选中文字只在本机处理。")
                    .lineSpacing(3).fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Divider()
            Label("也可右键选择「服务 → 翻译成中文」，无需授权。", systemImage: "cursorarrow.click.2")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 22).padding(.bottom, 20).padding(.top, 6)
        .frame(minWidth: 400, minHeight: 285)
    }
}
