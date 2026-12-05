import Foundation

public enum Encouragement {
    public static let phrases = [
        "D1ma4ka, у тебя все получится!",
        "D1ma4ka, начни с одной задачи. Дальше будет легче.",
        "Даже пять минут сегодня помогают тебе расти.",
        "У сложной задачи может быть простой первый шаг.",
        "D1ma4ka, твоё любопытство уже ведёт тебя вперёд.",
        "Черновик может быть грязным. Главное, что мысль появилась.",
        "Ты можешь дать себе время подумать.",
        "Попробуй ещё один подход. Иногда этого достаточно.",
        "Одна разобранная ошибка стоит целой страницы ответов.",
        "D1ma4ka, постепенно у тебя получается всё больше.",
        "Сначала пойми условие. Решение может подождать.",
        "Ты уже сделал важное дело: выкроил время на учёбу.",
        "Если застрял, попробуй объяснить задачу своими словами.",
        "Маленькая задача сегодня пригодится на большом туре.",
        "На ферме тоже растут понемногу. Дай себе время.",
        "D1ma4ka, я верю в твою следующую попытку.",
        "Сделай паузу, если устал. Отдых помогает думать.",
        "Вернуться к трудной теме — уже победа.",
        "Хороший вопрос часто важнее быстрого ответа.",
        "Вчерашняя практика помогает тебе сегодня.",
        "D1ma4ka, не торопись. У тебя есть свой темп.",
        "Начни с примера, который можешь решить вручную.",
        "Любая задача становится знакомее после первой попытки.",
        "Можно взяться за самое понятное, а потом вернуться к сложному.",
        "D1ma4ka, здорово, что ты снова здесь.",
        "Ты учишься замечать то, что раньше пропускал.",
        "Закрепи одну идею за занятие. Этого уже достаточно.",
        "Если сегодня трудно, можно сделать один маленький шаг.",
        "Каждое занятие оставляет что-то полезное.",
        "Порадуйся тому, что уже понял. Это твоя работа.",
        "D1ma4ka, твоя настойчивость помогает тебе расти.",
        "Даже на непростом туре можно начать со знакомого."
    ]

    public static func dailyIndex(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Int {
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        return (days % phrases.count + phrases.count) % phrases.count
    }

    public static func daily(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        phrases[dailyIndex(at: date, calendar: calendar)]
    }
}

public enum Achievement: String, CaseIterable {
    case start, hour, tenHours, firstHarvest, fiveHarvests, allCrops, threeDays, sevenDays

    public var title: String {
        switch self {
        case .start: return "Первые всходы"
        case .hour: return "Час внимания"
        case .tenHours: return "Глубокие корни"
        case .firstHarvest: return "Первый урожай"
        case .fiveHarvests: return "Полная корзина"
        case .allCrops: return "Богатый огород"
        case .threeDays: return "Три дня подряд"
        case .sevenDays: return "Неделя заботы"
        }
    }

    public var requirement: String {
        switch self {
        case .start: return "Заниматься одну минуту"
        case .hour: return "Набрать один час занятий"
        case .tenHours: return "Набрать десять часов занятий"
        case .firstHarvest: return "Собрать один урожай"
        case .fiveHarvests: return "Собрать пять урожаев"
        case .allCrops: return "Собрать все восемь культур"
        case .threeDays: return "Заниматься три дня подряд"
        case .sevenDays: return "Заниматься семь дней подряд"
        }
    }

    public var symbol: String {
        switch self {
        case .start: return "leaf"
        case .hour: return "clock"
        case .tenHours: return "tree"
        case .firstHarvest: return "basket"
        case .fiveHarvests: return "basket.fill"
        case .allCrops: return "square.grid.2x2.fill"
        case .threeDays: return "flame"
        case .sevenDays: return "star.fill"
        }
    }
}

public struct AchievementProgress {
    private let seconds: TimeInterval
    private let harvests: Int
    private let distinctCrops: Int
    private let days: Int

    public init(farm: Farm, calendar: Calendar = .autoupdatingCurrent) {
        let counts = Crop.allCases.map { farm.plant($0).harvested }
        seconds = farm.total
        harvests = counts.reduce(0, +)
        distinctCrops = counts.filter { $0 > 0 }.count
        days = farm.longestStreak(calendar: calendar)
    }

    public func fraction(_ achievement: Achievement) -> Double {
        switch achievement {
        case .start: return min(1, seconds / 60)
        case .hour: return min(1, seconds / 3600)
        case .tenHours: return min(1, seconds / 36_000)
        case .firstHarvest: return min(1, Double(harvests))
        case .fiveHarvests: return min(1, Double(harvests) / 5)
        case .allCrops: return Double(distinctCrops) / Double(Crop.allCases.count)
        case .threeDays: return min(1, Double(days) / 3)
        case .sevenDays: return min(1, Double(days) / 7)
        }
    }

    public func unlocked(_ achievement: Achievement) -> Bool { fraction(achievement) >= 1 }
}
