import Foundation

/// 孩子端只跟本机后端说话。第一批没有登录，也没有 HTTPS。
/// shortcut: 地址写死本机 8000 端口；换真机或部署时要改成配置项并走 HTTPS。
enum API {
    #if targetEnvironment(simulator)
    static let baseURL = URL(string: "http://127.0.0.1:8000")!
    #else
    static let baseURL = URL(string: "http://localhost:8000")!
    #endif
}

struct APIClient {
    static let shared = APIClient()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    // MARK: - DTO

    struct ProfileDTO: Decodable {
        var id: String
        var name: String
        var grade: String
        var heroId: String?
        var level: Int
        var exp: Int
        var expMax: Int
        var monsterHp: Int
        var units: [String: Bool]
    }

    struct OptionDTO: Decodable {
        var id: String
        var label: String
        var shape: String?
    }

    struct QuestionDTO: Decodable {
        var id: String
        var subject: String
        var kind: String
        var stem: String
        var unit: String
        var passage: String?
        var sentence: String?
        var focusWord: String?
        var prompt: String?
        var art: String?
        var options: [OptionDTO]
        var reward: Int
        var support: String
    }

    struct SessionDTO: Decodable {
        var sessionId: String
        var childId: String
        var questions: [QuestionDTO]
        var level: Int
        var exp: Int
        var expMax: Int
        var monsterHp: Int
        var stage: Int
        var monsterId: String
    }

    struct SubmitDTO: Decodable {
        var outcome: String
        var helped: Bool
        var expGain: Int
        var exp: Int
        var expMax: Int
        var level: Int
        var leveledUp: Bool
        var hpBefore: Int
        var hpAfter: Int
        var explain: [String]
        var correct: String?
    }

    struct MediaDTO: Decodable {
        var status: String
        var questionId: String
    }

    struct HintDTO: Decodable {
        var hints: [String]
        var used: Int
    }

    // MARK: - 请求

    private func send<T: Decodable>(_ path: String, method: String = "GET", body: Encodable? = nil) async throws -> T {
        var request = URLRequest(url: API.baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = 5
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try encoder.encode(AnyEncodable(body))
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try decoder.decode(T.self, from: data)
    }

    func profiles() async throws -> [ProfileDTO] {
        try await send("profiles")
    }

    func startSession(childId: String) async throws -> SessionDTO {
        struct Body: Encodable { var childId: String }
        return try await send("sessions", method: "POST", body: Body(childId: childId))
    }

    func hint(sessionId: String, questionId: String, childId: String, step: Int) async throws -> HintDTO {
        try await send("sessions/\(sessionId)/questions/\(questionId)/hint?child_id=\(childId)&step=\(step)")
    }

    func submit(sessionId: String, childId: String, questionId: String, selected: String?, helpUsed: Bool) async throws -> SubmitDTO {
        struct Body: Encodable { var childId: String; var questionId: String; var selected: String?; var helpUsed: Bool }
        return try await send(
            "sessions/\(sessionId)/submit",
            method: "POST",
            body: Body(childId: childId, questionId: questionId, selected: selected, helpUsed: helpUsed)
        )
    }

    func submitMedia(sessionId: String, childId: String, questionId: String,
                     kind: String, mediaRef: String, helpUsed: Bool) async throws -> MediaDTO {
        struct Body: Encodable { var childId: String; var questionId: String; var kind: String; var mediaRef: String; var helpUsed: Bool }
        return try await send(
            "sessions/\(sessionId)/media",
            method: "POST",
            body: Body(childId: childId, questionId: questionId, kind: kind, mediaRef: mediaRef, helpUsed: helpUsed)
        )
    }

    func save(sessionId: String, childId: String, level: Int, exp: Int, expMax: Int,
              monsterHp: Int, durationSeconds: Int) async throws {
        struct Body: Encodable {
            var childId: String; var level: Int; var exp: Int; var expMax: Int
            var monsterHp: Int; var durationSeconds: Int
        }
        let _: [String: Bool] = try await send(
            "sessions/\(sessionId)/save",
            method: "POST",
            body: Body(childId: childId, level: level, exp: exp, expMax: expMax,
                       monsterHp: monsterHp, durationSeconds: durationSeconds)
        )
    }

    enum APIError: Error {
        case badStatus(Int)
    }
}

/// 让结构体解码结果能塞进泛型 encode
private struct AnyEncodable: Encodable {
    private let encodeTo: (Encoder) throws -> Void
    init(_ wrapped: Encodable) { encodeTo = wrapped.encode }
    func encode(to encoder: Encoder) throws { try encodeTo(encoder) }
}
