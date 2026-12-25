import Foundation

struct DhikrStep: Codable, Hashable {
    var text: String
    var target: Int?
}

struct Dhikr: Codable, Hashable, Identifiable {
    var id: String
    var title: String
    var steps: [DhikrStep]
    /// How the recogniser wrote this phrase when the user said it. Improves counting for her voice.
    var voiceVariants: [String] = []

    var isSequence: Bool { steps.count > 1 }

    var stages: [CountingStage] {
        steps.map { step in
            let texts = isSequence ? [step.text] : [step.text] + voiceVariants
            return CountingStage(patterns: texts.map(ArabicText.compact).filter { !$0.isEmpty }, target: step.target)
        }
    }

    static func single(_ id: String, _ text: String, target: Int? = nil) -> Dhikr {
        Dhikr(id: id, title: text, steps: [DhikrStep(text: text, target: target)])
    }

    static let zahra = Dhikr(id: "zahra", title: "تسبيحة الزهراء", steps: [
        DhikrStep(text: "الله أكبر", target: 34),
        DhikrStep(text: "الحمد لله", target: 33),
        DhikrStep(text: "سبحان الله", target: 33)
    ])

    static let suggestions: [Dhikr] = [
        .single("salawat", "اللهم صلِّ على محمد وآل محمد"),
        .single("subhan", "سبحان الله"),
        .single("hamd", "الحمد لله"),
        .single("akbar", "الله أكبر"),
        .zahra,
        .single("tahlil", "لا إله إلا الله"),
        .single("istighfar", "أستغفر الله ربي وأتوب إليه"),
        .single("hawqala", "لا حول ولا قوة إلا بالله")
    ]

    static let starterCustom: [Dhikr] = [
        .single("ghuyub", "يا علام الغيوب فلا يفوت شيء من علمه ولا يؤوده حفظه")
    ]
}
