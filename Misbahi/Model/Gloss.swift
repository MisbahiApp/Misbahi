import Foundation

/// How an Arabic dhikr is pronounced and what it means, for people using the app in English.
struct Gloss {
    let sound: String
    let meaning: String

    static func of(_ text: String) -> Gloss? {
        guard LanguageStore.shared.isEnglish else { return nil }
        return all[ArabicText.normalize(text)]
    }

    private static let all: [String: Gloss] = {
        var result: [String: Gloss] = [:]
        func add(_ text: String, _ sound: String, _ meaning: String) {
            result[ArabicText.normalize(text)] = Gloss(sound: sound, meaning: meaning)
        }
        for name in DailyContent.shared.names { add(name.call, name.callEn, name.meaningEn) }
        add("اللهم صلِّ على محمد وآل محمد", "Allahumma salli ala Muhammad wa Aali Muhammad", "O Allah, send blessings upon Muhammad and the family of Muhammad")
        add("سبحان الله", "Subhan Allah", "Glory be to Allah")
        add("الحمد لله", "Alhamdulillah", "All praise is for Allah")
        add("الله أكبر", "Allahu Akbar", "Allah is the Greatest")
        add("لا إله إلا الله", "La ilaha illa Allah", "There is no god but Allah")
        add("أستغفر الله ربي وأتوب إليه", "Astaghfirullaha rabbi wa atubu ilayh", "I ask Allah, my Lord, for forgiveness and turn to Him")
        add("لا حول ولا قوة إلا بالله", "La hawla wa la quwwata illa billah", "There is no power and no strength except through Allah")
        add("يا علام الغيوب فلا يفوت شيء من علمه ولا يؤوده حفظه", "Ya Allam al-ghuyub, fala yafutu shay'un min ilmih, wa la ya'uduhu hifzuh",
            "O Knower of the unseen, nothing escapes His knowledge, and guarding it does not burden Him")
        return result
    }()
}

extension Dhikr {
    var displayTitle: String { id == Dhikr.zahra.id ? L(title, "Tasbih al-Zahra") : title }
}
