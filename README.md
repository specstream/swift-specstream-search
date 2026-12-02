# Swift package for live web search and page extraction in iOS and macOS AI apps

A Swift Package on `URLSession` with async/await and no dependency, for [SpecStream](https://specstream.ai/search-api?src=gh-swift), the live web data engine. Give an on device or cloud model the live web: ranked search results, the main text of any page, PDF or Office file as Markdown, and the drop-in routes that speak Google Custom Search, Bing Web Search v7, Tavily and Exa in their own reply shapes. Runs on iOS 15, macOS 12, tvOS 15, watchOS 8, visionOS 1 and Linux.

| Method | Route on `https://api.specstream.ai` | Key goes | Returns |
|---|---|---|---|
| `webSearch` | `GET /v1/web-search` | `Authorization: Bearer` | `[Source]` |
| `extract` | `POST /v1/extract` | `Authorization: Bearer` | `[Page]`, text as Markdown |
| `googleCSE` | `GET /customsearch/v1` | `key=` in the address | `[GoogleItem]` |
| `bing` | `GET /v7.0/search` | `Ocp-Apim-Subscription-Key` | `[BingPage]` |
| `tavily` | `POST /tavily/search` | `Authorization: Bearer` | `[TavilyResult]` |
| `exa` | `POST /exa/search` | `x-api-key` | `[ExaResult]` |

Every search runs on the fast tier: $1 per 1,000 searches, 937 ms median over 6,548 live calls in the 7 days to December 1, 2026. SpecStream is first on WideSearch and scores 99 on SimpleQA Verified.

## Install

In Xcode, File, Add Package Dependencies, and paste `https://github.com/specstream/swift-specstream-search`. Or in `Package.swift`:

```swift
.package(url: "https://github.com/specstream/swift-specstream-search", from: "1.0.0"),
// and in your target:
.product(name: "SpecStream", package: "swift-specstream-search"),
```

## Run

```bash
git clone https://github.com/specstream/swift-specstream-search
cd swift-specstream-search
swift run specstream-cli check          # live, no key, nothing charged
```

```
API reachable: 70 drop-in APIs on 78 routes at https://api.specstream.ai
  Google Custom Search JSON API    replaces https://www.googleapis.com
  Tavily                           replaces https://api.tavily.com
  Exa                              replaces https://api.exa.ai
  Bing Web Search API v7           replaces https://api.bing.microsoft.com/v7.0/search
  ready list:    204755 rows  /data/nonprofits/california
```

Get a key under Agents & API at [specstream.ai/workspace](https://specstream.ai/workspace). A new account gets $2 of credit with no card, which is 2,000 fast searches.

```bash
export SPECSTREAM_API_KEY=your_key
swift run specstream-cli search "visionOS 2 release notes"
swift run specstream-cli extract https://www.swift.org/blog/
swift run specstream-cli bing "best crm for startups"
```

## In your code

```swift
import SpecStream

let ss = SpecStream() // reads SPECSTREAM_API_KEY, or SpecStream(apiKey: "...")

for s in try await ss.webSearch("latest PostgreSQL release notes") {
    print(s.title ?? "", s.url ?? "")
}

let pages = try await ss.extract(["https://www.postgresql.org/docs/release/"])
print(pages.first?.text ?? "") // Markdown, also from PDFs and Office files
```

Grounding a model's answer in the live web, inside a SwiftUI view model:

```swift
@MainActor final class AnswerModel: ObservableObject {
    @Published var context = ""
    private let ss = SpecStream(apiKey: Secrets.specStreamKey)

    func ground(_ question: String) async throws {
        let top = try await ss.webSearch(question, num: 5)
        let pages = try await ss.extract(top.compactMap(\.url))
        context = pages.map { "# \($0.title ?? "")\n\($0.url ?? "")\n\($0.text ?? "")" }.joined(separator: "\n\n")
        // pass `context` to your model with the question
    }
}
```

In a shipped app, keep the key on your own server and call SpecStream from there, as with any secret key.

Every reply field is optional, so a field a page leaves out decodes as `nil` and never fails the call. A reply outside 2xx throws `SpecStream.Failure.api(status:body:)` with the body in that route's own error shape.

## Moving code you already have

```diff
- https://www.googleapis.com/customsearch/v1?key=GOOGLE_KEY&cx=CX&q=...
+ https://api.specstream.ai/customsearch/v1?key=SPECSTREAM_KEY&q=...
- https://api.bing.microsoft.com/v7.0/search
+ https://api.specstream.ai/v7.0/search
```

Google ends the Custom Search JSON API on January 1, 2027, and Microsoft retired the Bing Search APIs in August 2025; both requests answer here unchanged. `dialects()` lists all 70 APIs SpecStream answers, live.

## Prices

| | Price |
|---|---|
| Free credit on sign-up | $2, which is 2,000 fast searches, no card |
| Fast search, every drop-in route | $1 per 1,000 |
| Extract API, page text as Markdown | $0.80 per 1,000 pages |
| [Monthly Pro Pass](https://specstream.ai/v1/billing/credit-plans/checkout?plan=starter) | $49 a month: 5,000 ready list rows a month and $49 of API credit |

## Links

* Search API: [specstream.ai/search-api](https://specstream.ai/search-api)
* Extract API: [specstream.ai/extract-api](https://specstream.ai/extract-api)
* Every drop-in API: [specstream.ai/migrate](https://specstream.ai/migrate)
* Prices: [specstream.ai/pricing](https://specstream.ai/pricing)

## License

MIT
