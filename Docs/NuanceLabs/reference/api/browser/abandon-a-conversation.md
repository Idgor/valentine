# Abandon a conversation (/reference/api/browser/abandon-a-conversation)

`POST /conversation/{conversation_id}/abandon`

Gives up on a conversation that has not started, freeing its place under your limit on conversations at once. A conversation that started or ended is left as it is.

Authentication: `Authorization: Bearer <token>`. Token: A session token your server minted, `st_…`.

Parameters:

| Name | In | Type | Required | Description |
| --- | --- | --- | --- | --- |
| `conversation_id` | path | string (uuid) | yes | The conversation's id. |

Response 200: Successful Response

Content type `application/json`, QueueState.

Where a conversation stands.

| Field | Type | Description |
| --- | --- | --- |
| `status` | ConversationStatus ("created" \| "ready" \| "queued" \| "admitted" \| "connecting" \| "connected" \| "ended" \| "failed" \| "expired") | Where the conversation is in its life. |
| `seconds_remaining` | integer \| null | Time left in a connected conversation, when it has a time limit. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.