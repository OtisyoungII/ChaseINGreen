import Foundation
import CryptoKit

enum AgentFailure: Error {
    case invalid, mismatch, incomplete, changed, stalled, limit, denied, offline, persistence
}

struct AppAgentPair: Codable, Sendable {
    let key: String
    let secret: String
    var valid: Bool {
        key != secret && [key,secret].allSatisfy {
            $0.range(of: #"^[A-Za-z0-9_+/=-]{16,512}$"#, options:.regularExpression) != nil &&
            !$0.contains(where: { $0.isWhitespace })
        }
    }
}

enum AgentRead: String, CaseIterable {
    case metadata = "/v1/api-keys/current"
    case wallets = "/v1/crypto-account"
    case cash = "/v1/fiat-account"
    case portfolio = "/v1/portfolio"
    case allocation = "/v1/currency_allocation"
    case prices = "/v1/crypto/coins"
    case history = "/v1/transactions"

    func request(_ pair: AppAgentPair, cursor: [String:String] = [:], nested: Bool = false) throws -> URLRequest {
        guard pair.valid, self == .history || cursor.isEmpty else { throw AgentFailure.invalid }
        var url = URLComponents()
        url.scheme = "https"
        url.host = "wapi.crypto.com"
        url.path = rawValue
        var values: [String:String] = [:]
        switch self {
        case .allocation: values = ["currency":"ETH"]
        case .prices: values = ["sort_by":"rank","sort_direction":"asc","native_currency":"USD","page_size":"10"]
        case .history where !cursor.isEmpty:
            guard cursor["last_id"] != nil || cursor["pagination_key"] != nil,
                  cursor.keys.allSatisfy({ ["last_id","pagination_key","count","sort_by","order"].contains($0) }),
                  cursor.values.allSatisfy({ !$0.isEmpty && $0.utf8.count <= 2048 }),
                  (1...100).contains(Int(cursor["count"] ?? "20") ?? 0),
                  (cursor["order"] ?? "desc").lowercased() == "desc" else { throw AgentFailure.invalid }
            for (k,v) in cursor { values[nested ? "pagination[\(k)]" : k] = v }
        default: break
        }
        if !values.isEmpty {
            url.queryItems = values.sorted { $0.key < $1.key }.map { URLQueryItem(name:$0.key,value:$0.value) }
            url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        }
        guard let target = url.url else { throw AgentFailure.invalid }
        var r = URLRequest(url:target, cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:12)
        r.httpMethod = "GET"
        let stamp = String(Int64(Date().timeIntervalSince1970 * 1000))
        let sig = HMAC<SHA256>.authenticationCode(for: Data((stamp+"GET"+rawValue).utf8),
                                                   using:SymmetricKey(data:Data(pair.secret.utf8)))
        r.setValue(pair.key, forHTTPHeaderField:"Cdc-Api-Key")
        r.setValue(stamp, forHTTPHeaderField:"Cdc-Api-Timestamp")
        r.setValue(Data(sig).base64EncodedString(), forHTTPHeaderField:"Cdc-Api-Signature")
        return r
    }
}

private final class AppAgentTransport: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) { completionHandler(nil) }
    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        completionHandler(challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
                          ? .performDefaultHandling : .cancelAuthenticationChallenge, nil)
    }
}

struct AgentSnapshot {
    let count: Int
    let holdings: [(String,String)]
    let cash, total, available, portfolio: String
    let history: Int?
    let historyIssue: AgentFailure?
    let stale, sampled: Int
    let binding: Data
}

final class AppAgentReader {
    typealias Object = [String:Any]
    private let pair: AppAgentPair
    private let session: URLSession
    private var budget = 98
    private var last = Date.distantPast
    private var owner: String?
    init(_ pair:AppAgentPair) {
        self.pair = pair
        let c = URLSessionConfiguration.ephemeral
        c.urlCredentialStorage = nil
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCache = nil
        c.timeoutIntervalForResource = 20
        session = URLSession(configuration:c,delegate:AppAgentTransport(),delegateQueue:nil)
    }
    deinit { session.invalidateAndCancel() }

    private func fetch(_ endpoint:AgentRead, _ cursor:[String:String] = [:], nested:Bool = false) async throws -> Object {
        for attempt in 0...1 {
            guard budget > 0 else { throw AgentFailure.limit }
            budget -= 1
            try await Task.sleep(for:.seconds(max(0,1.1+last.timeIntervalSinceNow)))
            try Task.checkCancellation()
            last = Date()
            let request = try endpoint.request(pair,cursor:cursor,nested:nested)
            do {
                let (stream, response) = try await session.bytes(for:request)
                guard let http = response as? HTTPURLResponse else { throw AgentFailure.offline }
                if http.statusCode == 429 {
                    let delay = Double(http.value(forHTTPHeaderField:"Retry-After") ?? "60") ?? .infinity
                    guard attempt == 0, delay <= 90 else { throw AgentFailure.limit }
                    try await Task.sleep(for:.seconds(max(60,delay)))
                    continue
                }
                guard http.statusCode == 200 else { throw AgentFailure.denied }
                var data = Data()
                for try await byte in stream {
                    guard data.count < 8_000_000 else { throw AgentFailure.incomplete }
                    data.append(byte)
                }
                guard let obj = try JSONSerialization.jsonObject(with:data) as? Object,
                      let ok = obj["ok"] as? NSNumber, CFGetTypeID(ok) == CFBooleanGetTypeID(), ok.boolValue
                else { throw AgentFailure.incomplete }
                return obj
            } catch let e as URLError where attempt == 0 && [.networkConnectionLost,.timedOut,.cannotConnectToHost].contains(e.code) {
                try await Task.sleep(for:.seconds(2))
            }
        }
        throw AgentFailure.offline
    }

    static func identifier(_ x:Any?) throws -> String {
        if let s = x as? String, !s.isEmpty { return s }
        if let n = x as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { return n.stringValue }
        throw AgentFailure.incomplete
    }
    static func time(_ x:Any?) throws -> Date {
        let formatter = ISO8601DateFormatter()
        let s = try identifier(x)
        formatter.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        if let d = formatter.date(from:s) { return d }
        formatter.formatOptions = [.withInternetDateTime]
        guard let d = formatter.date(from:s) else { throw AgentFailure.incomplete }
        return d
    }
    struct History {
        var ids = [String]()
        var records = [String:Data]()
        var cursors = Set<[String:String]>()
        var user: String?
        var last = Date.distantFuture
        var pages = 0
        var declared: Int?
        mutating func append(_ d:Object) throws -> [String:String]? {
            pages += 1
            guard pages <= 40, let rows = d["transactions"] as? [Object], rows.count <= 100,
                  let meta = d["meta"] as? Object, let p = meta["pagination"] as? Object
            else { throw AgentFailure.incomplete }
            let start = ids.count
            // Some App responses return a flag or a value below the first page size.
            if let n = p["total"] as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
               pages == 1, n.intValue >= rows.count { declared = n.intValue }
            for row in rows {
                let who = try identifier(row["user_uuid"])
                guard user == nil || who == user else { throw AgentFailure.mismatch }
                user = who
                let id = try identifier(row["id"])
                let date = try time(row["created_at"])
                let fields = row.filter { ["kind","amount","to_amount","fee","status","created_at","account_id"].contains($0.key) }
                guard fields["kind"] is String, fields["amount"] is Object, fields["status"] is String else { throw AgentFailure.incomplete }
                let digest = Data(SHA256.hash(data:try JSONSerialization.data(withJSONObject:fields,options:.sortedKeys)))
                if let previous = records[id] {
                    guard previous == digest else { throw AgentFailure.changed }
                    continue
                }
                guard date <= last else { throw AgentFailure.changed }
                last = date
                ids.append(id)
                records[id] = digest
            }
            guard let next = p["next"], !(next is NSNull) else {
                guard declared == nil || declared == ids.count,
                      p.keys.contains("next") || declared == ids.count else { throw AgentFailure.incomplete }
                return nil
            }
            guard let raw = next as? Object, !raw.isEmpty else { throw AgentFailure.incomplete }
            let cursor = try raw.filter { !($0.value is NSNull) }.mapValues { try identifier($0) }
            guard !cursor.isEmpty, ids.count > start, cursors.insert(cursor).inserted else { throw AgentFailure.stalled }
            return cursor
        }
    }
    private func traverse(_ nested:Bool) async throws -> History {
        var state = History()
        var cursor = [String:String]()
        repeat {
            let page = try await fetch(.history,cursor,nested:nested)
            guard let next = try state.append(page) else { return state }
            cursor = next
        } while state.pages < 40
        throw AgentFailure.incomplete
    }
    private func history() async throws -> Int {
        var nested = false
        let first: History
        do { first = try await traverse(false) }
        catch AgentFailure.stalled { nested = true; first = try await traverse(true) }
        let second = try await traverse(nested)
        guard first.user == second.user, first.ids == second.ids, first.records == second.records else { throw AgentFailure.changed }
        return first.ids.count
    }
    static func number(_ x:Any?, _ unit:String) throws -> Decimal {
        guard let obj = x as? Object, obj["currency"] as? String == unit,
              let raw = obj["amount"] as? String, raw.range(of:#"^\d{1,20}(\.\d{1,36})?$"#,options:.regularExpression) != nil,
              raw.filter({ $0.isNumber }).count <= 38,
              let value = Decimal(string:raw,locale:Locale(identifier:"en_US_POSIX")) else { throw AgentFailure.incomplete }
        return value
    }
    static func project(_ wallets:[Object]) throws -> [(String,String)] {
        guard !wallets.isEmpty else { throw AgentFailure.incomplete }
        var seen = Set<String>()
        var result = [(String,String)]()
        for w in wallets {
            guard let c = w["currency"] as? String, c.range(of:#"^[A-Z0-9_.-]{1,32}$"#,options:.regularExpression) != nil,
                  seen.insert(c).inserted else { throw AgentFailure.incomplete }
            let total = try number(w["balance"],c)
            guard try total == number(w["available"],c) + number(w["locked"],c) else { throw AgentFailure.incomplete }
            if total > 0 { result.append((c,total.description)) }
        }
        return result
    }
    static func fresh(_ timestamp:Any?, now:Date) -> Bool {
        guard let ms = timestamp as? Int64 else { return false }
        let age = now.timeIntervalSince1970 * 1000 - Double(ms)
        return (0...15000).contains(age)
    }
    private func metadata() async throws -> String {
        guard let meta = try await fetch(.metadata)["api_key"] as? Object,
              meta["api_key"] as? String == pair.key, meta["status"] as? String == "active",
              try Self.time(meta["expires_at"]) > Date() else { throw AgentFailure.denied }
        return try Self.identifier(meta["id"])
    }
    func snapshot(expected:Data?) async throws -> AgentSnapshot {
        defer { session.invalidateAndCancel() }
        let kid = try await metadata()
        guard let account = try await fetch(.wallets)["account"] as? Object,
              let rows = account["wallets"] as? [Object] else { throw AgentFailure.incomplete }
        let accountID = try Self.identifier(account["id"])
        let binding = Data(SHA256.hash(data:try JSONEncoder().encode(["crypto_com_app",kid,accountID])))
        guard expected == nil || expected == binding else { throw AgentFailure.mismatch }
        let positions = try Self.project(rows)
        let portfolio = try await fetch(.portfolio)
        guard let fiat = try await fetch(.cash)["account"] as? Object,
              let balances = fiat["balances"] as? [Object],
              let usd = balances.first(where: { $0["currency"] as? String == "USD" }) else { throw AgentFailure.incomplete }
        let cash = try Self.number(usd["amount"],"USD")
        guard try cash + Self.number(usd["unsettled_amount"],"USD") == Self.number(usd["total_amount"],"USD")
        else { throw AgentFailure.incomplete }
        let allocation = try await fetch(.allocation)
        guard allocation.keys.count > 1 else { throw AgentFailure.incomplete }
        guard let coins = try await fetch(.prices)["coins"] as? [Object], coins.count == 10 else { throw AgentFailure.incomplete }
        let received = Date()
        // Age diagnostics only. No price is emitted to Scanner, execution, or customer feeds.
        let stale = coins.filter { !Self.fresh($0["updated_at"],now:received) }.count
        var count:Int?
        var issue:AgentFailure?
        do { count = try await history() }
        catch let e as AgentFailure where [.incomplete,.changed,.stalled,.invalid].contains(e) { issue = e }
        guard try await metadata() == kid,
              let last = try await fetch(.wallets)["account"] as? Object,
              try Self.identifier(last["id"]) == accountID,
              let finalRows = last["wallets"] as? [Object], finalRows.count == rows.count,
              try Self.project(finalRows).elementsEqual(positions,by: ==) else { throw AgentFailure.changed }
        return try AgentSnapshot(count:rows.count,holdings:positions,cash:cash.description,
            total:Self.number(account["native_balance"],"USD").description,
            available:Self.number(account["total_native_available_balance"],"USD").description,
            portfolio:Self.number(portfolio["price_native"],"USD").description,
            history:count,historyIssue:issue,stale:stale,sampled:coins.count,binding:binding)
    }
}
