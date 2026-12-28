# Get a conversation (/reference/api/browser/get-a-conversation)

`GET /conversation/{conversation_id}`

Reads a conversation's current state.

Authentication: `Authorization: Bearer <token>`. Token: A session token your server minted, `st_…`.

Parameters:

| Name | In | Type | Required | Description |
| --- | --- | --- | --- | --- |
| `conversation_id` | path | string (uuid) | yes | The conversation's id. |

Response 200: Successful Response

Content type `application/json`, ConversationResponse.

A conversation.

| Field | Type | Description |
| --- | --- | --- |
| `id` | string (uuid) | The conversation's id. |
| `status` | ConversationStatus ("created" \| "ready" \| "queued" \| "admitted" \| "connecting" \| "connected" \| "ended" \| "failed" \| "expired") | Where the conversation is in its life. |
| `created_at` | string (date-time) | When it was created (UTC). |
| `updated_at` | string (date-time) | When its status last changed (UTC). |

Errors: [Errors](/errors) lists each status and `code` this route can answer.