import SwiftUI

struct HomeView: View {
    @State private var categories: [ZoneCategory] = []
    @State private var loading = true
    @State private var errorMessage: String?
    @AppStorage("favoriteTopicIds") private var favoriteIdsRaw = ""

    private var favoriteIds: [Int] {
        favoriteIdsRaw.split(separator: ",").compactMap { Int($0) }
    }

    private var favoriteTopics: [Topic] {
        let all = categories.flatMap { $0.topics }
        return favoriteIds.compactMap { id in all.first { $0.id == id } }
    }

    var body: some View {
        Group {
            if loading && categories.isEmpty {
                ProgressView("加载专区…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, categories.isEmpty {
                ErrorRetryView(message: errorMessage) {
                    Task { await load() }
                }
            } else {
                List {
                    if !favoriteTopics.isEmpty {
                        Section("常用专区") {
                            ForEach(favoriteTopics) { topic in
                                topicRow(topic)
                            }
                        }
                    }
                    ForEach(categories) { category in
                        Section(category.name) {
                            ForEach(category.topics) { topic in
                                topicRow(topic)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("足扑")
        .refreshable { await load() }
        .task {
            if categories.isEmpty { await load() }
        }
    }

    @ViewBuilder
    private func topicRow(_ topic: Topic) -> some View {
        NavigationLink {
            TopicView(topic: topic)
        } label: {
            HStack(spacing: 12) {
                AsyncImage(url: topic.logoURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: "soccerball")
                            .resizable()
                            .foregroundStyle(Theme.accent)
                    }
                }
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(topic.topicName)
                        .font(.body)
                        .lineLimit(1)
                    if !topic.countText.isEmpty {
                        Text("\(topic.countText) 关注")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    toggleFavorite(topic.id)
                } label: {
                    Image(systemName: favoriteIds.contains(topic.id) ? "star.fill" : "star")
                        .foregroundStyle(favoriteIds.contains(topic.id) ? .yellow : .secondary)
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func toggleFavorite(_ id: Int) {
        var ids = favoriteIds
        if let index = ids.firstIndex(of: id) {
            ids.remove(at: index)
        } else {
            ids.append(id)
        }
        favoriteIdsRaw = ids.map(String.init).joined(separator: ",")
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            categories = try await APIClient.shared.footballZones()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
