import SwiftUI

enum HTMLBlock: Identifiable, Hashable {
    case text(String)
    case image(URL)
    case quote(String)

    var id: String {
        switch self {
        case .text(let s): return "t:" + s
        case .image(let u): return "i:" + u.absoluteString
        case .quote(let s): return "q:" + s
        }
    }
}

/// 轻量 HTML → 块解析：段落、图片、引用。未知标签一律剥掉。
enum HTMLParser {
    static func parse(_ html: String) -> [HTMLBlock] {
        guard !html.isEmpty else { return [] }
        var blocks: [HTMLBlock] = []
        var rest = Substring(html)

        while !rest.isEmpty {
            // 找下一个图片
            if let imgRange = rest.range(of: "<img", options: .caseInsensitive) {
                let before = String(rest[..<imgRange.lowerBound])
                appendTextBlocks(before, into: &blocks)
                // 图片标签结束
                if let tagEnd = rest.range(of: ">", range: imgRange.lowerBound..<rest.endIndex) {
                    let tag = String(rest[imgRange.lowerBound..<tagEnd.upperBound])
                    if let url = imageURL(fromTag: tag) {
                        blocks.append(.image(url))
                    }
                    rest = rest[tagEnd.upperBound...]
                } else {
                    break
                }
            } else {
                appendTextBlocks(String(rest), into: &blocks)
                break
            }
        }
        return blocks
    }

    private static func appendTextBlocks(_ html: String, into blocks: inout [HTMLBlock]) {
        // 按段落/换行切分
        var text = html
        for tag in ["</p>", "</div>", "<br>", "<br/>", "<br />"] {
            text = text.replacingOccurrences(of: tag, with: "\n", options: .caseInsensitive)
        }
        for piece in text.components(separatedBy: "\n") {
            let plain = plainText(piece)
            if !plain.isEmpty {
                blocks.append(.text(plain))
            }
        }
    }

    static func plainText(_ html: String) -> String {
        var s = html
        // 剥标签
        while let open = s.range(of: "<"), let close = s.range(of: ">", range: open.lowerBound..<s.endIndex) {
            s.removeSubrange(open.lowerBound..<close.upperBound)
        }
        let entities: [(String, String)] = [
            ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"),
        ]
        for (from, to) in entities {
            s = s.replacingOccurrences(of: from, with: to)
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func imageURL(fromTag tag: String) -> URL? {
        // 优先 data-origin（原图），其次 src
        for attr in ["data-origin", "src"] {
            if let value = attribute(attr, in: tag), !value.isEmpty {
                var v = value.replacingOccurrences(of: "&amp;", with: "&")
                if v.hasPrefix("//") { v = "https:" + v }
                if let url = URL(string: v), APIClient.isAllowed(url) {
                    return url
                }
            }
        }
        return nil
    }

    private static func attribute(_ name: String, in tag: String) -> String? {
        for quote in ["\"", "'"] {
            let needle = "\(name)=\(quote)"
            if let start = tag.range(of: needle, options: .caseInsensitive) {
                let rest = tag[start.upperBound...]
                if let end = rest.range(of: quote) {
                    return String(rest[..<end.lowerBound])
                }
            }
        }
        return nil
    }
}

struct HTMLContentView: View {
    let html: String
    var fontScale: Double = 1.0
    var compact: Bool = false

    @State private var previewURL: URL?

    private var blocks: [HTMLBlock] { HTMLParser.parse(html) }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let text):
                    Text(text)
                        .font(.system(size: (compact ? 15 : 16) * fontScale))
                        .lineSpacing(4 * fontScale)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .quote(let text):
                    Text(text)
                        .font(.system(size: 14 * fontScale))
                        .foregroundStyle(.secondary)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                case .image(let url):
                    Button {
                        previewURL = url
                    } label: {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFit()
                            case .failure:
                                Label("图片加载失败", systemImage: "photo")
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, minHeight: 80)
                            default:
                                ProgressView()
                                    .frame(maxWidth: .infinity, minHeight: 80)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .fullScreenCover(item: Binding(
            get: { previewURL.map { PreviewItem(url: $0) } },
            set: { previewURL = $0?.url }
        )) { item in
            ImagePreviewView(url: item.url)
        }
    }

    private struct PreviewItem: Identifiable {
        let url: URL
        var id: String { url.absoluteString }
    }
}

struct ImagePreviewView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                        .scaleEffect(scale)
                        .gesture(
                            MagnifyGesture()
                                .onChanged { value in scale = lastScale * value.magnification }
                                .onEnded { _ in lastScale = scale }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation {
                                scale = scale > 1 ? 1 : 2
                                lastScale = scale
                            }
                        }
                } else if phase.error != nil {
                    Label("图片加载失败", systemImage: "photo")
                        .foregroundStyle(.white)
                } else {
                    ProgressView().tint(.white)
                }
            }
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                Spacer()
            }
            .padding()
        }
    }
}
