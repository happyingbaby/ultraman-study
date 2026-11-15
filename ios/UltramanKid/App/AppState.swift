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

    func startSession() {
        questions = visibleQuestions(for: activeChildId)
        guard !questions.isEmpty else { return }
        let p = profile
        let resume = savedProgress
        level = resume?.level ?? p.level
        exp = resume?.exp ?? p.exp
        expMax = resume?.expMax ?? p.expMax
        monsterHp = resume?.hp ?? p.monsterHp
        qIndex = 0
        results = []
        reviewList = []
        pendingList = []
        saveState = .idle
        route = .quiz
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
            try? await Task.sleep(for: .milliseconds(700))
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
