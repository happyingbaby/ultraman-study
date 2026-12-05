import SwiftUI

@main
struct UltramanKidApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .preferredColorScheme(.dark)
        }
    }
}

enum Route: Equatable {
    case profiles
    case heroPicker
    case base
    case quiz
    case summary
}

@MainActor
final class AppState: ObservableObject {
    @Published var route: Route = .profiles
    @Published var profiles: [LearningProfile] = AppState.seedProfiles
    @Published var activeChildId: String = "p3"
    @Published var pickerChildId: String = "p4"

    @Published var level = 6
    @Published var exp = 486
    @Published var expMax = 500
    @Published var monsterHp = 100
    @Published var questions: [Question] = []
    @Published var qIndex = 0

    @Published var results: [String] = []
    @Published var reviewList: [ReviewItem] = []
    @Published var pendingList: [PendingItem] = []

    @Published var saveState: SaveState = .idle
    @Published var savedProgress: SavedProgress?
    @Published var elapsedSeconds = 708

    /// 后端训练标识；nil 表示离线，全部走演示数据
    @Published var sessionId: String?
    /// 后端是否连上，用于界面提示
    @Published var backendConnected = false

    enum SaveState { case idle, saving, failed, saved }

    struct SavedProgress {
        var level: Int
        var exp: Int
        var expMax: Int
        var hp: Int
        var monsterId: String
        var stage: Int
    }

    init() {
        #if DEBUG
        // shortcut: 仅截图核对用, 上线前删掉
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitestBase") {
            enterProfile("p3")
        } else if args.contains("-uitestBattle") || args.contains("-uitestSummary") {
            enterProfile("p3")
            startSession()
            if args.contains("-uitestSummary") { route = .summary }
        }
        #endif
    }

    static let seedProfiles: [LearningProfile] = [
        LearningProfile(
            id: "p3", name: "小星", grade: "三年级", heroId: "zero",
            level: 6, exp: 486, expMax: 500,
            units: [.chinese: true, .math: true, .english: true, .science: true],
            monsterHp: 100
        ),
        LearningProfile(
            id: "p4", name: "小舟", grade: "四年级", heroId: nil,
            level: 1, exp: 0, expMax: 300,
            units: [.chinese: true, .math: true, .english: true, .science: false],
            monsterHp: 100
        )
    ]

    var profile: LearningProfile {
        profiles.first { $0.id == activeChildId } ?? profiles[0]
    }

    var hero: Hero { DemoArt.hero(profile.heroId ?? "zero") }
    var stage: (stage: Int, monster: Monster) { DemoArt.stage(for: level) }

    func updateProfile(_ id: String, _ patch: (inout LearningProfile) -> Void) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        patch(&profiles[index])
    }

    func setHero(_ childId: String, _ heroId: String) {
        updateProfile(childId) { $0.heroId = heroId }
    }

    func enterProfile(_ childId: String) {
        activeChildId = childId
        savedProgress = nil
        let p = profile
        if p.heroId == nil {
            pickerChildId = childId
            route = .heroPicker
            return
        }
        level = p.level
        exp = p.exp
        expMax = p.expMax
        monsterHp = p.monsterHp
        route = .base
    }

    func visibleQuestions(for childId: String) -> [Question] {
        let units = profiles.first { $0.id == childId }?.units ?? [:]
        return DemoQuestions.questions(for: childId).filter { units[$0.subject] == true }
    }

    // MARK: - 后端

    /// 优先向后端要题目与进度；连不上就退回本地演示数据，孩子照样能玩。
    func startSession() {
        let fallback = visibleQuestions(for: activeChildId)
        guard !fallback.isEmpty else { return }
        resetSessionState()

        Task {
            do {
                let dto = try await APIClient.shared.startSession(childId: activeChildId)
                sessionId = dto.sessionId
                backendConnected = true
                questions = dto.questions.map(Self.convert)
                level = dto.level
                exp = dto.exp
                expMax = dto.expMax
                monsterHp = dto.monsterHp
            } catch {
                sessionId = nil
                backendConnected = false
                questions = fallback
                let p = profile
                let resume = savedProgress
                level = resume?.level ?? p.level
                exp = resume?.exp ?? p.exp
                expMax = resume?.expMax ?? p.expMax
                monsterHp = resume?.hp ?? p.monsterHp
            }
            qIndex = 0
            route = .quiz
        }
    }

    private func resetSessionState() {
        qIndex = 0
        results = []
        reviewList = []
        pendingList = []
        saveState = .idle
    }

    private static func convert(_ dto: APIClient.QuestionDTO) -> Question {
        Question(
            id: dto.id,
            subject: Subject(rawValue: dto.subject) ?? .math,
            kind: dto.kind == "record" ? .record : dto.kind == "photo" ? .photo : .choice,
            stem: dto.stem,
            passage: dto.passage,
            sentence: dto.sentence,
            focusWord: dto.focusWord,
            prompt: dto.prompt,
            support: dto.support,
            art: dto.art,
            options: dto.options.map { opt in
                AnswerOption(id: opt.id, label: opt.label, shape: Self.shape(opt.shape))
            },
            reward: dto.reward
        )
    }

    private static func shape(_ name: String?) -> IsoShape? {
        switch name {
        case "row": .row
        case "lShape": .lShape
        case "tee": .tee
        case "square": .square
        default: nil
        }
    }

    /// 后端连不上时返回 nil，调用方退回本地判定。
    func submitAnswer(questionId: String, selected: String?, helpUsed: Bool) async -> APIClient.SubmitDTO? {
        guard let sessionId else { return nil }
        do {
            return try await APIClient.shared.submit(
                sessionId: sessionId, childId: activeChildId,
                questionId: questionId, selected: selected, helpUsed: helpUsed
            )
        } catch {
            backendConnected = false
            return nil
        }
    }

    /// 媒体作答交给后端进待确认；失败只标记断线，不回滚本地状态。
    /// 未同步的记进 mediaRetries，收尾保存时再试一次。
    struct MediaUpload: Equatable {
        var questionId: String
        var kind: String
        var mediaRef: String
        var helpUsed: Bool
    }

    private(set) var mediaRetries: [MediaUpload] = []

    func submitMedia(questionId: String, kind: String, mediaRef: String, helpUsed: Bool) async {
        let upload = MediaUpload(questionId: questionId, kind: kind, mediaRef: mediaRef, helpUsed: helpUsed)
        guard await pushMedia(upload) else {
            if !mediaRetries.contains(upload) { mediaRetries.append(upload) }
            return
        }
        mediaRetries.removeAll { $0 == upload }
    }

    /// 返回是否已落到后端。
    private func pushMedia(_ upload: MediaUpload) async -> Bool {
        guard let sessionId else { return false }
        do {
            _ = try await APIClient.shared.submitMedia(
                sessionId: sessionId, childId: activeChildId,
                questionId: upload.questionId, kind: upload.kind,
                mediaRef: upload.mediaRef, helpUsed: upload.helpUsed
            )
            backendConnected = true
            return true
        } catch {
            backendConnected = false
            return false
        }
    }

    private func retryMediaUploads() async {
        var pending: [MediaUpload] = []
        for upload in mediaRetries {
            // 失败的留在队列里，下次收尾再试
            if await pushMedia(upload) == false { pending.append(upload) }
        }
        mediaRetries = pending
    }

    func fetchHint(questionId: String, step: Int) async -> [String]? {
        guard let sessionId else { return nil }
        do {
            return try await APIClient.shared.hint(
                sessionId: sessionId, questionId: questionId,
                childId: activeChildId, step: step
            ).hints
        } catch {
            backendConnected = false
            return nil
        }
    }

    func addPending(_ item: PendingItem) {
        if !pendingList.contains(where: { $0.id == item.id }) { pendingList.append(item) }
    }

    func addReview(_ title: String, _ sub: String, icon: String) {
        guard !title.isEmpty, !reviewList.contains(where: { $0.title == title }) else { return }
        reviewList.append(ReviewItem(title: title, sub: sub, icon: icon))
    }

    func saveSummary() {
        guard saveState == .idle || saveState == .failed else { return }
        saveState = .saving
        Task {
            if let sessionId {
                do {
                    await retryMediaUploads()
                    try await APIClient.shared.save(
                        sessionId: sessionId, childId: activeChildId,
                        level: level, exp: exp, expMax: expMax, monsterHp: monsterHp,
                        durationSeconds: elapsedSeconds
                    )
                    backendConnected = true
                } catch {
                    backendConnected = false
                }
            } else {
                try? await Task.sleep(for: .milliseconds(700))
            }
            savedProgress = SavedProgress(
                level: level, exp: exp, expMax: expMax, hp: monsterHp,
                monsterId: stage.monster.id, stage: stage.stage
            )
            updateProfile(activeChildId) {
                $0.level = level
                $0.exp = exp
                $0.expMax = expMax
                $0.monsterHp = monsterHp
            }
            saveState = .saved
        }
    }
}
