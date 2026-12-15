import SwiftUI

struct TopicView: View {
    let topic: Topic

    @State private var threads: [ThreadSummary] = []
    @State private var page = 1
    @State private var cursor = ""
    @State private var hasMore = true
    @State private var loading = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if loading && threads.isEmpty {
                ProgressView("加载帖子…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, threads.isEmpty {
                ErrorRetryView(message: errorMessage) {
                    Task { await refresh() }
                }
            } else {
                List {
                    ForEach(threads) { thread in
                        NavigationLink {
                            ThreadView(tid: thread.id, fallbackTitle: thread.title)
                        } label: {
                            threadRow(thread)
                        }
                        .onAppear {
                            if thread.id == threads.last?.id {
                                Task { await loadMore() }
                            }
                        }
                    }
                    if hasMore && !threads.isEmpty {
                        HStack {
                            Spacer()
                            if loading {
                                ProgressView()
                            } else {
                                Text("上拉加载更多")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(topic.topicName)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await refresh() }
        .task {
            if threads.isEmpty { await refresh() }
        }
    }

    private func threadRow(_ thread: ThreadSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 6) {
                Text(thread.title)
                    .font(.body)
                    .lineLimit(3)
                if thread.isVideo?.value == true {
                    Image(systemName: "play.rectangle.fill")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
                if thread.isVote?.value == true {
                    Image(systemName: "chart.bar.fill")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
            }
            HStack(spacing: 12) {
                Text(thread.authorName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                CountLabel(systemImage: "hand.thumbsup", count: thread.recommendCount)
                CountLabel(systemImage: "bubble.left", count: thread.replyCount)
                Text(thread.timeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.vertical, 4)
    }

    private func refresh() async {
        page = 1
        cursor = ""
        hasMore = true
        await fetch(reset: true)
    }

    private func loadMore() async {
        guard hasMore, !loading, !threads.isEmpty else { return }
        page += 1
        await fetch(reset: false)
    }

    private func fetch(reset: Bool) async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.shared.topicThreads(
                topicId: topic.id, page: page, cursor: cursor
            )
            let items = payload.topicThreads ?? []
            if reset {
                threads = items
            } else {
                let known = Set(threads.map { $0.id })
                threads.append(contentsOf: items.filter { !known.contains($0.id) })
            }
            cursor = payload.nextCursor?.value ?? ""
            hasMore = !items.isEmpty && !cursor.isEmpty && cursor != "0"
            errorMessage = nil
        } catch {
            if page > 1 { page -= 1 }
            errorMessage = error.localizedDescription
        }
    }
}
