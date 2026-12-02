import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Client for SpecStream, the live web data engine, on URLSession with async/await and no dependency.
///
/// One key answers SpecStream's own Search and Extract APIs and the drop-in routes that speak Google Custom
/// Search, Bing Web Search v7, Tavily and Exa in their own request and reply shapes.
///
///     let ss = SpecStream()                                        // reads SPECSTREAM_API_KEY
///     let sources = try await ss.webSearch("EU AI Act guidance")   // GET  /v1/web-search, fast tier
///     let pages = try await ss.extract(["https://swift.org/"])     // POST /v1/extract, Markdown
///
/// `dialects()` and `findLists(_:)` need no key and cost nothing.
public struct SpecStream: Sendable {
    public static let defaultBaseURL = URL(string: "https://api.specstream.ai")!

    public let apiKey: String?
    public let baseURL: URL
    private let session: URLSession

    /// `apiKey` is created under Agents & API at https://specstream.ai/workspace. Nil reads SPECSTREAM_API_KEY.
    /// In an app, keep the key on your server and call it from there; a key shipped inside an app can be read out.
    public init(apiKey: String? = nil, baseURL: URL = SpecStream.defaultBaseURL, session: URLSession = .shared) {
        let key = apiKey ?? ProcessInfo.processInfo.environment["SPECSTREAM_API_KEY"]
        self.apiKey = (key?.isEmpty ?? true) ? nil : key
        self.baseURL = baseURL
        self.session = session
    }

    public enum Failure: Error, CustomStringConvertible {
        /// A keyed call on a client with no key.
        case noKey
        /// Any reply outside 2xx, with the body in that route's own error shape.
        case api(status: Int, body: String)

        public var description: String {
            switch self {
            case .noKey: return "Set SPECSTREAM_API_KEY: create a key under Agents & API at https://specstream.ai/workspace"
            case let .api(status, body): return "HTTP \(status): \(body.prefix(300))"
            }
        }
    }

    // Every field is optional: a reply may leave any of them out or send null, and decoding never fails on that.
    public struct Source: Codable, Sendable { public let title, url, snippet, excerpt, published: String? }
    public struct Page: Codable, Sendable { public let url, status, title, published, text: String? }
    public struct GoogleItem: Codable, Sendable { public let title, link, displayLink, snippet: String? }
    public struct BingPage: Codable, Sendable { public let name, url, snippet: String? }
    public struct TavilyResult: Codable, Sendable { public let title, url, content: String?; public let score: Double? }
    public struct ExaResult: Codable, Sendable { public let id, url, title, publishedDate, text: String? }
    public struct Dialect: Codable, Sendable { public let id, name, kind, replaces, curl: String? }
    public struct ReadyList: Codable, Sendable {
        public let page, title, family: String?
        public let rows: Int?
        public let price_usd: Double?
    }

    /// GET /v1/web-search on the fast tier: $1 per 1,000 searches of up to `num` results.
    public func webSearch(_ q: String, num: Int = 10) async throws -> [Source] {
        struct R: Decodable { struct D: Decodable { let sources: [Source]? }; let data: D? }
        let r: R = try await send("GET", "/v1/web-search", query: ["q": q, "num": String(num), "speed": "fast"], headers: bearer())
        return r.data?.sources ?? []
    }

    /// POST /v1/extract: the main text of 1 to 20 pages as Markdown, $0.80 per 1,000 pages.
    public func extract(_ urls: [String]) async throws -> [Page] {
        struct R: Decodable { struct D: Decodable { let results: [Page]? }; let data: D? }
        let body: [String: Any] = ["urls": Array(urls.prefix(20)), "format": "markdown"]
        let r: R = try await send("POST", "/v1/extract", headers: bearer(), body: body)
        return r.data?.results ?? []
    }

    /// GET /customsearch/v1, the Google Custom Search JSON API shape, keyed by key= in the address.
    public func googleCSE(_ q: String, num: Int = 10) async throws -> [GoogleItem] {
        struct R: Decodable { let items: [GoogleItem]? }
        let r: R = try await send("GET", "/customsearch/v1", query: ["key": try key(), "q": q, "num": String(num)])
        return r.items ?? []
    }

    /// GET /v7.0/search, the Bing Web Search API v7 shape, keyed by Ocp-Apim-Subscription-Key.
    public func bing(_ q: String, count: Int = 10) async throws -> [BingPage] {
        struct R: Decodable { struct W: Decodable { let value: [BingPage]? }; let webPages: W? }
        let r: R = try await send("GET", "/v7.0/search", query: ["q": q, "count": String(count)], headers: ["Ocp-Apim-Subscription-Key": try key()])
        return r.webPages?.value ?? []
    }

    /// POST /tavily/search, the Tavily shape, keyed by Authorization: Bearer.
    public func tavily(_ q: String, maxResults: Int = 5) async throws -> [TavilyResult] {
        struct R: Decodable { let results: [TavilyResult]? }
        let r: R = try await send("POST", "/tavily/search", headers: bearer(), body: ["query": q, "max_results": maxResults])
        return r.results ?? []
    }

    /// POST /exa/search, the Exa shape, keyed by x-api-key.
    public func exa(_ q: String, numResults: Int = 10) async throws -> [ExaResult] {
        struct R: Decodable { let results: [ExaResult]? }
        let r: R = try await send("POST", "/exa/search", headers: ["x-api-key": try key()], body: ["query": q, "numResults": numResults])
        return r.results ?? []
    }

    /// Every drop-in route, live, each with the address it replaces and a cURL line. No key, nothing charged.
    public func dialects() async throws -> [Dialect] {
        struct R: Decodable { struct D: Decodable { let dialects: [Dialect]? }; let data: D? }
        let r: R = try await send("GET", "/v1/search-dialects")
        return r.data?.dialects ?? []
    }

    /// The ready data lists whose title matches `q`, largest first. No key, nothing charged.
    public func findLists(_ q: String, limit: Int = 10) async throws -> [ReadyList] {
        struct R: Decodable { let lists: [ReadyList]? }
        let r: R = try await send("GET", "/v1/data/lists/search", query: ["q": q, "limit": String(limit)])
        return r.lists ?? []
    }

    private func key() throws -> String {
        guard let apiKey else { throw Failure.noKey }
        return apiKey
    }

    private func bearer() throws -> [String: String] { ["Authorization": "Bearer \(try key())"] }

    private func send<T: Decodable>(_ method: String, _ path: String, query: [String: String] = [:],
                                    headers: [String: String] = [:], body: [String: Any]? = nil) async throws -> T {
        var parts = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { parts.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var req = URLRequest(url: parts.url!, timeoutInterval: 90)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("swift-specstream-search/1.0", forHTTPHeaderField: "User-Agent")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, status) = try await fetch(req)
        guard (200...299).contains(status) else { throw Failure.api(status: status, body: String(decoding: data, as: UTF8.self)) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // A continuation over dataTask, so the same code runs on Apple platforms and on Linux.
    private func fetch(_ req: URLRequest) async throws -> (Data, Int) {
        try await withCheckedThrowingContinuation { cont in
            session.dataTask(with: req) { data, resp, error in
                if let error { cont.resume(throwing: error); return }
                cont.resume(returning: (data ?? Data(), (resp as? HTTPURLResponse)?.statusCode ?? 0))
            }.resume()
        }
    }
}
