# Nuance AI для iPhone

Англоязычный SwiftUI-клиент для общения с Мирой. Видео обслуживает Nuance, голосовые звонки через ElevenLabs используют другой голос. Чат, память и напоминания подключены через сервер приложения. Доступность каждого режима задаёт сервер.

[Карта 32 экранов, PNG](Docs/QA/Nuance-AI-iOS.png) · [Галерея](Docs/QA/README.md) · [Онбординг](Docs/QA/Intro.png) · [Интересы](Docs/QA/Choice.png) · [Пэйвол](Docs/QA/Paywall.png) · [Главная](Docs/QA/Home.png) · [Чат](Docs/QA/Chat.png) · [Память](Docs/QA/Memory.png) · [Голос](Docs/QA/Voice.png) · [Баланс](Docs/QA/ProBalance.png)

[Быстрый старт для агентов](AGENTS.md) · [Передача команде](Docs/Handoff.md) · [Серверный контракт](Docs/Backend.md) · [OpenAPI](Docs/ParlaAPI.json) · [API Nuance](Docs/Index.md) · [Оплата и минуты](Docs/StoreKit.md) · [Тесты](Docs/Testing.md) · [Экономика](Docs/Economics.md)

## Запуск

Рабочая ветка — `main`. Поддерживается iOS 17 и новее. Откройте проект и выберите схему Parla.

```sh
git clone --branch main https://github.com/fedorPuchkovski/nuance.git
cd nuance
open Parla.xcodeproj
```

**Посмотреть всё без ключей.** Выберите симулятор iPhone и схему **Parla Preview**, затем нажмите Run. Схема передаёт `--experience-preview` и предназначена только для симулятора. При каждом запуске открывается чистая демоверсия. Нажмите Continue, выберите интерес и купите тестовый Pro через Confirm demo или закройте предложение. Голосовой экран без звука, видео переходит к итогу пробного звонка, чат отвечает по сценарию. Реальные микрофон, сеть провайдеров, платежи и регистрация в APNs в этом режиме не используются.

**Подключить сервер.** Выберите схему **Parla** без аргументов предпросмотра, настройте локальный plist по [инструкции](Docs/StoreKit.md). Debug использует stage, Release использует prod. Пользователь создаётся автоматически. Без ключа подписи приложение покажет ошибку конфигурации. Общий ключ JWT извлекаем из сборки. Перед распространением требуется решение по авторизации, см. [ограничения](Docs/Handoff.md). Ключи Nuance, ElevenLabs и MiniMax в клиенте не нужны.

**Другие режимы симулятора в Debug**

- `--preview-test` включает локальный баланс и видео без голосовых звонков и чата.
- `--backend-preview` включает подменный сервер с другой конфигурацией. Аргументы `--voice --chat` включают дополнительные возможности. Первый ответ чата имитирует сбой, текст `limit` вызывает ответ о дневной квоте. Аргумент `--open-check-in` вместе с `--chat` воспроизводит переход из уведомления.
- Режимы взаимоисключающие. В Release аргументы предпросмотра отсутствуют.

## Карта проекта

| Где | Назначение |
| --- | --- |
| [Онбординг](Parla/UI/Introduction.swift) и [пэйвол](Parla/UI/IntroPaywall.swift) | Три шага, предложение Pro и восстановление |
| [Голос](Parla/Call/VoiceSession.swift) | ElevenLabs, микрофон, аудиомаршрут, фон, прерывания |
| [Чат и память](Parla/Personal.swift) и [уведомления](Parla/Push.swift) | Согласия, исходящие сообщения, заметки, переход в чат |
| [ParlaApp.swift](Parla/ParlaApp.swift) | Выбор режима, изоляция настроек по аккаунту, экран звонка и обработка ухода в фон |
| [ConversationPlan](Parla/ConversationPlan.swift) | Темы, предпочтения и параметры разговора |
| [UserState и AppPolicy](Parla/UserState.swift) | Баланс, действующий план, каталог, темы, лимиты, настройки и ссылки |
| [UserClient](Parla/Network/UserAPI.swift) и [ManagedUser](Parla/ManagedUser.swift) | HTTP, версии данных, резерв времени, повтор завершения. Покупки начисляет сервер по вебхукам Qonversion |
| [Minutes](Parla/Minutes.swift), [Billing](Parla/Network/Billing.swift) и [экран](Parla/UI/Plus.swift) | Каталог, цены, покупки и восстановление через Qonversion |
| [TimeBalance](Parla/TimeBalance.swift) | Только локальный учёт. Периоды Pro, остатки пакетов, порядок списания, защита от дублей |
| [Продуктовые решения](Docs/Product.md) | Состояния, лимиты, видео, заглушки и подготовка к релизу |
| [CallSession](Parla/Call/CallSession.swift) | Жизненный цикл звонка, соединение, субтитры и завершение |
| [LiveMedia](Parla/Call/LiveMedia.swift) и [Signals](Parla/Call/Signals.swift) | Нативная комната LiveKit, треки, синхронизация часов и сообщения |
| [AppConfig](Parla/AppConfig.swift) и [Installation](Parla/Network/Installation.swift) | Адрес сервера и ключ приложения, подпись JWT, пользователь этой установки в Keychain |
| [Сетевой слой](Parla/Network) | Запросы к серверу Parla и события разговора Nuance |
| [Подключение бэкенда](Docs/Backend.md) | Авторизация, контракт и звонок через сервер |
| [Проверка](Docs/Testing.md) | Результаты, известные ограничения и ручной тест |
| [Справочник](Docs/Index.md) | Офлайн-снимок документации Nuance, OpenAPI и материалов с примерами |

## Сборка и проверка

Для запуска из Xcode достаточно проекта. При изменении состава файлов или настроек через XcodeGen обновите `project.yml` и выполните `xcodegen generate`. Иконка уже в каталоге ресурсов. Команда `swift Scripts/Icon.swift` пересоздаёт её.

```sh
xcodebuild -project Parla.xcodeproj -scheme Parla -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' -parallel-testing-enabled NO test
python3 Scripts/handoff.py --check
```

Тесты используют локальные ответы API и подменяют платёжный сервис. Реальных списаний нет.

Вторая команда проверяет файлы в индексе Git, документацию и тестовый каталог. Перед коммитом добавьте нужные изменения в индекс и повторите проверку. [Подробнее о проверке](Docs/Handoff.md#проверки-для-ci). Перед публичным распространением проверьте условия использования роликов и портрета Миры.
