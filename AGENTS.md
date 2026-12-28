# Nuance AI · iOS

Работайте с `main`. SwiftUI, Swift 6, iOS 17+, проект [Parla.xcodeproj](Parla.xcodeproj), bundle ID `com.nuance.chat`. [Карта экранов](Docs/QA/README.md) и [подробный разбор проекта](Docs/Handoff.md).

## Запуск

- **Parla Preview** на симуляторе запускает интерфейс с локальными данными. Профиль сбрасывается при запуске.
- **Parla** без аргументов предпросмотра обращается к stage в Debug и к prod в Release. Конфигурация в [AppConfig.swift](Parla/AppConfig.swift). Настройка [StoreKit/Local.*](Docs/StoreKit.md) остаётся вне Git. Для Debug без магазина можно передать `PARLA_STAGE_JWT_SECRET` в окружении запуска.
- Ключи Nuance, ElevenLabs, MiniMax и закрытый ключ Qonversion остаются на сервере. В клиенте используется публичный `QonversionProjectKey`. Общий ключ подписи JWT извлекается из сборки. Перед распространением согласуйте с серверной командой переход на выдачу токенов.

## Где менять

| Задача | Код и условия |
| --- | --- |
| Запуск и экраны | [ParlaApp.swift](Parla/ParlaApp.swift) управляет переходами. В [UI](Parla/UI) находятся Introduction, IntroPaywall, Welcome и Plus. Третий шаг предлагает Pro при доступном плане и отсутствии подписки. |
| Аккаунт и деньги | [Installation](Parla/Network/Installation.swift) хранит UUID и токен пользователя в Keychain. [ManagedUser](Parla/ManagedUser.swift) применяет снимок `GET /v1/state`. Время начисляет сервер после вебхука [Qonversion](Parla/Network/Billing.swift). Локальный Ledger служит только для демо. |
| Звонки | [CallSession и VoiceSession](Parla/Call) используют общий баланс. Для голоса нужны `callsEnabled`, `voiceEnabled` и непустой `voiceCapsSeconds`. При HTTP 202 повторяйте завершение с прежним requestID. |
| Чат, память, пуши | [Personal](Parla/Personal.swift), [PersonalAPI](Parla/Network/PersonalAPI.swift), [Push](Parla/Push.swift). Сохраняйте clientMessageID при повторе. Для Check-ins нужны `chatEnabled`, `memoryEnabled`, `checkInsEnabled` и согласия. Пуш с messageID открывает чат. |

## Проверка

1. При изменении состава проекта обновите [project.yml](project.yml) и выполните `xcodegen generate`. Запустите [тесты и сборку](Docs/Testing.md#как-повторить), затем `python3 Scripts/handoff.py --check` для индекса Git.
2. Сверяйте API с [контрактом](Docs/Backend.md) и [примерами](Docs/ParlaAPI.json). Повторите вход, загрузку баланса и истории на нескольких аккаунтах. После настройки агентов проверьте использование заметки в обоих видах звонков и однократное списание из `extra`.
3. [Результаты stage](Docs/Testing.md#stage) отделены от локальных тестов. До выпуска проверьте на iPhone пуши через Firebase, звук, камеру, покупку и восстановление в Sandbox. Уточните квоту Pro перед публикацией обещания Unlimited chat.
