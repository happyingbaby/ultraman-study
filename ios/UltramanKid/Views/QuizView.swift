import SwiftUI

struct QuizView: View {
    @EnvironmentObject private var app: AppState
    @StateObject private var session = QuizSession()

    var body: some View {
        VStack(spacing: 0) {
            quizHeader
            GeometryReader { geo in
                HStack(spacing: 20) {
                    BattlePanel(
                        mode: .quiz,
                        hero: app.hero, heroLevel: app.level,
                        monster: app.stage.monster, stage: app.stage.stage,
                        monsterHp: app.monsterHp, exp: app.exp, expMax: app.expMax,
                        stateText: session.battleState,
                        stateKind: session.battleStateKind,
                        note: "提示、讲解与录音时，战斗保持静止。"
                    )
                    .frame(width: geo.size.width * 0.34)

                    questionPanel
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = session.toastText {
                Text(toast)
                    .font(.kid(14))
                    .foregroundStyle(Theme.onDark)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.ink700))
                    .overlay(Capsule().stroke(Theme.lineDarkStrong))
                    .padding(.bottom, 28)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: session.toastText)
        .onAppear { session.attach(app) }
    }

    private var quizHeader: some View {
        HStack(spacing: 12) {
            HStack(spacing: 9) {
                AvatarView(image: app.profile.heroId.map { _ in app.hero.bust(for: app.level) }, size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(app.profile.name).font(.kid(15, weight: .bold))
                    Text(app.profile.grade).font(.kid(11)).foregroundStyle(Theme.onDarkMuted)
                }
            }
            subjectChip
            Text(UnitCatalog.unit(app.activeChildId, session.currentQuestion?.subject ?? .math))
                .font(.kid(13))
                .foregroundStyle(Theme.onDarkMuted)
                .lineLimit(1)
            Spacer()
            HStack(spacing: 6) {
                Ico(key: "clock", size: 14).foregroundStyle(Theme.energy)
                Text(session.timerText).font(.mono(13))
            }
            .foregroundStyle(Theme.onDarkMuted)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.lineDark))

            Button("收尾") { session.showTimeDialog = true }
                .buttonStyle(KidButtonStyle(kind: .quiet))
        }
        .padding(.horizontal, 24)
        .frame(height: 72)
        .background(Theme.ink900)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.lineDark).frame(height: 1) }
    }

    private var subjectChip: some View {
        Text(session.currentQuestion?.subject.name ?? "数学")
            .font(.kid(13, weight: .bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.lineDarkStrong))
    }

    private var questionPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("Q\(app.qIndex + 1)").font(.kid(22, weight: .heavy))
                Text(session.typeLabel).font(.kid(13)).foregroundStyle(Theme.ink500)
                Spacer()
                Text("\(app.qIndex + 1) / \(app.questions.count)")
                    .font(.mono(13, weight: .regular))
                    .foregroundStyle(Theme.ink500)
                Text(session.demoLabel)
                    .font(.kid(11))
                    .foregroundStyle(Theme.ink500)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.silverDeep))
            }
            .padding(.bottom, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.silver).frame(height: 1) }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch session.phase {
                    case .answer, .hint:
                        answerBody
                    case .correct:
                        correctBody(helped: false)
                    case .helped:
                        correctBody(helped: true)
                    case .wrong:
                        wrongBody
                    case .explain:
                        explainBody
                    case .reveal:
                        revealBody
                    case .recording:
                        recordBody
                    case .photo:
                        photoBody
                    }
                }
                .padding(.top, 16)
            }
            .scrollIndicators(.hidden)

            Divider().overlay(Theme.silver)
            actionBar
                .padding(.top, 12)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
        .background(RoundedRectangle(cornerRadius: Theme.panelRadius).fill(Theme.cloud))
        .overlay(RoundedRectangle(cornerRadius: Theme.panelRadius).stroke(Theme.silver))
        .sheet(isPresented: $session.showTimeDialog) {
            TimeDialog(session: session)
                .presentationDetents([.height(320)])
                .presentationBackground(Theme.cloud)
        }
    }

    // MARK: - Bodies

    @ViewBuilder
    private var answerBody: some View {
        if let q = session.currentQuestion {
            if q.kind == .record {
                recordBody
            } else if q.kind == .photo {
                photoBody
            } else if session.phase == .hint {
                hintPanel(q)
            } else {
                Text(q.stem).font(.kid(26, weight: .bold)).lineSpacing(5).foregroundStyle(Theme.ink)
                if let passage = q.passage {
                    Text(passage)
                        .font(.kid(20))
                        .foregroundStyle(Theme.ink700)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.silverSoft))
                }
                if q.art == "iso" {
                    IsoObjectView().frame(height: 190)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.silverSoft))
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(q.options) { option in
                        optionRow(q, option)
                    }
                }
                if session.helpUsed {
                    HStack(spacing: 6) {
                        Ico(key: "info", size: 14)
                        Text("已看过提示，答对后仍会标记“需要复习”。")
                    }
                    .font(.kid(13))
                    .foregroundStyle(Theme.amber)
                }
            }
        }
    }

    private func hintPanel(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                Ico(key: "pause", size: 16)
                Text("战斗暂停 · 提示 \(session.hintStep + 1) / \(max(session.visibleHints.count, 1))")
                    .font(.kid(13, weight: .semibold))
            }
            .foregroundStyle(Theme.amber)

            Text("先看这一步").font(.kid(30, weight: .heavy))

            VStack(alignment: .leading, spacing: 10) {
                ForEach(0...min(session.hintStep, max(session.visibleHints.count, 1) - 1), id: \.self) { i in
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(format: "%02d", i + 1))
                            .font(.mono(13))
                            .foregroundStyle(Theme.ink400)
                        Text(session.visibleHints.indices.contains(i) ? session.visibleHints[i] : "")
                            .font(.kid(18)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.amberSoft))

            Text("看提示不会扣经验；答对后仍会标记“需要复习”。")
                .font(.kid(14))
                .foregroundStyle(Theme.ink500)

            HStack(spacing: 10) {
                if session.hintStep + 1 < max(session.visibleHints.count, 1) {
                    Button {
                        session.nextHint()
                    } label: {
                        Text("再看一步")
                    }
                    .buttonStyle(KidButtonStyle(kind: .primary, light: true))
                }
                Button("看分步讲解") { session.openExplain() }
                    .buttonStyle(KidButtonStyle(kind: .secondary, light: true))
                Button("再答一次") { session.retry() }
                    .buttonStyle(KidButtonStyle(kind: .ghost, light: true))
            }
        }
    }

    private func optionRow(_ q: Question, _ option: AnswerOption) -> some View {
        let selected = session.selected == option.id
        return Button {
            session.selected = option.id
        } label: {
            HStack(spacing: 12) {
                Text(option.id.uppercased())
                    .font(.mono(14, weight: .bold))
                    .frame(width: 34, height: 34)
                    .background(selected ? Theme.ink : Theme.silverSoft, in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(selected ? Theme.ink : Theme.silver))
                    .foregroundStyle(selected ? .white : Theme.ink500)
                if let shape = option.shape {
                    IsoOptionView(shape: shape).frame(width: 54, height: 34)
                }
                Text(option.label).font(.kid(18)).foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selected ? Color(hex: 0xEAF2F8) : Theme.paper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? Theme.ink : Theme.silver)
            )
        }
        .buttonStyle(.plain)
        .disabled(session.phase != .answer && session.phase != .hint)
    }

    private func correctBody(helped: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                Ico(key: helped ? "lifebuoy" : "check-circle", size: 19)
                Text(helped ? "帮助后完成" : "独立完成").font(.kid(14, weight: .semibold))
            }
            .foregroundStyle(helped ? Theme.amber : Theme.energy)

            Text(helped ? "这次答对了" : "答对了")
                .font(.kid(38, weight: .heavy))

            Text("经验 +\(session.gain) · 怪兽体力 \(session.hpBefore)% → \(app.monsterHp)%")
                .font(.kid(20))
                .foregroundStyle(Theme.ink700)

            if session.leveledUp {
                HStack(spacing: 6) {
                    Ico(key: "spark", size: 16)
                    Text("Lv.\(session.levelBefore) → Lv.\(app.level)").font(.kid(15, weight: .bold))
                }
                .foregroundStyle(Theme.energy)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.energySoft))
            }

            Text(helped ? "仍会保留“需要复习”标记，后面的训练会再出现相似题。"
                 : "经验只记录训练进度，不代表掌握程度。")
                .font(.kid(15))
                .foregroundStyle(Theme.ink600)
        }
    }

    private var wrongBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                Ico(key: "x-circle", size: 19)
                Text("未答对 · 战斗暂停").font(.kid(14, weight: .semibold))
            }
            .foregroundStyle(Theme.danger)
            Text("这次没答对").font(.kid(38, weight: .heavy))
            Text("不扣经验，怪兽也不掉血。").font(.kid(20)).foregroundStyle(Theme.ink700)
            Text("先看提示，再试一次；也可以直接看分步讲解。")
                .font(.kid(15)).foregroundStyle(Theme.ink600)
            HStack(spacing: 10) {
                Button {
                    session.openHint()
                } label: {
                    HStack(spacing: 6) { Ico(key: "lifebuoy", size: 17); Text("看提示") }
                }
                .buttonStyle(KidButtonStyle(kind: .primary, light: true))
                Button("直接看讲解") { session.openExplain() }
                    .buttonStyle(KidButtonStyle(kind: .secondary, light: true))
            }
        }
    }


    private var explainBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                Ico(key: "pause", size: 16)
                Text("战斗暂停 · 分步讲解").font(.kid(13, weight: .semibold))
            }
            .foregroundStyle(Theme.amber)
            Text("把思路拆开看").font(.kid(30, weight: .heavy))
            if session.currentQuestion != nil {
                ForEach(Array(session.visibleExplain.enumerated()), id: \.offset) { i, line in
                    HStack(alignment: .top, spacing: 12) {
                        Text(String(format: "%02d", i + 1)).font(.mono(14)).foregroundStyle(Theme.energy)
                        Text(line).font(.kid(18)).lineSpacing(4)
                    }
                }
                Text("看完讲解再收尾，本题不计经验；也可以再答一次。")
                    .font(.kid(14)).foregroundStyle(Theme.ink500)
            }
            Button("我明白了，再答一次") { session.retry() }
                .buttonStyle(KidButtonStyle(kind: .primary, light: true))
        }
    }

    private var revealBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                Ico(key: "info", size: 18)
                Text("这道题先到这里").font(.kid(14, weight: .semibold))
            }
            .foregroundStyle(Theme.ink500)
            if let q = session.currentQuestion {
                let answer = session.correctAnswer ?? q.correct
                Text("正确答案是 \(answer.uppercased())").font(.kid(32, weight: .heavy))
                if let opt = q.options.first(where: { $0.id == answer }) {
                    Text(opt.label).font(.kid(20)).foregroundStyle(Theme.ink700)
                }
            }
            Text("已加入复习，后面的训练会再出现相似题。不扣经验，怪兽也不掉血。")
                .font(.kid(15)).foregroundStyle(Theme.ink600)
        }
    }

    // MARK: - Record

    private var recordBody: some View {
        HStack(spacing: 16) {
            if let q = session.currentQuestion, let sentence = q.sentence, let word = q.focusWord {
                VStack(alignment: .leading, spacing: 14) {
                    ConsoleLabel(text: "READ ALOUD / 跟读", color: Theme.ink400)
                    highlighted(sentence, word: word)
                        .font(.kid(26, weight: .semibold))
                        .lineSpacing(8)
                    Text(q.prompt ?? "").font(.kid(15)).foregroundStyle(Theme.ink600)
                    if session.helpUsed, let hint = q.hintText {
                        HStack(alignment: .top, spacing: 7) {
                            Ico(key: "info", size: 14)
                            Text(hint).font(.kid(13))
                        }
                        .foregroundStyle(Theme.amber)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.amberSoft))
                    }
                    Button {
                        session.toast("示范播放中（演示音频）。")
                    } label: {
                        HStack(spacing: 7) { Ico(key: "volume", size: 17); Text("听示范（演示音频）") }
                    }
                    .buttonStyle(KidButtonStyle(kind: .secondary, light: true))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.silverSoft))
            }

            VStack(spacing: 14) {
                if session.recordState == .pending {
                    VStack(spacing: 8) {
                        Ico(key: "clock", size: 28).foregroundStyle(Theme.ink400)
                        Text("已交给家长确认").font(.kid(19, weight: .bold))
                        Text("初评不确定，本题暂不计错，也不算掌握。你可以继续下一题。")
                            .font(.kid(14)).foregroundStyle(Theme.ink600)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    Button {
                        session.toggleRecording()
                    } label: {
                        Image(systemName: session.recordState == .recording ? "stop.fill" : "mic")
                            .font(.system(size: 34, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 104, height: 104)
                            .background(Circle().fill(Theme.hero))
                    }
                    .buttonStyle(.plain)
                    Text(session.recordState == .recording ? "正在录音（演示）" : "点一下开始录音")
                        .font(.kid(15))
                    Text("演示：不会调用麦克风").font(.kid(12)).foregroundStyle(Theme.ink400)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 30)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.paper))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.silver))
        }
    }

    // MARK: - Photo

    private var photoBody: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(Theme.ink950)
                RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.silverDeep)
                VStack {
                    HStack {
                        CornerMark(); Spacer(); CornerMark().rotationEffect(.degrees(90))
                    }
                    Spacer()
                    HStack {
                        CornerMark().rotationEffect(.degrees(-90)); Spacer(); CornerMark().rotationEffect(.degrees(180))
                    }
                }
                .padding(18)
                .foregroundStyle(Theme.focusDark)
                Text("演示相机 · 不调用摄像头")
                    .font(.kid(12)).foregroundStyle(Theme.onDarkMuted)
                    .padding(.top, 10)
                    .frame(maxHeight: .infinity, alignment: .top)
                WorksheetView()
                    .frame(width: 250)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 12) {
                ConsoleLabel(text: "PAPER ANSWER / 纸笔作答", color: Theme.ink400)
                Text(session.currentQuestion?.stem ?? "")
                    .font(.kid(24, weight: .bold))
                    .lineSpacing(4)
                Text("把作业纸放平，拍清楚圈选的位置。演示照片已合成，不会调用相机。")
                    .font(.kid(15)).foregroundStyle(Theme.ink600)
                if session.helpUsed, let hint = session.currentQuestion?.hintText {
                    HStack(alignment: .top, spacing: 7) {
                        Ico(key: "info", size: 14)
                        Text(hint).font(.kid(13))
                    }
                    .foregroundStyle(Theme.amber)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.amberSoft))
                }
                if session.photoState == .pending {
                    HStack(spacing: 7) {
                        Ico(key: "clock", size: 16)
                        Text("已交给家长确认 · 本题暂不计错")
                    }
                    .font(.kid(14, weight: .semibold))
                    .foregroundStyle(Theme.amber)
                    .padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func highlighted(_ sentence: String, word: String) -> Text {
        guard let range = sentence.range(of: word) else { return Text(sentence) }
        let before = String(sentence[sentence.startIndex..<range.lowerBound])
        let after = String(sentence[range.upperBound...])
        return Text(before)
            + Text(word).foregroundColor(Theme.amber).underline(true, color: Theme.amber)
            + Text(after)
    }

    // MARK: - Actions

    @ViewBuilder
    private var actionBar: some View {
        HStack(spacing: 10) {
            if showsHintButton {
                Button {
                    session.openHint()
                } label: {
                    HStack(spacing: 6) { Ico(key: "lifebuoy", size: 17); Text(session.helpUsed ? "提示已显示" : "看提示") }
                }
                .buttonStyle(KidButtonStyle(kind: .ghost, light: true))
            }
            Spacer()
            Text(session.actionHint).font(.kid(13)).foregroundStyle(Theme.ink500)
            primaryAction
        }
    }

    private var showsHintButton: Bool {
        switch session.phase {
        case .answer:
            return true
        case .hint:
            return false
        case .recording:
            return session.recordState != .pending
        case .photo:
            return session.photoState == .camera || session.photoState == .captured
        default:
            return false
        }
    }

    @ViewBuilder
    private var primaryAction: some View {
        switch session.phase {
        case .correct, .helped:
            Button {
                session.advance()
            } label: {
                HStack(spacing: 6) {
                    Text(app.qIndex + 1 < app.questions.count ? "继续下一题" : "查看今日收获")
                    Ico(key: "arrow-right", size: 16)
                }
            }
            .buttonStyle(KidButtonStyle(kind: .primary, light: true))
        case .reveal:
            nextButton
        case .recording:
            if session.recordState == .pending {
                nextButton
            } else {
                Button {
                    session.finishRecord()
                } label: {
                    Text("提交作答")
                }
                .buttonStyle(KidButtonStyle(kind: .primary, light: true))
                .disabled(session.recordState != .recorded)
                .opacity(session.recordState == .recorded ? 1 : 0.45)
            }
        case .wrong, .explain, .hint:
            EmptyView()
        case .answer:
            Button {
                session.submit()
            } label: {
                Text("提交答案")
            }
            .buttonStyle(KidButtonStyle(kind: .primary, light: true))
            .disabled(!session.canSubmit)
            .opacity(session.canSubmit ? 1 : 0.45)
        case .photo:
            if session.photoState == .pending {
                nextButton
            } else {
                Button {
                    session.submitPhoto()
                } label: {
                    Text(session.photoState == .captured ? "确认提交" : "拍摄")
                }
                .buttonStyle(KidButtonStyle(kind: .primary, light: true))
            }
        }
    }

    private var nextButton: some View {
        Button {
            session.advance()
        } label: {
            HStack(spacing: 6) {
                Text(app.qIndex + 1 < app.questions.count ? "继续下一题" : "查看今日收获")
                Ico(key: "arrow-right", size: 16)
            }
        }
        .buttonStyle(KidButtonStyle(kind: .primary, light: true))
    }
}

private struct CornerMark: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 22))
            path.addLine(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: 22, y: 0))
        }
        .stroke(style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        .frame(width: 22, height: 22)
    }
}
