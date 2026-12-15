import SwiftUI

struct MeView: View {
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("fontScale") private var fontScale = 1.0

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        List {
            Section("外观") {
                Picker("深浅模式", selection: $appearance) {
                    Text("跟随系统").tag("system")
                    Text("浅色").tag("light")
                    Text("深色").tag("dark")
                }
                Picker("正文字号", selection: $fontScale) {
                    Text("小").tag(0.9)
                    Text("标准").tag(1.0)
                    Text("大").tag(1.12)
                    Text("特大").tag(1.25)
                }
                Text("预览：足球话题区今日热帖")
                    .font(.system(size: 16 * fontScale))
                    .foregroundStyle(.secondary)
            }

            Section("关于") {
                LabeledContent("版本", value: version)
                VStack(alignment: .leading, spacing: 6) {
                    Text("设计原则：只看不发")
                        .font(.body.weight(.medium))
                    Text("足扑只做阅读：不登录、不发帖、不回复、不点亮。内容来自虎扑移动版公开页面（m.hupu.com），仅国际足球与中国足球专区。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                Link(destination: URL(string: "https://t.me/shuyezit")!) {
                    Label("Telegram 频道「叶子🍃」", systemImage: "paperplane")
                }
                Link(destination: URL(string: "https://github.com/ggjff/zupu")!) {
                    Label("GitHub 仓库", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }
        }
        .navigationTitle("我的")
    }
}
