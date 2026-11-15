import SwiftUI

enum Subject: String, CaseIterable, Identifiable {
    case math, chinese, english, science

    var id: String { rawValue }
    var name: String {
        switch self {
        case .math: "数学"
        case .chinese: "语文"
        case .english: "英语"
        case .science: "科学"
        }
    }
    var icon: String {
        switch self {
        case .math: "calc"
        case .chinese: "book"
        case .english: "globe"
        case .science: "flask"
        }
    }
}

struct HeroForm: Identifiable {
    let id = UUID()
    var minLevel: Int
    var formName: String? = nil
    var image: String
    var bust: String
}

struct Hero: Identifiable {
    var id: String
    var name: String
    var trait: String
    var sideImage: String
    var bustImage: String
    var move: String
    var moveEn: String
    var forms: [HeroForm] = []

    func form(for level: Int) -> HeroForm? {
        forms.filter { level >= $0.minLevel }.max { $0.minLevel < $1.minLevel }
    }
    func formName(for level: Int) -> String? {
        form(for: level).flatMap { $0.minLevel == 1 ? nil : $0.formName }
    }
    func side(for level: Int) -> String {
        forms.filter { level >= $0.minLevel }.last.map(\.image) ?? sideImage
    }
    func bust(for level: Int) -> String {
        forms.filter { level >= $0.minLevel }.last.map(\.bust) ?? bustImage
    }
}

struct Monster: Identifiable {
    var id: String
    var name: String
    var title: String
    var image: String
}

enum DemoArt {
    static let heroes: [Hero] = [
        Hero(
            id: "zero", name: "赛罗", trait: "光之继承 · 爆发",
            sideImage: "zero-side", bustImage: "zero-bust",
            move: "赛罗集束射线", moveEn: "WIDE ZERO SHOT",
            forms: [
                HeroForm(minLevel: 1, image: "zero-side", bust: "zero-bust"),
                HeroForm(minLevel: 7, formName: "无限", image: "zero-beyond", bust: "zero-beyond-bust")
            ]
        ),
        Hero(
            id: "mebius", name: "梦比优斯", trait: "勇者 · 火焰",
            sideImage: "mebius-side", bustImage: "mebius-bust",
            move: "梦比姆射线", moveEn: "MEBIUM BEAM"
        ),
        Hero(
            id: "seven", name: "赛文", trait: "刃战 · 精准",
            sideImage: "seven-side", bustImage: "seven-bust",
            move: "集束射线", moveEn: "EMERIUM BEAM"
        )
    ]

    static let monsters: [Monster] = [
        Monster(id: "redking", name: "雷德王", title: "骷髅怪兽", image: "redking-classic"),
        Monster(id: "bemstar", name: "贝蒙斯坦", title: "宇宙大怪兽", image: "bemstar-classic"),
        Monster(id: "antlar", name: "安东拉", title: "磁力怪兽", image: "antlar-classic"),
        Monster(id: "zetton", name: "杰顿", title: "宇宙恐龙", image: "zetton-classic"),
        Monster(id: "belial", name: "贝利亚", title: "邪恶奥特曼", image: "belial-classic")
    ]

    static func hero(_ id: String) -> Hero {
        heroes.first { $0.id == id } ?? heroes[0]
    }
    static func monster(_ id: String) -> Monster {
        monsters.first { $0.id == id } ?? monsters[2]
    }

    static func stage(for level: Int) -> (stage: Int, monster: Monster) {
        switch level {
        case ..<3: (1, monster("redking"))
        case 3..<5: (2, monster("bemstar"))
        case 5..<7: (3, monster("antlar"))
        case 7..<9: (4, monster("zetton"))
        default: (5, monster("belial"))
        }
    }
}

struct LearningProfile: Identifiable {
    var id: String
    var name: String
    var grade: String
    var heroId: String?
    var level: Int
    var exp: Int
    var expMax: Int
    var units: [Subject: Bool]
    var monsterHp: Int = 100
}

enum QuestionKind {
    case choice, record, photo
}

struct AnswerOption: Identifiable {
    var id: String
    var label: String
    var shape: IsoShape? = nil
}

enum IsoShape {
    case row, lShape, tee, square
}

struct Question: Identifiable {
    var id: String
    var subject: Subject
    var kind: QuestionKind
    var stem: String
    var passage: String? = nil
    var sentence: String? = nil
    var focusWord: String? = nil
    var prompt: String? = nil
    var hintText: String? = nil
    var support: String = "演示题 · 非教材原文"
    var art: String? = nil
    var options: [AnswerOption] = []
    var correct: String = ""
    var hint: [String] = []
    var explain: [String] = []
    var review: String = ""
    var attack: Int = 0
    var reward: Int = 0
}

struct PendingItem: Identifiable {
    enum Kind { case audio, photo }
    var id: String
    var subject: String
    var kind: Kind
    var title: String
}

struct ReviewItem: Identifiable {
    var id = UUID()
    var title: String
    var sub: String
    var icon: String
}

enum UnitCatalog {
    static let units: [String: [Subject: String]] = [
        "p3": [
            .math: "第一单元 · 观察物体",
            .chinese: "第一单元 · 第 1–3 课",
            .english: "第一单元 · Making friends",
            .science: "第一单元 · 有趣的磁铁"
        ],
        "p4": [
            .math: "第一单元 · 万以上数的认识",
            .chinese: "第一单元 · 第 1–3 课",
            .english: "第一单元 · Helping at home",
            .science: "第一单元 · 动植物的繁殖"
        ]
    ]

    static func unit(_ childId: String, _ subject: Subject) -> String {
        units[childId]?[subject] ?? ""
    }
}

enum DemoQuestions {
    static let p3: [Question] = [
        Question(
            id: "p3-math-1", subject: .math, kind: .choice,
            stem: "从正面观察这个物体，看到的形状是哪一个？",
            art: "iso",
            options: [
                AnswerOption(id: "a", label: "三个正方形横排", shape: .row),
                AnswerOption(id: "b", label: "上一下二的 L 形", shape: .lShape),
                AnswerOption(id: "c", label: "倒 T 形", shape: .tee),
                AnswerOption(id: "d", label: "四格方形", shape: .square)
            ],
            correct: "b",
            hint: ["先从正前方平视，数一数物体有几层。", "下面一排有 2 个正方体，左上还有 1 个。"],
            explain: ["把物体分成上下两层看。", "下面一层有 2 个正方体，上面一层只有左边 1 个。", "从正面看，轮廓就是“上一下二”的 L 形。"],
            review: "观察物体 · 正面视图",
            attack: 18, reward: 14
        ),
        Question(
            id: "p3-chinese-1", subject: .chinese, kind: .choice,
            stem: "这句话主要描写的是什么？",
            passage: "清晨的风吹过操场，国旗轻轻摆动。",
            options: [
                AnswerOption(id: "a", label: "清晨校园的场景"),
                AnswerOption(id: "b", label: "人物的心情"),
                AnswerOption(id: "c", label: "操场上的声音"),
                AnswerOption(id: "d", label: "国旗的颜色")
            ],
            correct: "a",
            hint: ["先找出句子里写了哪些事物。", "“风、操场、国旗”放在一起，更像一幅画面还是一段心情？"],
            explain: ["句子写了风、操场和国旗，都是可以直接看到或感到的事物。", "这些事物组合成一幅清晨校园的画面。", "句子里没有写人物心情、具体声音或颜色词，所以主要描写场景。"],
            review: "短文阅读 · 提取主要信息",
            attack: 16, reward: 12
        ),
        Question(
            id: "en-1", subject: .english, kind: .record,
            stem: "跟读这句话，重点读清楚 meet 的尾音。",
            sentence: "Hello! My name is Xiaoxing. Nice to meet you.",
            focusWord: "meet",
            prompt: "跟读这句话，重点读清楚 meet 的尾音。",
            hintText: "先听一遍示范，注意 meet 结尾的 /t/ 要轻轻收住，不要吞掉。",
            review: "英语 · meet 的尾音",
            reward: 15
        ),
        Question(
            id: "sc-1", subject: .science, kind: .photo,
            stem: "把能被磁铁吸引的物体圈出来，拍照上传。",
            hintText: "磁铁能吸引铁、钴、镍。铜钥匙和塑料尺不会被吸住。",
            support: "纸笔作答 · 演示合成照片",
            review: "科学 · 磁铁吸引",
            reward: 15
        )
    ]

    static let p4: [Question] = [
        Question(
            id: "p4-math-1", subject: .math, kind: .choice,
            stem: "下面哪个数读作“三千零五十万零六”？",
            options: [
                AnswerOption(id: "a", label: "30500006"),
                AnswerOption(id: "b", label: "30500060"),
                AnswerOption(id: "c", label: "30050006"),
                AnswerOption(id: "d", label: "3050006")
            ],
            correct: "a",
            hint: ["从右往左，每四位分一级。", "先写出万级，再写出个级；个级不够四位要补零。"],
            explain: ["30500006 分级后是 3050 | 0006。", "万级 3050 读作“三千零五十万”。", "个级是 0006，前面的零要读一个“零”，末尾的零不读，所以读作“三千零五十万零六”。"],
            review: "万以上数的读法",
            attack: 18, reward: 14
        ),
        Question(
            id: "p4-chinese-1", subject: .chinese, kind: .choice,
            stem: "这句话主要写的是什么？",
            passage: "下课铃响了，同学们把书本放进书包，快步走向操场。",
            options: [
                AnswerOption(id: "a", label: "下课后的场景"),
                AnswerOption(id: "b", label: "人物的外貌"),
                AnswerOption(id: "c", label: "读书的声音"),
                AnswerOption(id: "d", label: "人物的心情")
            ],
            correct: "a",
            hint: ["先找出句子里的动作和地点。", "“放进书包、走向操场”连起来，是在写一个过程还是一张面孔？"],
            explain: ["句子写了铃响、收书、走向操场几个连续动作。", "这些动作组成下课后的校园画面。", "没有描写外貌、声音或心情，所以主要写场景。"],
            review: "短文阅读 · 提取主要信息",
            attack: 16, reward: 12
        ),
        Question(
            id: "en-4", subject: .english, kind: .record,
            stem: "跟读这句话，重点读清楚 dishes 的尾音。",
            sentence: "I help my mum wash the dishes.",
            focusWord: "dishes",
            prompt: "跟读这句话，重点读清楚 dishes 的尾音。",
            hintText: "先听示范，注意 dishes 结尾的 /ɪz/，不要读成 /s/。",
            review: "英语 · dishes 的尾音",
            reward: 15
        ),
        Question(
            id: "p4-science-1", subject: .science, kind: .choice,
            stem: "下面哪种方式属于植物的营养繁殖？",
            options: [
                AnswerOption(id: "a", label: "用种子播种"),
                AnswerOption(id: "b", label: "用茎扦插"),
                AnswerOption(id: "c", label: "用花瓣装饰"),
                AnswerOption(id: "d", label: "用果实榨汁")
            ],
            correct: "b",
            hint: ["营养繁殖用的是植物的根、茎或叶。", "种子繁殖属于有性繁殖，先排除。"],
            explain: ["用茎扦插长成新植株，利用的是植物的营养器官。", "用种子播种需要经过开花、传粉、受精，属于有性繁殖。", "所以“用茎扦插”属于营养繁殖。"],
            review: "动植物的繁殖 · 营养繁殖",
            attack: 16, reward: 12
        )
    ]

    static func questions(for childId: String) -> [Question] {
        childId == "p4" ? p4 : p3
    }
}
