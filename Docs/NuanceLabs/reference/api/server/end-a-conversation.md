# End a conversation (/reference/api/server/end-a-conversation)

`POST /conversation/{conversation_id}/end`

Ends one of your organization's conversations the way it ends when the person hangs up, though for now the page's `session.closed` may name the reason `error` rather than `close_requested`. One that hasn't started ends at once; a running one ends within a few seconds, once the AI persona leaves, and its place counts until then. Answers with the conversation as it stands, so a running one can still say `connected`. One already over is left as it is. It has no body; send `Content-Length: 0`. Reaches only your organization's conversations: another's answers 404.

Authentication: `Authorization: Bearer <token>`. Token: An API key from your organization's API keys page on the platform, `nk_…`. Server only.

Parameters:

| Name | In | Type | Required | Description |
| --- | --- | --- | --- | --- |
| `conversation_id` | path | string (uuid) | yes | The conversation's id. |

Response 200: Successful Response

Content type `application/json`, ConversationState.

Where one of your conversations stands.

| Field | Type | Description |
| --- | --- | --- |
| `id` | string (uuid) | The conversation's id. |
| `status` | ConversationStatus ("created" \| "ready" \| "queued" \| "admitted" \| "connecting" \| "connected" \| "ended" \| "failed" \| "expired") | Where the conversation is in its life. |
| `created_at` | string (date-time) | When it was created (UTC). |
| `started_at` | string (date-time) \| null | When the persona started it (UTC); `null` while it waits or joins, and for one that ended without running. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.