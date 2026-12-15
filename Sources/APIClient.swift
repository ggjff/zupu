import Foundation

enum APIError: LocalizedError {
    case badURL
    case http(Int)
    case parse
    case blockedHost

    var errorDescription: String? {
        switch self {
        case .badURL: return "地址无效"
        case .http(let code): return "请求失败（\(code)）"
        case .parse: return "数据解析失败"
        case .blockedHost: return "地址不在白名单内"
        }
    }
}

/// 只读网络层：限速、GET 去重、退避重试、域名白名单。无登录、无写操作。
final class APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let lock = NSLock()
    private var lastRequestAt: Date = .distantPast
    private var inFlight: [String: Task<Data, Error>] = [:]

    private static let mobileUA =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
    private static let desktopUA =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    private init() {
        let config = URLSessionConfiguration.default
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 20
        config.urlCache = URLCache(memoryCapacity: 16 << 20, diskCapacity: 128 << 20)
        session = URLSession(configuration: config)
    }

    static func isAllowed(_ url: URL) -> Bool {
        guard url.scheme == "https", let host = url.host?.lowercased() else { return false }
        if host == "m.hupu.com" || host == "bbs.hupu.com" { return true }
        if host == "hoopchina.com.cn" || host.hasSuffix(".hoopchina.com.cn") { return true }
        return false
    }

    // MARK: - 基础 GET（限速 + 去重 + 退避）

    func get(_ url: URL, desktop: Bool = false) async throws -> Data {
        guard Self.isAllowed(url) else { throw APIError.blockedHost }
        let key = url.absoluteString + (desktop ? "|d" : "|m")
        lock.lock()
        if let existing = inFlight[key] {
            lock.unlock()
            return try await existing.value
        }
        let task = Task<Data, Error> { [weak self] in
            guard let self else { throw APIError.parse }
            return try await self.perform(url, desktop: desktop)
        }
        inFlight[key] = task
        lock.unlock()
        defer {
            lock.lock()
            inFlight[key] = nil
            lock.unlock()
        }
        return try await task.value
    }

    private func perform(_ url: URL, desktop: Bool) async throws -> Data {
        var lastError: Error = APIError.parse
        for attempt in 0...2 {
            if attempt > 0 {
                try await Task.sleep(nanoseconds: UInt64(attempt) * 1_000_000_000)
            }
            await pace()
            var request = URLRequest(url: url)
            request.setValue(desktop ? Self.desktopUA : Self.mobileUA, forHTTPHeaderField: "User-Agent")
            request.setValue("https://m.hupu.com/", forHTTPHeaderField: "Referer")
            request.setValue("text/html,application/json", forHTTPHeaderField: "Accept")
            do {
                let (data, response) = try await session.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200 { return data }
                lastError = APIError.http(code)
                if code != 429 && code < 500 { throw lastError }
            } catch let error as APIError {
                throw error
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    /// 请求间隔 ≥250ms
    private func pace() async {
        lock.lock()
        let now = Date()
        let earliest = lastRequestAt.addingTimeInterval(0.25)
        let wait = earliest.timeIntervalSince(now)
        lastRequestAt = max(now, earliest)
        lock.unlock()
        if wait > 0 {
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        }
    }

    // MARK: - __NEXT_DATA__ 提取

    static func nextDataProps<T: Decodable>(_ type: T.Type, from htmlData: Data) throws -> T {
        guard let html = String(data: htmlData, encoding: .utf8),
              let start = html.range(of: "id=\"__NEXT_DATA__\""),
              let open = html.range(of: ">", range: start.upperBound..<html.endIndex),
              let close = html.range(of: "</script>", range: open.upperBound..<html.endIndex)
        else { throw APIError.parse }
        let json = String(html[open.upperBound..<close.lowerBound])
        guard let jsonData = json.data(using: .utf8) else { throw APIError.parse }
        struct Envelope<P: Decodable>: Decodable {
            let props: Props
            struct Props: Decodable { let pageProps: P }
        }
        return try JSONDecoder().decode(Envelope<T>.self, from: jsonData).props.pageProps
    }

    // MARK: - 接口

    /// 足球专区（国际足球 + 中国足球）
    func footballZones() async throws -> [ZoneCategory] {
        let data = try await get(URL(string: "https://m.hupu.com/zone")!)
        struct ZoneProps: Decodable { let data: [ZoneCategory]? }
        let props = try Self.nextDataProps(ZoneProps.self, from: data)
        let wanted = ["国际足球", "中国足球"]
        return (props.data ?? []).filter { wanted.contains($0.name) }
    }

    /// 专区帖子流
    func topicThreads(topicId: Int, page: Int, cursor: String) async throws -> TopicThreadsData {
        var components = URLComponents(string: "https://m.hupu.com/api/v2/bbs/topicThreads")!
        components.queryItems = [
            URLQueryItem(name: "topicId", value: String(topicId)),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "cursor", value: cursor),
        ]
        guard let url = components.url else { throw APIError.badURL }
        let data = try await get(url)
        let response = try JSONDecoder().decode(TopicThreadsResponse.self, from: data)
        guard let payload = response.data else { throw APIError.parse }
        return payload
    }

    /// 帖子详情（移动版 SSR：正文 + 亮评 + 前 20 条回复）
    func threadDetail(tid: Int) async throws -> ThreadDetail {
        let data = try await get(URL(string: "https://m.hupu.com/bbs/\(tid).html")!)
        let props = try Self.nextDataProps(ThreadPageProps.self, from: data)
        let basic = props.threadData?.data?.basicInfo
        let desc = props.threadInfo?.tDesc
        let author = props.threadInfo?.tAuthor
        let avatar = author?.header.flatMap { $0.isEmpty ? nil : URL(string: $0) }
        return ThreadDetail(
            tid: tid,
            title: desc?.title ?? "",
            authorName: author?.username ?? basic?.author?.name ?? "",
            authorAvatar: avatar,
            topicName: basic?.topicName ?? "",
            topicId: basic?.topicId?.value,
            bodyHTML: desc?.desc ?? "",
            replyTotal: props.threadData?.data?.replies?.value ?? 0,
            location: props.threadData?.data?.location ?? "",
            lightReplies: props.initialRepliesData?.lightReplies ?? [],
            initialReplies: props.initialRepliesData?.initialReplies ?? []
        )
    }

    /// 回复翻页（桌面版 SSR，page 从 2 起；返回回复与总页数）
    func repliesPage(tid: Int, page: Int) async throws -> (replies: [Reply], totalPages: Int) {
        let data = try await get(URL(string: "https://bbs.hupu.com/\(tid)-\(page).html")!, desktop: true)
        let props = try Self.nextDataProps(DesktopPageProps.self, from: data)
        let list = props.detail?.replies
        return ((list?.list ?? []).map { $0.toReply() }, list?.total?.value ?? page)
    }
}
