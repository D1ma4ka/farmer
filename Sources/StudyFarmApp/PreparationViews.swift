#if os(macOS)
import SwiftUI
import StudyFarmCore

private let russian = Locale(identifier: "ru_RU")

private func prepDate(_ date: Date) -> String {
    date.formatted(.dateTime.day().month(.abbreviated).locale(russian))
}

struct OlympiadPlanView: View {
    @ObservedObject var model: PreparationModel
    @State private var editing = false
    @State private var week = Date()
    @State private var goalTitle = ""

    private var calendar: Calendar { .autoupdatingCurrent }
    private var goals: [Preparation.Goal] { model.data.goals(for: week, calendar: calendar) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("План до олимпиады").font(.title3.weight(.semibold))
                    Spacer()
                    Button(model.data.olympiad == nil ? "Указать дату" : "Изменить") { editing = true }
                }

                if let olympiad = model.data.olympiad {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(olympiad.name).fontWeight(.semibold)
                            Text(olympiad.date.formatted(.dateTime.day().month(.wide).year().locale(russian)))
                                .font(.caption).foregroundStyle(muted)
                        }
                        Spacer()
                        Text(countdown(olympiad)).foregroundStyle(gold).fontWeight(.semibold)
                    }
                    .padding(9)
                    .background(panel, in: RoundedRectangle(cornerRadius: 6))
                }

                HStack {
                    Button { shiftWeek(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Предыдущая неделя")
                    Text(weekLabel).font(.subheadline.weight(.medium))
                    Button { shiftWeek(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Следующая неделя")
                    Spacer()
                    Text("\(goals.filter(\.done).count) из \(goals.count)").foregroundStyle(muted).monospacedDigit()
                }

                HStack {
                    TextField("Новая цель на неделю", text: $goalTitle).onSubmit(addGoal)
                    Button("Добавить", action: addGoal).disabled(goalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                ForEach(goals) { goal in
                    HStack {
                        Toggle(goal.title, isOn: Binding(get: { goal.done }, set: { _ in
                            model.update { $0.toggleGoal(goal.id) }
                        }))
                        Spacer()
                        Button(role: .destructive) { model.update { $0.removeGoal(goal.id) } } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Удалить цель «\(goal.title)»")
                    }
                    .padding(7)
                    .background(panel, in: RoundedRectangle(cornerRadius: 5))
                }
            }
        }
        .sheet(isPresented: $editing) { OlympiadEditor(model: model) }
    }

    private func countdown(_ olympiad: Preparation.Olympiad) -> String {
        switch olympiad.daysLeft(from: .now, calendar: calendar) {
        case ..<0: return "Дата прошла"
        case 0: return "Сегодня"
        case let days: return "\(days) дн."
        }
    }

    private var weekLabel: String {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: week),
              let last = calendar.date(byAdding: .day, value: -1, to: interval.end) else { return "Неделя" }
        return "\(prepDate(interval.start)) – \(prepDate(last))"
    }

    private func shiftWeek(_ direction: Int) {
        if let updated = calendar.date(byAdding: .weekOfYear, value: direction, to: week) { week = updated }
    }

    private func addGoal() {
        guard !goalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if model.update({ $0.addGoal(goalTitle, for: week, calendar: calendar) }) { goalTitle = "" }
    }
}

@MainActor
private struct OlympiadEditor: View {
    @ObservedObject var model: PreparationModel
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var date: Date

    init(model: PreparationModel) {
        self.model = model
        _name = State(initialValue: model.data.olympiad?.name ?? "ВсОШ по информатике")
        _date = State(initialValue: model.data.olympiad?.date ?? .now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Дата олимпиады").font(.headline)
            TextField("Название или этап", text: $name)
            DatePicker("Дата", selection: $date, displayedComponents: .date)
            if let error = model.error { Text(error).font(.caption).foregroundStyle(.orange) }
            HStack {
                Button("Отмена") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Сохранить") {
                    let day = Calendar.autoupdatingCurrent.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
                    if model.update({ $0.setOlympiad(name: name, date: day) }) { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 350)
    }
}

struct ReviewQueueView: View {
    struct Editor: Identifiable {
        let id = UUID()
        let review: Preparation.Review?
    }

    @ObservedObject var model: PreparationModel
    let canStart: Bool
    let start: (StudyTopic?) -> Void
    @State private var editor: Editor?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Очередь на повторение").font(.title3.weight(.semibold))
                Spacer()
                Button { editor = Editor(review: nil) } label: {
                    Label("Добавить", systemImage: "plus")
                }
            }

            if model.data.reviews.isEmpty {
                Text("Добавьте задачу, к которой хотите вернуться.")
                    .foregroundStyle(muted)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 7) {
                        ForEach(model.data.reviews.sorted(by: { $0.dueOn < $1.dueOn })) { review in
                            row(review, now: .now, calendar: .autoupdatingCurrent)
                        }
                    }
                }
            }
        }
        .sheet(item: $editor) { ReviewEditor(model: model, review: $0.review) }
    }

    private func row(_ review: Preparation.Review, now: Date, calendar: Calendar) -> some View {
        let due = review.isDue(on: now, calendar: calendar)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(review.title).fontWeight(.semibold)
                Spacer()
                Text(due ? "Пора повторить" : prepDate(review.dueOn))
                    .font(.caption)
                    .foregroundStyle(due ? gold : muted)
            }
            if let topic = review.topic { Text(topic.title).font(.caption).foregroundStyle(muted) }
            HStack {
                Button("Заниматься") { start(review.topic) }
                    .disabled(!canStart)
                    .help(canStart ? "Открыть настройку занятия" : "Поставьте таймер на паузу или соберите урожай")
                Button("Повторил") { model.update { $0.repeatReview(review.id, on: now, calendar: calendar) } }
                Spacer()
                Menu {
                    Button("Изменить") { editor = Editor(review: review) }
                    Button("Удалить", role: .destructive) { model.update { $0.removeReview(review.id) } }
                } label: { Image(systemName: "ellipsis") }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Действия для задачи")
            }
        }
        .padding(8)
        .background(panel, in: RoundedRectangle(cornerRadius: 6))
    }
}

@MainActor
private struct ReviewEditor: View {
    @ObservedObject var model: PreparationModel
    @Environment(\.dismiss) private var dismiss
    let review: Preparation.Review?
    @State private var title: String
    @State private var topic: StudyTopic?
    @State private var dueOn: Date

    init(model: PreparationModel, review: Preparation.Review?) {
        self.model = model
        self.review = review
        _title = State(initialValue: review?.title ?? "")
        _topic = State(initialValue: review?.topic)
        _dueOn = State(initialValue: review?.dueOn ?? .now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(review == nil ? "Добавить задачу" : "Изменить задачу").font(.headline)
            TextField("Название или ссылка на задачу", text: $title)
            Picker("Тема", selection: $topic) {
                Text("Без темы").tag(nil as StudyTopic?)
                ForEach(StudyTopic.Group.allCases, id: \.self) { group in
                    Section(group.rawValue) {
                        ForEach(group.topics, id: \.self) { topic in Text(topic.title).tag(Optional(topic)) }
                    }
                }
            }
            DatePicker("Когда повторить", selection: $dueOn, displayedComponents: .date)
            if let error = model.error { Text(error).font(.caption).foregroundStyle(.orange) }
            HStack {
                Button("Отмена") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Сохранить") {
                    if model.update({ $0.saveReview(id: review?.id, title: title, topic: topic, dueOn: dueOn) }) { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 365)
    }
}
#endif
