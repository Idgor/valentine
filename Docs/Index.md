# Документация Nuance Labs

Снимок от 18 декабря 2026 г. Все 29 страниц [официальной документации](https://docs.nuancelabs.ai/) сверены с [картой сайта](NuanceLabs/sitemap.xml) и [указателем](NuanceLabs/llms.txt). Все девять маршрутов описаны в [OpenAPI](NuanceLabs/openapi.json). Есть [полный текст одним файлом](NuanceLabs/llms-full.txt).

Для iOS начните с [Native apps](NuanceLabs/native-apps.md), [параметров персонажа](NuanceLabs/configure.md), [приёма событий](NuanceLabs/follow.md), [отправки событий](NuanceLabs/talk.md) и [ограничений](NuanceLabs/limits.md). Наши решения собраны в [руководстве по интеграции](Backend.md).

Оригиналы Markdown сохранены без редактирования. Встроенные компоненты сайта и ссылки от корня домена в них рассчитаны на веб-версию. Для перехода между файлами офлайн используйте оглавление ниже. API находится в предварительном доступе. Перед обновлением сверяйте версии со страницами источника.


## Start

- [Overview](NuanceLabs/index.md) · [Оригинал](https://docs.nuancelabs.ai/)
- [Quickstart](NuanceLabs/quickstart.md) · [Оригинал](https://docs.nuancelabs.ai/quickstart)
- [How a conversation works](NuanceLabs/how-a-conversation-works.md) · [Оригинал](https://docs.nuancelabs.ai/how-a-conversation-works)

## Build

- [Configure the conversation](NuanceLabs/configure.md) · [Оригинал](https://docs.nuancelabs.ai/configure)
- [Your own prompt](NuanceLabs/configure/prompt.md) · [Оригинал](https://docs.nuancelabs.ai/configure/prompt)
- [Personas](NuanceLabs/configure/personas.md) · [Оригинал](https://docs.nuancelabs.ai/configure/personas)
- [Tools](NuanceLabs/tools.md) · [Оригинал](https://docs.nuancelabs.ai/tools)
- [Follow the conversation](NuanceLabs/follow.md) · [Оригинал](https://docs.nuancelabs.ai/follow)
- [Direct the persona live](NuanceLabs/talk.md) · [Оригинал](https://docs.nuancelabs.ai/talk)
- [JavaScript SDK](NuanceLabs/js-sdk.md) · [Оригинал](https://docs.nuancelabs.ai/js-sdk)
- [Native apps](NuanceLabs/native-apps.md) · [Оригинал](https://docs.nuancelabs.ai/native-apps)

## Use cases

- [Common use cases](NuanceLabs/use-cases.md) · [Оригинал](https://docs.nuancelabs.ai/use-cases)
- [Bring your own memory](NuanceLabs/use-cases/memory.md) · [Оригинал](https://docs.nuancelabs.ai/use-cases/memory)
- [Bring your own web search](NuanceLabs/use-cases/web-search.md) · [Оригинал](https://docs.nuancelabs.ai/use-cases/web-search)

## Run

- [Limits, credits and capacity](NuanceLabs/limits.md) · [Оригинал](https://docs.nuancelabs.ai/limits)
- [Errors](NuanceLabs/errors.md) · [Оригинал](https://docs.nuancelabs.ai/errors)
- [Troubleshooting](NuanceLabs/troubleshooting.md) · [Оригинал](https://docs.nuancelabs.ai/troubleshooting)
- [Safety and acceptable use](NuanceLabs/safety.md) · [Оригинал](https://docs.nuancelabs.ai/safety)

## Reference

- [API overview](NuanceLabs/reference/api.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api)
- [Create a session token](NuanceLabs/reference/api/server/create-a-session-token.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/server/create-a-session-token)
- [Get a transcript](NuanceLabs/reference/api/server/get-a-transcript.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/server/get-a-transcript)
- [List active conversations](NuanceLabs/reference/api/server/list-active-conversations.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/server/list-active-conversations)
- [End a conversation](NuanceLabs/reference/api/server/end-a-conversation.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/server/end-a-conversation)
- [Get your usage](NuanceLabs/reference/api/server/get-your-usage.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/server/get-your-usage)
- [Create a conversation](NuanceLabs/reference/api/browser/create-a-conversation.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/browser/create-a-conversation)
- [Get a conversation](NuanceLabs/reference/api/browser/get-a-conversation.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/browser/get-a-conversation)
- [Follow a conversation](NuanceLabs/reference/api/browser/follow-a-conversation.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/browser/follow-a-conversation)
- [Abandon a conversation](NuanceLabs/reference/api/browser/abandon-a-conversation.md) · [Оригинал](https://docs.nuancelabs.ai/reference/api/browser/abandon-a-conversation)
- [JavaScript SDK](NuanceLabs/reference/js-sdk.md) · [Оригинал](https://docs.nuancelabs.ai/reference/js-sdk)

## Примеры разработчиков

В [Examples](Examples/README.md) сохранены README, технические пояснения, руководства по чтению кода, авторство и лицензия из [официального репозитория Nuance](https://github.com/nuance-labs-ai/nuance-apps-lab). Код демонстрационных приложений и их медиафайлы доступны в [закреплённой ревизии](Examples/REVISION.txt).

Полезны [общая схема](Examples/docs/concepts.md), [медиадорожки](Examples/packages/avatar-media/README.md), [субтитры](Examples/packages/live-transcript/README.md) и [выдача токена](Examples/packages/token-server/README.md).

Портрет на стартовом экране — кадр из [официальной подборки Mira](NuanceLabs/images/personas/mira.jpg). Перед публичным распространением проверьте условия использования иллюстрации. [Список контрольных сумм](SHA256SUMS) охватывает скачанные материалы.
