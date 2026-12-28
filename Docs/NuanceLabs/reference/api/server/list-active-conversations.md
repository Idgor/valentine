# List active conversations (/reference/api/server/list-active-conversations)

`GET /conversations/active`

Your organization's active conversations, ones still starting included, oldest first: the ones its limit on conversations at once counts. Each has its id, its status, when it was created and when the AI persona started it, so you can find one to end. Reaches only your organization's conversations.

Authentication: `Authorization: Bearer <token>`. Token: An API key from your organization's API keys page on the platform, `nk_…`. Server only.

Response 200: Successful Response

Content type `application/json`, ActiveConversations.

Your organization's active conversations.

| Field | Type | Description |
| --- | --- | --- |
| `items` | ConversationState[] | Oldest first, ones still starting included. |
| `items[].id` | string (uuid) | The conversation's id. |
| `items[].status` | ConversationStatus ("created" \| "ready" \| "queued" \| "admitted" \| "connecting" \| "connected" \| "ended" \| "failed" \| "expired") | Where the conversation is in its life. |
| `items[].created_at` | string (date-time) | When it was created (UTC). |
| `items[].started_at` | string (date-time) \| null | When the persona started it (UTC); `null` while it waits or joins, and for one that ended without running. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.