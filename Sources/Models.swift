import Foundation

// MARK: - 灵活标量（接口里数字/字符串混用）

struct FlexInt: Decodable, Hashable {
    let value: Int
    init(_ value: Int) { self.value = value }
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let i = try? c.decode(Int.self) { value = i }
        else if let d = try? c.decode(Double.self) { value = Int(d) }
        else if let s = try? c.decode(String.self) { value = Int(s) ?? 0 }
        else { value = 0 }
    }
}

struct FlexString: Decodable, Hashable {
    let value: String
    init(_ value: String) { self.value = value }
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { value = s }
        else if let i = try? c.decode(Int.self) { value = String(i) }
        else if let d = try? c.decode(Double.self) { value = String(Int(d)) }
        else { value = "" }
    }
}

struct FlexBool: Decodable, Hashable {
    let value: Bool
    init(_ value: Bool) { self.value = value }
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) { value = b }
        else if let i = try? c.decode(Int.self) { value = i != 0 }
        else if let s = try? c.decode(String.self) { value = s == "1" || s.lowercased() == "true" }
        else { value = false }
    }
}

// MARK: - 专区

struct ZoneCategory: Decodable, Identifiable, Hashable {
    let categoryId: FlexInt?
    let name: String
    let topicList: [Topic]?

    var id: String { name }
    var topics: [Topic] { topicList ?? [] }
}

struct Topic: Decodable, Identifiable, Hashable {
    let topicId: FlexInt
    let topicName: String
    let topicLogo: String?
    let count: FlexString?

    var id: Int { topicId.value }
    var logoURL: URL? {
        guard let topicLogo, !topicLogo.isEmpty else { return nil }
        return URL(string: topicLogo)
    }
    var countText: String { count?.value ?? "" }
}

// MARK: - 帖子流

struct TopicThreadsResponse: Decodable {
    let data: TopicThreadsData?
}

struct TopicThreadsData: Decodable {
    let count: FlexInt?
    let topicThreads: [ThreadSummary]?
    let nextCursor: FlexString?
}

struct ThreadSummary: Decodable, Identifiable, Hashable {
    let tid: FlexInt
    let title: String
    let replies: FlexInt?
    let username: String?
    let recommendNum: FlexInt?
    let time: FlexString?
    let isVideo: FlexBool?
    let isVote: FlexBool?
    let certTitle: String?

    var id: Int { tid.value }
    var replyCount: Int { replies?.value ?? 0 }
    var recommendCount: Int { recommendNum?.value ?? 0 }
    var authorName: String { username ?? "" }
    var timeText: String { time?.value ?? "" }
}

// MARK: - 帖子详情（SSR __NEXT_DATA__）

struct ThreadPageProps: Decodable {
    let threadData: ThreadDataWrapper?
    let threadInfo: ThreadInfo?
    let initialRepliesData: InitialRepliesData?
}

struct ThreadDataWrapper: Decodable {
    let data: ThreadData?
}

struct ThreadData: Decodable {
    let basicInfo: BasicInfo?
    let replies: FlexInt?
    let location: String?

    struct BasicInfo: Decodable {
        let author: Author?
        let topicName: String?
        let topicId: FlexInt?
        let tid: FlexInt?

        enum CodingKeys: String, CodingKey {
            case author, topicName, tid
            case topicId = "topic_id"
        }
        struct Author: Decodable {
            let puid: FlexString?
            let name: String?
        }
    }
}

struct ThreadInfo: Decodable {
    let tDesc: TDesc?
    let tAuthor: TAuthor?

    enum CodingKeys: String, CodingKey {
        case tDesc = "t_desc"
        case tAuthor = "t_author"
    }
    struct TDesc: Decodable {
        let title: String?
        let desc: String?
    }
    struct TAuthor: Decodable {
        let puid: FlexString?
        let username: String?
        let header: String?
        let certTitle: String?
    }
}

struct InitialRepliesData: Decodable {
    let lightReplies: [Reply]?
    let initialReplies: [Reply]?
    let initialHasMore: Bool?
}

struct ReplyListResponse: Decodable {
    let data: ReplyListData?
}

struct ReplyListData: Decodable {
    let count: FlexInt?
    let size: FlexInt?
    let current: FlexInt?
    let total: FlexInt?
    let list: [Reply]?
}

struct Reply: Decodable, Identifiable, Hashable {
    let pid: FlexString
    let user: ReplyUser?
    let content: String?
    let quoteInfo: QuoteInfo?
    let light: FlexInt?
    let replies: FlexInt?
    let createDt: FlexString?
    let location: String?
    let isLz: FlexBool?
    let allLightCount: FlexInt?

    enum CodingKeys: String, CodingKey {
        case pid, user, content, light, replies, createDt, location, allLightCount
        case quoteInfo = "quote_info"
        case isLz = "is_lz"
    }

    var id: String { pid.value }
    var authorName: String { user?.username ?? "" }
    var avatarURL: URL? {
        guard let header = user?.header, !header.isEmpty else { return nil }
        return URL(string: header)
    }
    var lightCount: Int { allLightCount?.value ?? light?.value ?? 0 }
    var isOP: Bool { isLz?.value ?? false }

    struct ReplyUser: Decodable, Hashable {
        let puid: FlexString?
        let username: String?
        let header: String?
    }
    struct QuoteInfo: Decodable, Hashable {
        let username: String?
        let content: String?
    }
}

// MARK: - 聚合后的帖子详情

struct ThreadDetail {
    let tid: Int
    let title: String
    let authorName: String
    let authorAvatar: URL?
    let topicName: String
    let topicId: Int?
    let bodyHTML: String
    let replyTotal: Int
    let location: String
    let lightReplies: [Reply]
    let initialReplies: [Reply]
}

// MARK: - 桌面版 SSR 回复分页（bbs.hupu.com/{tid}-{page}.html）
// 移动版 /api/v2/reply/list/{tid}?page= 实测 page 参数被忽略、恒返回第 1 页，
// 桌面版 SSR 分页实测可用（current/total 正确），故翻页走桌面版。

struct DesktopPageProps: Decodable {
    let detail: DesktopDetail?
}

struct DesktopDetail: Decodable {
    let replies: DesktopReplyList?
}

struct DesktopReplyList: Decodable {
    let count: FlexInt?
    let size: FlexInt?
    let current: FlexInt?
    let total: FlexInt?
    let list: [DesktopReply]?
}

struct DesktopReply: Decodable {
    let pid: FlexString
    let content: String?
    let allLightCount: FlexInt?
    let isStarter: FlexBool?
    let createdAtFormat: String?
    let author: DesktopAuthor?
    let quote: DesktopQuote?
    let replyNum: FlexInt?
    let location: String?

    struct DesktopAuthor: Decodable {
        let puid: FlexString?
        let puname: String?
        let header: String?
    }
    struct DesktopQuote: Decodable {
        let content: String?
        let author: DesktopAuthor?
    }

    func toReply() -> Reply {
        Reply(
            pid: pid,
            user: Reply.ReplyUser(puid: author?.puid, username: author?.puname, header: author?.header),
            content: content,
            quoteInfo: quote.map { Reply.QuoteInfo(username: $0.author?.puname, content: $0.content) },
            light: allLightCount,
            replies: replyNum,
            createDt: createdAtFormat.map { FlexString($0) },
            location: location,
            isLz: isStarter,
            allLightCount: allLightCount
        )
    }
}
