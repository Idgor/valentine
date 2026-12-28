# API overview (/reference/api)

The API lives at `https://api.nuancelabs.ai`. Every request authenticates with a bearer token in the `Authorization` header.

| Called from | Credential | Routes |
| --- | --- | --- |
| Your server | API key, `nk_…` | [Create a session token](/reference/api/server/create-a-session-token), [get a transcript](/reference/api/server/get-a-transcript), [list active conversations](/reference/api/server/list-active-conversations), [end a conversation](/reference/api/server/end-a-conversation), [get your usage](/reference/api/server/get-your-usage) |
| Your page or app | Session token, `st_…` | Create, get, follow and abandon a conversation. |

[Native apps](/native-apps) shows the requests your page or app makes, and [How a conversation works](/how-a-conversation-works) how the two credentials fit together. Once the conversation has started, everything else happens through events: [ones you send](/talk) and [ones you get](/follow).

The [OpenAPI spec](/openapi.json) (`https://docs.nuancelabs.ai/openapi.json`) describes every route here, for generating a client or giving to a coding agent.
