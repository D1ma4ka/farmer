public enum StudyTopic: String, Codable, Hashable {
    case municipalPractice, regionalPractice, problems
    case implementation, complexity, sorting, binarySearch, prefixSums, twoPointers
    case structures, greedy, dynamicProgramming, numberTheory, combinatorics, bitmasks, strings
    case graphs, shortestPaths, trees, dsu, segmentTrees, geometry

    public var title: String {
        switch self {
        case .municipalPractice: return "Практика в муниципе"
        case .regionalPractice: return "Практика в регионе"
        case .problems: return "Задачки"
        case .implementation: return "Реализация и симуляция"
        case .complexity: return "Оценка сложности"
        case .sorting: return "Сортировки"
        case .binarySearch: return "Бинарный поиск"
        case .prefixSums: return "Префиксные суммы"
        case .twoPointers: return "Два указателя и скользящее окно"
        case .structures: return "Стек, очередь, куча и словари"
        case .greedy: return "Жадные алгоритмы"
        case .dynamicProgramming: return "Динамическое программирование"
        case .numberTheory: return "Теория чисел"
        case .combinatorics: return "Комбинаторика"
        case .bitmasks: return "Битовые маски"
        case .strings: return "Строковые алгоритмы"
        case .graphs: return "Графы: DFS и BFS"
        case .shortestPaths: return "Кратчайшие пути"
        case .trees: return "Деревья и LCA"
        case .dsu: return "Система непересекающихся множеств"
        case .segmentTrees: return "Дерево отрезков и Фенвик"
        case .geometry: return "Вычислительная геометрия"
        }
    }

    public enum Group: String, CaseIterable {
        case practice = "Практика"
        case basics = "Базовые темы"
        case algorithms = "Алгоритмы и математика"
        case graphs = "Графы и структуры данных"

        public var topics: [StudyTopic] {
            switch self {
            case .practice: return [.municipalPractice, .regionalPractice, .problems]
            case .basics: return [.implementation, .complexity, .sorting, .binarySearch, .prefixSums, .twoPointers, .structures]
            case .algorithms: return [.greedy, .dynamicProgramming, .numberTheory, .combinatorics, .bitmasks, .strings, .geometry]
            case .graphs: return [.graphs, .shortestPaths, .trees, .dsu, .segmentTrees]
            }
        }
    }
}
