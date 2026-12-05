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
    case start, halfHour, hour, threeHours, tenHours, twentyFiveHours, fiftyHours
    case firstHarvest, fiveHarvests, twentyHarvests, fourCrops, allCrops
    case firstWheat, firstCorn, firstWatermelon, goldenPumpkin
    case threeDays, sevenDays, fourteenDays, thirtyDays
    case firstTopic, fiveTopics, municipalHour, regionalHour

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
        case .halfHour: return "Первый подход"
        case .threeHours: return "Три часа практики"
        case .twentyFiveHours: return "Долгий сезон"
        case .fiftyHours: return "Большой сезон"
        case .twentyHarvests: return "Щедрая ферма"
        case .fourCrops: return "Четыре грядки"
        case .firstWheat: return "Первый сноп"
        case .firstCorn: return "Полный початок"
        case .firstWatermelon: return "Летний урожай"
        case .goldenPumpkin: return "Золото с грядки"
        case .fourteenDays: return "Две недели подряд"
        case .thirtyDays: return "Тридцать дней подряд"
        case .firstTopic: return "Занятие с темой"
        case .fiveTopics: return "Пять тем"
        case .municipalHour: return "Муниципальная практика"
        case .regionalHour: return "Региональная практика"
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
        case .halfHour: return "Набрать полчаса занятий"
        case .threeHours: return "Набрать три часа занятий"
        case .twentyFiveHours: return "Набрать 25 часов занятий"
        case .fiftyHours: return "Набрать 50 часов занятий"
        case .twentyHarvests: return "Собрать 20 урожаев"
        case .fourCrops: return "Собрать четыре разные культуры"
        case .firstWheat: return "Собрать пшеницу"
        case .firstCorn: return "Собрать кукурузу"
        case .firstWatermelon: return "Собрать арбуз"
        case .goldenPumpkin: return "Собрать золотую тыкву"
        case .fourteenDays: return "Заниматься 14 дней подряд"
        case .thirtyDays: return "Заниматься 30 дней подряд"
        case .firstTopic: return "Потратить минуту на любую тему"
        case .fiveTopics: return "Потратить хотя бы минуту на каждую из пяти тем"
        case .municipalHour: return "Час практики в муниципе"
        case .regionalHour: return "Час практики в регионе"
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
        case .halfHour: return "timer"
        case .threeHours: return "clock"
        case .twentyFiveHours: return "calendar"
        case .fiftyHours: return "sun.max"
        case .twentyHarvests: return "basket.fill"
        case .fourCrops: return "square.grid.2x2"
        case .firstWheat: return "leaf"
        case .firstCorn: return "leaf"
        case .firstWatermelon: return "sun.max"
        case .goldenPumpkin: return "sparkles"
        case .fourteenDays: return "flame"
        case .thirtyDays: return "star.fill"
        case .firstTopic: return "tag"
        case .fiveTopics: return "books.vertical"
        case .municipalHour: return "flag"
        case .regionalHour: return "flag.fill"
        }
    }
}

public struct AchievementProgress {
    private let seconds: TimeInterval
    private let harvests: Int
    private let harvestedCrops: Set<Crop>
    private var distinctCrops: Int { harvestedCrops.count }
    private let timeByTopic: [StudyTopic: TimeInterval]
    private let days: Int

    public init(farm: Farm, calendar: Calendar = .autoupdatingCurrent) {
        let harvested = Crop.allCases.filter { farm.plant($0).harvested > 0 }
        seconds = farm.total
        harvests = harvested.reduce(0) { $0 + farm.plant($1).harvested }
        harvestedCrops = Set(harvested)
        timeByTopic = farm.timeByTopic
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
        case .halfHour: return min(1, seconds / 1800)
        case .threeHours: return min(1, seconds / 10_800)
        case .twentyFiveHours: return min(1, seconds / 90_000)
        case .fiftyHours: return min(1, seconds / 180_000)
        case .twentyHarvests: return min(1, Double(harvests) / 20)
        case .fourCrops: return min(1, Double(distinctCrops) / 4)
        case .firstWheat: return harvestedCrops.contains(.wheat) ? 1 : 0
        case .firstCorn: return harvestedCrops.contains(.corn) ? 1 : 0
        case .firstWatermelon: return harvestedCrops.contains(.watermelon) ? 1 : 0
        case .goldenPumpkin: return harvestedCrops.contains(.pumpkin) ? 1 : 0
        case .fourteenDays: return min(1, Double(days) / 14)
        case .thirtyDays: return min(1, Double(days) / 30)
        case .firstTopic: return min(1, timeByTopic.values.reduce(0, +) / 60)
        case .fiveTopics: return min(1, Double(timeByTopic.values.filter { $0 >= 60 }.count) / 5)
        case .municipalHour: return min(1, timeByTopic[.municipalPractice, default: 0] / 3600)
        case .regionalHour: return min(1, timeByTopic[.regionalPractice, default: 0] / 3600)
        }
    }

    public func unlocked(_ achievement: Achievement) -> Bool { fraction(achievement) >= 1 }
}
