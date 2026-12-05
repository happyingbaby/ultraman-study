import SwiftUI

@MainActor
final class QuizSession: ObservableObject {
    enum Phase { case answer, hint, correct, helped, wrong, explain, reveal, recording, photo }
    enum RecordState { case idle, recording, recorded, pending }
    enum PhotoState { case camera, captured, pending }

    @Published var phase: Phase = .answer
    @Published var selected: String?
    @Published var helpUsed = false
    @Published var hintStep = 0
    @Published var wrongAttempts = 0
    @Published var recordState: RecordState = .idle
    @Published var photoState: PhotoState = .camera
    @Published var elapsed = 708
    @Published var showTimeDialog = false
    @Published var toastText: String?

    @Published var gain = 0
    @Published var hpBefore = 100
    @Published var levelBefore = 6
    @Published var leveledUp = false

    /// 后端按需下发的提示与讲解；题目本身不下发答案，避免提前拿到
    @Published var hintLines: [String] = []
    @Published var explainLines: [String] = []
    @Published var correctAnswer: String?

    private weak var app: AppState?
    private var timer: Timer?
    private var recordTimer: Timer?
    private var toastTimer: Timer?

    var currentQuestion: Question? {
        guard let app, app.questions.indices.contains(app.qIndex) else { return nil }
        return app.questions[app.qIndex]
    }

    var timerText: String {
        String(format: "%02d:%02d", elapsed / 60, elapsed % 60)
    }

    var canSubmit: Bool {
        guard let q = currentQuestion else { return false }
        if q.kind == .record { return recordState == .recorded }
        if q.kind == .photo { return photoState == .captured }
        return selected != nil && (phase == .answer || phase == .hint)
    }

    var actionHint: String {
        if let q = currentQuestion, q.kind == .record {
            switch recordState {
            case .idle: return "先完成录音"
            case .recording: return "正在录音"
            case .recorded: return "录音将交给初评"
            case .pending: return "等待家长确认"
            }
        }
        if currentQuestion?.kind == .photo {
            return photoState == .captured ? "确认后交给初评" : "先把作业拍进画面"
        }
        if phase == .answer || phase == .hint {
            if let selected { return "已选择 \(selected.uppercased())" }
            return "先选择一个答案"
        }
        return ""
    }

    var typeLabel: String {
        guard let q = currentQuestion else { return "" }
        switch q.kind {
        case .choice: return "选择题"
        case .record: return "录音作答"
        case .photo: return "拍照作答"
        }
    }

    var demoLabel: String {
        guard let q = currentQuestion else { return "" }
        switch q.kind {
        case .choice: return "演示题 · 非教材原文"
        case .record: return "演示录音 · 不调用麦克风"
        case .photo: return "演示照片 · 不调用相机"
        }
    }

    var battleState: String {
        if phase == .recording { return "录音中 · 战斗静止" }
        if recordState == .pending || photoState == .pending { return "等待家长确认" }
        if phase == .hint || phase == .explain || phase == .wrong { return "战斗暂停" }
        if phase == .photo { return "作答中 · 战斗静止" }
        return "战斗进行中"
    }

    var battleStateKind: StatusDot.Kind {
        if phase == .hint || phase == .explain || phase == .wrong { return .amber }
        if phase == .recording || phase == .photo { return .muted }
        return .energy
    }

    func attach(_ app: AppState) {
        self.app = app
        resetForQuestion(keepTimer: true)
        startTimer()
        if let q = currentQuestion, q.kind == .record {
            phase = .recording
        } else if let q = currentQuestion, q.kind == .photo {
            phase = .photo
        }
    }

    func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.elapsed += 1 }
        }
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func resetForQuestion(keepTimer: Bool) {
        phase = .answer
        hintLines = []
        explainLines = []
        correctAnswer = nil
        selected = nil
        helpUsed = false
        hintStep = 0
        wrongAttempts = 0
        recordState = .idle
        photoState = .camera
        if let q = currentQuestion {
            if q.kind == .record { phase = .recording }
            if q.kind == .photo { phase = .photo }
        }
    }

    // MARK: - Choice

    /// 后端连上时以后端判定为准（含奖励去重）；连不上退回本地判定。
    func submit() {
        guard let app, let q = currentQuestion, let selected else { return }
        levelBefore = app.level
        hpBefore = app.monsterHp
        Task {
            if let dto = await app.submitAnswer(questionId: q.id, selected: selected, helpUsed: helpUsed) {
                apply(dto, to: app, question: q)
                return
            }
            submitLocally(app: app, question: q, selected: selected)
        }
    }

    private func apply(_ dto: APIClient.SubmitDTO, to app: AppState, question q: Question) {
        gain = dto.expGain
        app.exp = dto.exp
        app.expMax = dto.expMax
        app.level = dto.level
        app.monsterHp = dto.hpAfter
        leveledUp = dto.leveledUp
        helpUsed = dto.helped

        switch dto.outcome {
        case "correct":
            app.results.append(dto.helped ? "helped" : "independent")
            if dto.helped {
                app.addReview(q.review, "帮助后答对，保留复习标记", icon: "lifebuoy")
            }
            phase = dto.helped ? .helped : .correct
        case "reveal":
            app.results.append("wrong")
            app.addReview(q.review, "答错，已加入复习", icon: "rotate")
            correctAnswer = dto.correct
            explainLines = dto.explain
            phase = .reveal
        default:
            wrongAttempts += 1
            self.selected = nil
            phase = .wrong
        }
    }

    private func submitLocally(app: AppState, question q: Question, selected: String) {
        let correct = selected == q.correct
        gain = helpUsed ? 8 : q.reward

        if correct {
            app.exp += gain
            var levels = 0
            while app.exp >= app.expMax {
                app.exp -= app.expMax
                app.level += 1
                app.expMax += 60
                levels += 1
            }
            leveledUp = levels > 0
            let damage = (q.attack * 3)
            app.monsterHp = max(0, app.monsterHp - damage)
            app.results.append(helpUsed ? "helped" : "independent")
            if helpUsed {
                app.addReview(q.review, "帮助后答对，保留复习标记", icon: "lifebuoy")
            }
            phase = helpUsed ? .helped : .correct
        } else {
            wrongAttempts += 1
            if wrongAttempts >= 2 {
                app.results.append("wrong")
                app.addReview(q.review, "答错，已加入复习", icon: "rotate")
                phase = .reveal
            } else {
                self.selected = nil
                phase = .wrong
            }
        }
    }

    /// 提示文案：后端下发的优先，没连上就用本地演示题自带的两步提示
    var visibleHints: [String] {
        let local = currentQuestion?.hint ?? []
        return hintLines.isEmpty ? local : hintLines
    }

    var visibleExplain: [String] {
        let local = currentQuestion?.explain ?? []
        return explainLines.isEmpty ? local : explainLines
    }

    func openHint() {
        helpUsed = true
        guard let app, let q = currentQuestion, q.kind == .choice else { return }
        hintStep = 0
        selected = nil
        phase = .hint
        Task {
            if let lines = await app.fetchHint(questionId: q.id, step: 0) {
                hintLines = lines
            }
        }
    }

    func nextHint() {
        guard let app, let q = currentQuestion else { return }
        let total = max(visibleHints.count, 1)
        hintStep = min(hintStep + 1, total - 1)
        Task {
            if let lines = await app.fetchHint(questionId: q.id, step: hintStep) {
                hintLines = lines
            }
        }
    }

    func openExplain() {
        guard currentQuestion?.kind == .choice else { return }
        helpUsed = true
        phase = .explain
    }

    func retry() {
        phase = .answer
        selected = nil
    }

    func advance() {
        guard let app else { return }
        if app.qIndex + 1 < app.questions.count {
            app.qIndex += 1
            resetForQuestion(keepTimer: true)
        } else {
            stopTimer()
            app.elapsedSeconds = elapsed
            app.route = .summary
        }
    }

    // MARK: - Record

    func toggleRecording() {
        switch recordState {
        case .idle, .recorded:
            recordState = .recording
            recordTimer?.invalidate()
            var ticks = 0
            recordTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.recordState == .recording else { return }
                    ticks += 1
                    if ticks >= 6 { self.recordState = .recorded; self.recordTimer?.invalidate() }
                }
            }
        case .recording:
            recordState = .recorded
            recordTimer?.invalidate()
        case .pending:
            break
        }
    }

    func finishRecord() {
        guard let app, let q = currentQuestion else { return }
        recordState = .pending
        app.results.append("pending")
        app.addReview(q.review, "初评提示需再练，等待家长复核", icon: "volume")
        app.addPending(PendingItem(id: q.id, subject: q.subject.name, kind: .audio, title: "英语 · 录音"))
        let ref = "ultraman/\(app.activeChildId)/\(q.id).m4a"
        Task { await app.submitMedia(questionId: q.id, kind: "record", mediaRef: ref, helpUsed: helpUsed) }
    }

    // MARK: - Photo

    func submitPhoto() {
        guard let app, let q = currentQuestion else { return }
        if photoState == .camera {
            photoState = .captured
        } else {
            photoState = .pending
            app.results.append("pending")
            app.addPending(PendingItem(id: q.id, subject: q.subject.name, kind: .photo, title: "科学 · 照片"))
            let ref = "ultraman/\(app.activeChildId)/\(q.id).jpg"
            Task { await app.submitMedia(questionId: q.id, kind: "photo", mediaRef: ref, helpUsed: helpUsed) }
        }
    }

    func toast(_ text: String) {
        toastText = text
        toastTimer?.invalidate()
        toastTimer = Timer.scheduledTimer(withTimeInterval: 2.4, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.toastText = nil }
        }
    }

    deinit {
        timer?.invalidate()
        recordTimer?.invalidate()
    }
}

struct TimeDialog: View {
    @ObservedObject var session: QuizSession
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                ConsoleLabel(text: "TIME LIMIT / 15:00", color: Theme.ink400)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Ico(key: "x", size: 16).foregroundStyle(Theme.ink500)
                }
                .buttonStyle(.plain)
            }
            Text("训练时间到了").font(.kid(26, weight: .heavy)).foregroundStyle(Theme.ink)
            Text("已练约 15 分钟（演示）。完成当前题，或看完讲解再收尾。")
                .font(.kid(16)).foregroundStyle(Theme.ink600)
            HStack(spacing: 10) {
                Button("完成当前题再收尾") {
                    dismiss()
                    session.stopTimer()
                    app.elapsedSeconds = session.elapsed
                    app.route = .summary
                }
                .buttonStyle(KidButtonStyle(kind: .primary, light: true))
                if session.currentQuestion?.kind == .choice {
                    Button("看完讲解再收尾") {
                        dismiss()
                        session.openExplain()
                    }
                    .buttonStyle(KidButtonStyle(kind: .secondary, light: true))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
