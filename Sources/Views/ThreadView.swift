import SwiftUI

struct ThreadView: View {
    let tid: Int
    let fallbackTitle: String

    @AppStorage("fontScale") private var fontScale = 1.0
    @State private var detail: ThreadDetail?
    @State private var replies: [Reply] = []
    @State private var replyPage = 1
    @State private var totalPages = 1
    @State private var loading = false
    @State private var loadingMore = false
    @State private var errorMessage: String?

    private var hasMoreReplies: Bool {
        guard let detail else { return false }
        return replies.count < detail.replyTotal
    }

    var body: some View {
        Group {
            if loading && detail == nil {
                ProgressView("加载帖子…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, detail == nil {
                ErrorRetryView(message: errorMessage) {
                    Task { await load() }
                }
            } else if let detail {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        header(detail)
                        HTMLContentView(html: detail.bodyHTML, fontScale: fontScale)

                        if !detail.lightReplies.isEmpty {
                            Divider()
                            Label("亮评", systemImage: "lightbulb.fill")
                                .font(.headline)
                                .foregroundStyle(.orange)
                            ForEach(detail.lightReplies) { reply in
                                ReplyRow(reply: reply, fontScale: fontScale)
                                Divider()
                            }
                        }

                        Divider()
                        Text("全部回复（\(detail.replyTotal)）")
                            .font(.headline)
                        ForEach(replies) { reply in
                            ReplyRow(reply: reply, fontScale: fontScale)
                            Divider()
                        }

                        if hasMoreReplies {
                            HStack {
                                Spacer()
                                if loadingMore {
                                    ProgressView()
                                } else {
                                    Button("加载更多回复") {
                                        Task { await loadMoreReplies() }
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 8)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .navigationTitle(detail?.topicName.isEmpty == false ? detail!.topicName : "帖子")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task {
            if detail == nil { await load() }
        }
    }

    private func header(_ detail: ThreadDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(detail.title.isEmpty ? fallbackTitle : detail.title)
                .font(.system(size: 20 * fontScale, weight: .bold))
                .textSelection(.enabled)
            HStack(spacing: 10) {
                AvatarView(url: detail.authorAvatar, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(detail.authorName)
                        .font(.subheadline.weight(.medium))
                    if !detail.location.isEmpty {
                        Text(detail.location)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let topicId = detail.topicId, !detail.topicName.isEmpty {
                    NavigationLink {
                        TopicView(topic: Topic(
                            topicId: FlexInt(topicId),
                            topicName: detail.topicName,
                            topicLogo: nil,
                            count: nil
                        ))
                    } label: {
                        Text(detail.topicName)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Theme.accent.opacity(0.12), in: Capsule())
                    }
                }
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let loaded = try await APIClient.shared.threadDetail(tid: tid)
            detail = loaded
            replies = loaded.initialReplies
            replyPage = 1
            totalPages = max(1, (loaded.replyTotal + 19) / 20)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMoreReplies() async {
        guard !loadingMore, replyPage < totalPages else { return }
        loadingMore = true
        defer { loadingMore = false }
        do {
            let next = replyPage + 1
            let (items, total) = try await APIClient.shared.repliesPage(tid: tid, page: next)
            let known = Set(replies.map { $0.id })
            replies.append(contentsOf: items.filter { !known.contains($0.id) })
            replyPage = next
            if total > 0 { totalPages = total }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ReplyRow: View {
    let reply: Reply
    var fontScale: Double = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AvatarView(url: reply.avatarURL, size: 28)
                Text(reply.authorName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                if reply.isOP {
                    Text("楼主")
                        .font(.caption2)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Theme.accent.opacity(0.15), in: Capsule())
                        .foregroundStyle(Theme.accent)
                }
                Spacer()
                CountLabel(systemImage: "lightbulb", count: reply.lightCount)
            }
            if let quote = reply.quoteInfo, let content = quote.content, !content.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if let name = quote.username, !name.isEmpty {
                        Text(name)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    HTMLContentView(html: content, fontScale: fontScale, compact: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }
            HTMLContentView(html: reply.content ?? "", fontScale: fontScale, compact: true)
            HStack(spacing: 10) {
                if let time = reply.createDt?.value, !time.isEmpty {
                    Text(time)
                }
                if let location = reply.location, !location.isEmpty {
                    Text(location)
                }
                if let count = reply.replies?.value, count > 0 {
                    Text("\(count) 回复")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
