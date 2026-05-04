// Localization.swift
// Custom in-app localization that does NOT require app restart.
// We bundle ru/en strings in code so the runtime can switch language live.

import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case ru
    case en
    var id: String { rawValue }

    var flag: String {
        switch self {
        case .ru: return "🇷🇺"
        case .en: return "🇬🇧"
        }
    }

    var displayName: String {
        switch self {
        case .ru: return "Русский"
        case .en: return "English"
        }
    }
}

final class L10nStore: ObservableObject {
    static let shared = L10nStore()

    @Published var language: AppLanguage = {
        if let raw = SharedStorage.getString(.appLanguage), let l = AppLanguage(rawValue: raw) {
            return l
        }
        // Default per spec: Russian.
        return .ru
    }()

    func set(_ lang: AppLanguage) {
        language = lang
        SharedStorage.setString(lang.rawValue, for: .appLanguage)
    }
}

enum L10n {
    static func string(_ key: String) -> String {
        let lang = L10nStore.shared.language
        return strings[lang]?[key] ?? strings[.en]?[key] ?? key
    }

    static func string(_ key: String, _ args: CVarArg...) -> String {
        let fmt = string(key)
        return String(format: fmt, arguments: args)
    }

    // Bundled translations.
    static let strings: [AppLanguage: [String: String]] = [
        .ru: ru,
        .en: en
    ]

    private static let ru: [String: String] = [
        // App
        "app.name": "Activity Friends",
        "common.done": "Готово",
        "common.cancel": "Отмена",
        "common.save": "Сохранить",
        "common.delete": "Удалить",
        "common.add": "Добавить",
        "common.confirm": "Подтвердить",
        "common.next": "Дальше",
        "common.back": "Назад",
        "common.search": "Поиск",
        "common.error": "Ошибка",
        "common.ok": "OK",
        "common.yes": "Да",
        "common.no": "Нет",
        "common.loading": "Загрузка…",
        "common.offline": "Нет соединения",

        // Onboarding
        "onb.title": "Виджет «Activity Friends»",
        "onb.step1.title": "Зажми пустое место",
        "onb.step1.body": "Нажми и удерживай пустое место на главном экране телефона.",
        "onb.step2.title": "Нажми «+»",
        "onb.step2.body": "В левом верхнем углу появится плюсик — нажми на него.",
        "onb.step3.title": "Найди наш виджет",
        "onb.step3.body": "В поиске виджетов набери «Activity Friends».",
        "onb.step4.title": "Добавь виджет",
        "onb.step4.body": "Выбери размер (средний или большой) и нажми «Добавить виджет».",

        // Auth
        "auth.signin": "Вход",
        "auth.signup": "Регистрация",
        "auth.subtitle.signin": "С возвращением. Проверь, чем заняты друзья.",
        "auth.subtitle.signup": "Заведём аккаунт за пару секунд.",
        "auth.username": "Username",
        "auth.username.hint": "Латиница и цифры, 3–20 символов",
        "auth.displayName": "Отображаемое имя",
        "auth.password": "Пароль",
        "auth.password.hint": "Минимум 6 символов",
        "auth.signin.action": "Войти",
        "auth.signup.action": "Создать аккаунт",
        "auth.toggleToSignup": "Нет аккаунта? Создать",
        "auth.toggleToSignin": "Есть аккаунт? Войти",
        "auth.toggleToSignup.lead": "Ещё нет аккаунта?",
        "auth.toggleToSignup.action": "Создать",
        "auth.toggleToSignin.lead": "Уже есть аккаунт?",
        "auth.toggleToSignin.action": "Войти",
        "auth.error.usernameTaken": "Username уже занят",
        "auth.error.invalid": "Неверные данные",
        "auth.error.requiredFields": "Заполни все поля",
        "auth.error.usernameFormat": "Username: 3–20 символов, латиница и цифры",
        "auth.error.passwordShort": "Пароль слишком короткий",
        "auth.error.displayNameLong": "Имя слишком длинное (макс 30)",

        // Home
        "home.greeting": "Привет, %@",
        "home.greeting.line": "Привет 👋",
        "home.dailyGoal": "к дневной цели",
        "home.steps": "Шаги сегодня",
        "home.streak": "Серия: %d дн",
        "home.steps.unavailable": "Шаги недоступны",
        "home.activity.current": "Сейчас:",
        "home.pickActivity": "Что ты делаешь?",
        "home.mood": "Настроение",
        "home.section.today": "Сегодня",
        "home.section.howAreYou": "Как ты?",
        "home.section.go": "Перейти",
        "home.section.activities": "Действия",
        "home.activities.add": "Добавить",
        "home.btn.friends": "Друзья",
        "home.btn.map": "Карта",
        "home.btn.settings": "Настройки",
        "home.btn.requests": "Заявки",
        "home.btn.addCustomActivity": "Добавить своё действие",
        "home.customActivity.title": "Своё действие",
        "home.customActivity.emoji": "Эмодзи",
        "home.customActivity.name": "Название",

        // Activities
        "activity.sleep": "Сплю",
        "activity.walking": "Гуляю",
        "activity.toilet": "В туалете",
        "activity.home": "Дома",
        "activity.work": "На работе",
        "activity.study": "На учёбе",
        "activity.gym": "Спортзал",
        "activity.cinema": "Кино",
        "activity.eating": "Ем",
        "activity.commute": "В пути",

        // Moods
        "mood.happy": "Радуюсь",
        "mood.neutral": "Норм",
        "mood.sad": "Грустно",
        "mood.love": "Влюблён",
        "mood.tired": "Устал",
        "mood.angry": "Бесит",
        "mood.fire": "В огне",

        // Friends
        "friends.title": "Друзья",
        "friends.empty": "Пока тут пусто. Найди друзей по username.",
        "friends.search": "Найти друга",
        "friends.search.field": "Username друга",
        "friends.search.action": "Найти",
        "friends.search.go": "Поискать",
        "friends.search.result": "Результат",
        "friends.thatsYou": "Это ты",
        "friends.add": "Добавить",
        "friends.requested": "Заявка отправлена",
        "friends.alreadyFriends": "Уже друзья",
        "friends.notFound": "Никого не нашли",
        "friends.unfriend": "Удалить из друзей",
        "friends.unfriend.confirm": "Удалить этого друга?",
        "friends.followOnWidget": "Следить на виджете",
        "friends.followingOnWidget": "Уже на твоём виджете",
        "friends.lastSeen": "Последняя активность: %@",
        "friends.history": "История за день",
        "friends.weekChart": "Шаги за неделю",
        "friends.reactions": "Реакции",

        // Requests
        "requests.title": "Заявки",
        "requests.incoming": "Входящие",
        "requests.outgoing": "Исходящие",
        "requests.accept": "Принять",
        "requests.decline": "Отклонить",
        "requests.cancel": "Отменить",
        "requests.empty.incoming": "Никто не хочет с тобой дружить (пока).",
        "requests.empty.outgoing": "Ты никому не отправлял заявок.",

        // Map
        "map.title": "Карта друзей",
        "map.filter.walking": "Только гуляющие",
        "map.permission.required": "Нужно разрешение на геопозицию",
        "map.share.off": "Поделись локацией в настройках",
        "map.nearby.notif": "%@ гуляет рядом! 👀",

        // Settings
        "settings.title": "Настройки",
        "settings.language": "Язык",
        "settings.timezone": "Часовой пояс",
        "settings.theme": "Тема",
        "settings.privacy": "Приватность",
        "settings.privacy.shareLocation": "Делиться локацией",
        "settings.privacy.shareSteps": "Делиться шагами",
        "settings.widget": "Виджет",
        "settings.widget.customize": "Настройки виджета",
        "settings.signOut": "Выйти из аккаунта",
        "settings.signOut.confirm": "Точно выйти?",
        "settings.about": "О приложении",
        "settings.logs": "Логи",
        "settings.logs.subtitle": "Что происходит внутри приложения",
        "theme.system": "Системная",
        "theme.light": "Светлая",
        "theme.dark": "Тёмная",

        // Logs
        "logs.title": "Логи",
        "logs.search": "Поиск по тексту",
        "logs.filter.all": "ВСЕ",
        "logs.empty": "Логов пока нет",
        "logs.copy": "Скопировать",
        "logs.clear": "Очистить",

        // Widget settings
        "widget.style": "Стиль",
        "widget.style.calm": "Спокойный",
        "widget.style.bright": "Яркий",
        "widget.style.minimal": "Минимализм",
        "widget.background": "Фон",
        "widget.bg.gradient": "Градиент",
        "widget.bg.flat": "Заливка",
        "widget.bg.emojis": "Смайлики",
        "widget.bg.paper": "Бумага",
        "widget.tint": "Акцент",
        "widget.bgColor": "Цвет фона",
        "widget.friend": "Друг на виджете",
        "widget.friend.none": "Не выбран",
        "widget.preview": "Превью",
        "widget.you": "Я",
        "widget.friendBlock": "Мой друг",
        "widget.choose.friend": "Выбери друга в приложении",
        "widget.steps": "%d шагов",

        // Reactions
        "react.sent": "Реакция отправлена",
        "react.send": "Отправить реакцию",
        "react.received": "%@ отреагировал %@",
    ]

    private static let en: [String: String] = [
        "app.name": "Activity Friends",
        "common.done": "Done",
        "common.cancel": "Cancel",
        "common.save": "Save",
        "common.delete": "Delete",
        "common.add": "Add",
        "common.confirm": "Confirm",
        "common.next": "Next",
        "common.back": "Back",
        "common.search": "Search",
        "common.error": "Error",
        "common.ok": "OK",
        "common.yes": "Yes",
        "common.no": "No",
        "common.loading": "Loading…",
        "common.offline": "Offline",

        "onb.title": "Activity Friends Widget",
        "onb.step1.title": "Long-press home screen",
        "onb.step1.body": "Tap and hold an empty area of your home screen.",
        "onb.step2.title": "Tap the “+”",
        "onb.step2.body": "A “+” icon appears in the top-left corner — tap it.",
        "onb.step3.title": "Find our widget",
        "onb.step3.body": "Search for “Activity Friends” in the widget gallery.",
        "onb.step4.title": "Add the widget",
        "onb.step4.body": "Pick a size (medium or large) and tap “Add widget”.",

        "auth.signin": "Sign in",
        "auth.signup": "Sign up",
        "auth.subtitle.signin": "Welcome back. See what your friends are up to.",
        "auth.subtitle.signup": "Let's set up your account in seconds.",
        "auth.username": "Username",
        "auth.username.hint": "Latin letters & digits, 3–20 chars",
        "auth.displayName": "Display name",
        "auth.password": "Password",
        "auth.password.hint": "Min 6 characters",
        "auth.signin.action": "Sign in",
        "auth.signup.action": "Create account",
        "auth.toggleToSignup": "No account? Create one",
        "auth.toggleToSignin": "Have an account? Sign in",
        "auth.toggleToSignup.lead": "No account yet?",
        "auth.toggleToSignup.action": "Create",
        "auth.toggleToSignin.lead": "Already have an account?",
        "auth.toggleToSignin.action": "Sign in",
        "auth.error.usernameTaken": "Username already taken",
        "auth.error.invalid": "Invalid credentials",
        "auth.error.requiredFields": "Fill in all fields",
        "auth.error.usernameFormat": "Username: 3–20 chars, latin & digits",
        "auth.error.passwordShort": "Password too short",
        "auth.error.displayNameLong": "Name too long (max 30)",

        "home.greeting": "Hi, %@",
        "home.greeting.line": "Hello 👋",
        "home.dailyGoal": "of daily goal",
        "home.steps": "Steps today",
        "home.streak": "Streak: %d d",
        "home.steps.unavailable": "Steps unavailable",
        "home.activity.current": "Now:",
        "home.pickActivity": "What are you doing?",
        "home.mood": "Mood",
        "home.section.today": "Today",
        "home.section.howAreYou": "How are you?",
        "home.section.go": "Quick links",
        "home.section.activities": "Activities",
        "home.activities.add": "Add",
        "home.btn.friends": "Friends",
        "home.btn.map": "Map",
        "home.btn.settings": "Settings",
        "home.btn.requests": "Requests",
        "home.btn.addCustomActivity": "Add your own activity",
        "home.customActivity.title": "Custom activity",
        "home.customActivity.emoji": "Emoji",
        "home.customActivity.name": "Name",

        "activity.sleep": "Sleeping",
        "activity.walking": "Walking",
        "activity.toilet": "Toilet",
        "activity.home": "At home",
        "activity.work": "Working",
        "activity.study": "Studying",
        "activity.gym": "Gym",
        "activity.cinema": "Cinema",
        "activity.eating": "Eating",
        "activity.commute": "Commuting",

        "mood.happy": "Happy",
        "mood.neutral": "Meh",
        "mood.sad": "Sad",
        "mood.love": "In love",
        "mood.tired": "Tired",
        "mood.angry": "Angry",
        "mood.fire": "On fire",

        "friends.title": "Friends",
        "friends.empty": "No friends yet. Find some by username.",
        "friends.search": "Find a friend",
        "friends.search.field": "Friend's username",
        "friends.search.action": "Find",
        "friends.search.go": "Search",
        "friends.search.result": "Result",
        "friends.thatsYou": "That's you",
        "friends.add": "Add",
        "friends.requested": "Request sent",
        "friends.alreadyFriends": "Already friends",
        "friends.notFound": "No one found",
        "friends.unfriend": "Unfriend",
        "friends.unfriend.confirm": "Remove this friend?",
        "friends.followOnWidget": "Show on my widget",
        "friends.followingOnWidget": "Already on your widget",
        "friends.lastSeen": "Last activity: %@",
        "friends.history": "Today's history",
        "friends.weekChart": "Steps this week",
        "friends.reactions": "Reactions",

        "requests.title": "Requests",
        "requests.incoming": "Incoming",
        "requests.outgoing": "Outgoing",
        "requests.accept": "Accept",
        "requests.decline": "Decline",
        "requests.cancel": "Cancel",
        "requests.empty.incoming": "No incoming requests.",
        "requests.empty.outgoing": "No outgoing requests.",

        "map.title": "Friends Map",
        "map.filter.walking": "Walking only",
        "map.permission.required": "Location permission required",
        "map.share.off": "Enable Share location in Settings",
        "map.nearby.notif": "%@ is walking near you! 👀",

        "settings.title": "Settings",
        "settings.language": "Language",
        "settings.timezone": "Time zone",
        "settings.theme": "Theme",
        "settings.privacy": "Privacy",
        "settings.privacy.shareLocation": "Share location",
        "settings.privacy.shareSteps": "Share steps",
        "settings.widget": "Widget",
        "settings.widget.customize": "Customize widget",
        "settings.signOut": "Sign out",
        "settings.signOut.confirm": "Sign out?",
        "settings.about": "About",
        "settings.logs": "Logs",
        "settings.logs.subtitle": "What's happening inside the app",
        "theme.system": "System",
        "theme.light": "Light",
        "theme.dark": "Dark",

        "logs.title": "Logs",
        "logs.search": "Search…",
        "logs.filter.all": "ALL",
        "logs.empty": "No logs yet",
        "logs.copy": "Copy",
        "logs.clear": "Clear",

        "widget.style": "Style",
        "widget.style.calm": "Calm",
        "widget.style.bright": "Bright",
        "widget.style.minimal": "Minimal",
        "widget.background": "Background",
        "widget.bg.gradient": "Gradient",
        "widget.bg.flat": "Flat",
        "widget.bg.emojis": "Emoji shower",
        "widget.bg.paper": "Paper",
        "widget.tint": "Accent",
        "widget.bgColor": "Background color",
        "widget.friend": "Friend on widget",
        "widget.friend.none": "Not selected",
        "widget.preview": "Preview",
        "widget.you": "You",
        "widget.friendBlock": "My friend",
        "widget.choose.friend": "Pick a friend in the app",
        "widget.steps": "%d steps",

        "react.sent": "Reaction sent",
        "react.send": "Send a reaction",
        "react.received": "%@ reacted %@",
    ]
}

// SwiftUI helper.
struct LocalizedText: View {
    @EnvironmentObject var l10n: L10nStore
    let key: String
    var args: [CVarArg] = []

    var body: some View {
        Text(args.isEmpty ? L10n.string(key) : String(format: L10n.string(key), arguments: args))
    }
}

func tr(_ key: String) -> String { L10n.string(key) }
func tr(_ key: String, _ args: CVarArg...) -> String { String(format: L10n.string(key), arguments: args) }
