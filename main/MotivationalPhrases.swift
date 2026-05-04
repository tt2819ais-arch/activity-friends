// MotivationalPhrases.swift
// 15+ motivational phrases bucketed by step count.

import Foundation

enum MotivationalPhrases {
    // Russian phrases (per spec).
    private static let veryHigh_ru = [
        "Легенда!",
        "Ты прошёл марафон?",
        "Ноги, не подведите!",
        "Олимпиада зовёт.",
        "Покажешь, как ты это делаешь?"
    ]
    private static let high_ru = [
        "Ого, ты решил похудеть?",
        "Ты — машина!",
        "Лидер шагомерного забега",
        "Продолжай в том же духе!",
        "Респект!",
        "Иди-иди, не останавливайся."
    ]
    private static let mid_ru = [
        "Хороший темп!",
        "Ещё немного — и супер-результат",
        "Так держать.",
        "Ты ближе к цели, чем думаешь.",
        "Норм день."
    ]
    private static let low_ru = [
        "Отдыхать тоже полезно!",
        "Маленькими шагами к большой цели",
        "Можно и полежать… но лучше прогуляться",
        "Завтра — новый день.",
        "Ну хоть до холодильника дошёл — уже плюс."
    ]

    private static let veryHigh_en = [
        "Legend!",
        "Did you run a marathon?",
        "Olympics are calling.",
        "Teach me your ways.",
        "Unstoppable."
    ]
    private static let high_en = [
        "Whoa, going for a six-pack?",
        "You're a machine!",
        "Leader of the step race",
        "Keep it up!",
        "Respect.",
        "Don't stop now."
    ]
    private static let mid_en = [
        "Good pace!",
        "A little more — great result.",
        "Keep going.",
        "Closer to the goal than you think.",
        "Solid day."
    ]
    private static let low_en = [
        "Resting is healthy too!",
        "Small steps, big goals.",
        "You could lie down… or take a walk.",
        "Tomorrow is a new day.",
        "At least you made it to the fridge — counts."
    ]

    static func phrase(forSteps steps: Int, language: AppLanguage) -> String {
        let bucket: [String]
        switch language {
        case .ru:
            if steps > 15000 { bucket = veryHigh_ru }
            else if steps > 8000 { bucket = high_ru }
            else if steps >= 3000 { bucket = mid_ru }
            else { bucket = low_ru }
        case .en:
            if steps > 15000 { bucket = veryHigh_en }
            else if steps > 8000 { bucket = high_en }
            else if steps >= 3000 { bucket = mid_en }
            else { bucket = low_en }
        }
        return bucket.randomElement() ?? bucket.first ?? ""
    }
}
