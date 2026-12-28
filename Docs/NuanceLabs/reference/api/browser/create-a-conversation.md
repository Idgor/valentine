# Create a conversation (/reference/api/browser/create-a-conversation)

`POST /conversation`

Creates a conversation with an unused session token, which spends it. The conversation runs with what the token was minted with.

Authentication: `Authorization: Bearer <token>`. Token: A session token your server minted, `st_…`.

Request body (required):

Content type `application/json`, CreateConversationRequest.

The conversation to create.

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `timezone` | string \| null | no | Optional. The person's IANA time zone, such as `Europe/London` or `UTC`, so the persona knows their local date and time. Left out or unrecognized, it is ignored and no clock context is injected. |
| `max_session_seconds` | integer \| null | no | The longest the conversation may run, in seconds. Held to the service's maximum, which is also what it runs for when you leave this out. The `started` event's `seconds_remaining` says the limit it runs with. |
| `end_user_region` | string \| null | no | Where the person on the call is, as an ISO 3166 country or subdivision code such as `FR` or `US-WA`, when your server creates the call for them; the service may use it to run the call nearer them. Pattern: `^[A-Z]{2}(-[A-Z0-9]{1,3})?$`. |

Response 201: Successful Response

Content type `application/json`, ConversationResponse.

A conversation.

| Field | Type | Description |
| --- | --- | --- |
| `id` | string (uuid) | The conversation's id. |
| `status` | ConversationStatus ("created" \| "ready" \| "queued" \| "admitted" \| "connecting" \| "connected" \| "ended" \| "failed" \| "expired") | Where the conversation is in its life. |
| `created_at` | string (date-time) | When it was created (UTC). |
| `updated_at` | string (date-time) | When its status last changed (UTC). |

Errors: [Errors](/errors) lists each status and `code` this route can answer.