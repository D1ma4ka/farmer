#if os(macOS)
import Combine
import Foundation
import StudyFarmCore

@MainActor
final class PreparationModel: ObservableObject {
    @Published private(set) var data = Preparation()
    @Published private(set) var error: String?
    private let file: URL
    private var loaded = false

    init(profile: URL) {
        file = profile.appendingPathComponent("preparation.json")
        load()
    }

    private func load() {
        do {
            data = try JSONDecoder().decode(Preparation.self, from: Data(contentsOf: file))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            data = Preparation()
        } catch {
            self.error = "Не удалось открыть план и очередь. Проверьте файл preparation.json."
            return
        }
        loaded = true
        error = nil
    }

    @discardableResult
    func update(_ change: (inout Preparation) -> Void) -> Bool {
        if !loaded { load() }
        guard loaded else { return false }
        var updated = data
        change(&updated)
        do {
            try JSONEncoder().encode(updated).write(to: file, options: .atomic)
            data = updated
            error = nil
            return true
        } catch {
            self.error = "Сохранить изменения не удалось. Попробуйте ещё раз."
            return false
        }
    }
}
#endif
