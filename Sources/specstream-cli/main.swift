// swift run specstream-cli check            live, no key, nothing charged
// swift run specstream-cli search <query>   and extract <url>, cse, bing, tavily, exa
import Foundation
import SpecStream

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else {
    FileHandle.standardError.write("usage: check | search <q> | extract <url>... | cse <q> | bing <q> | tavily <q> | exa <q>\n".data(using: .utf8)!)
    exit(2)
}
let ss = SpecStream()
let rest = args.dropFirst().joined(separator: " ")

func show(_ rows: [(String?, String?)]) {
    for (i, r) in rows.enumerated() { print("\(i + 1). \(r.0 ?? "")\n   \(r.1 ?? "")") }
}

do {
    switch command {
    case "check":
        let dialects = try await ss.dialects()
        print("API reachable: \(Set(dialects.compactMap(\.name)).count) drop-in APIs on \(dialects.count) routes at \(ss.baseURL.absoluteString)")
        for d in dialects where ["google", "bing", "tavily", "exa"].contains(d.id ?? "") {
            print("  \((d.name ?? "").padding(toLength: 32, withPad: " ", startingAt: 0)) replaces \(d.replaces ?? "")")
        }
        for l in try await ss.findLists("nonprofits", limit: 3) {
            print("  ready list: \(String(repeating: " ", count: max(0, 9 - String(l.rows ?? 0).count)))\(l.rows ?? 0) rows  \(l.page ?? "")")
        }
        if ss.apiKey == nil {
            print("SPECSTREAM_API_KEY is not set: search, extract and the drop-in routes need it (Agents & API at https://specstream.ai/workspace)")
        }
    case "search": show(try await ss.webSearch(rest).map { ($0.title, $0.url) })
    case "extract":
        for p in try await ss.extract(Array(args.dropFirst())) {
            let text = p.text ?? ""
            print("# \(p.title ?? "") (\(p.url ?? ""), \(p.status ?? ""))\n\(text.count > 1500 ? String(text.prefix(1500)) + "..." : text)\n")
        }
    case "cse": show(try await ss.googleCSE(rest).map { ($0.title, $0.link) })
    case "bing": show(try await ss.bing(rest).map { ($0.name, $0.url) })
    case "tavily": show(try await ss.tavily(rest).map { ($0.title, $0.url) })
    case "exa": show(try await ss.exa(rest).map { ($0.title, $0.url) })
    default:
        FileHandle.standardError.write("unknown command: \(command)\n".data(using: .utf8)!)
        exit(2)
    }
} catch {
    FileHandle.standardError.write("\(error)\n".data(using: .utf8)!)
    exit(1)
}
