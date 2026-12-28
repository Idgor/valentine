# Follow a conversation (/reference/api/browser/follow-a-conversation)

`GET /conversation/{conversation_id}/events`

The conversation's events after the id `after`, oldest first: that its AI persona is getting ready, the room to join, its time limit once the persona starts, and its end. Held open for up to 20 seconds while nothing happens; an empty list means ask again with the same `after`. An open request keeps the conversation alive, so keep one open from creation to the end.

Authentication: `Authorization: Bearer <token>`. Token: A session token your server minted, `st_…`.

Parameters:

| Name | In | Type | Required | Description |
| --- | --- | --- | --- | --- |
| `conversation_id` | path | string (uuid) | yes | The conversation's id. |

Response 200: Successful Response

Content type `application/json`, SessionEvents.

A conversation's events after the request's `after`.

| Field | Type | Description |
| --- | --- | --- |
| `events` | (QueuedEvent \| PreparingEvent \| AdmittedEvent \| StartedEvent \| EndedEvent)[] | Oldest first, each with an increasing `id`; empty when nothing happened while the request was held. |

`QueuedEvent`: Waiting for a slot. A conversation started with an API key or a session token never waits in a queue, so it never gets this event: it may get `preparing`, then gets `admitted`.

| Field | Type | Description |
| --- | --- | --- |
| `type` | "queued" | `queued`. Default: `"queued"`. |
| `id` | integer | The event's id: pass the last one you saw as `after`. |
| `position` | integer \| null | Its place in the queue, where 0 is next. |
| `estimated_wait_seconds` | integer \| null | Roughly how long until it is admitted, when known. |

`PreparingEvent`: A runtime is held for the conversation and is getting ready for it, which can take up to about half a minute; `admitted` follows. Sent once.

| Field | Type | Description |
| --- | --- | --- |
| `type` | "preparing" | `preparing`. Default: `"preparing"`. |
| `id` | integer | The event's id: pass the last one you saw as `after`. |

`AdmittedEvent`: The conversation's room is ready: join it.

| Field | Type | Description |
| --- | --- | --- |
| `type` | "admitted" | `admitted`. Default: `"admitted"`. |
| `id` | integer | The event's id: pass the last one you saw as `after`. |
| `livekit_url` | string | The LiveKit server to join. |
| `token` | string | The participant token to join it with. |

`StartedEvent`: The persona has started the conversation. Sent again if its time limit changes.

| Field | Type | Description |
| --- | --- | --- |
| `type` | "started" | `started`. Default: `"started"`. |
| `id` | integer | The event's id: pass the last one you saw as `after`. |
| `seconds_remaining` | integer \| null | How long the conversation may run, from when this answer arrived; null when it has no time limit. |

`EndedEvent`: The conversation is over. Nothing follows.

| Field | Type | Description |
| --- | --- | --- |
| `type` | "ended" | `ended`. Default: `"ended"`. |
| `id` | integer | The event's id. |
| `reason` | string | Why: `time_limit`, `policy_violation`, `age_check`, `close_requested`, `connection_lost` or another end. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.