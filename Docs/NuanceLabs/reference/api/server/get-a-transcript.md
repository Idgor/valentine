# Get a transcript (/reference/api/server/get-a-transcript)

`GET /conversation/{conversation_id}/transcript`

What the person and the AI persona said in a conversation, turn by turn, with each word's time. It is ready shortly after the conversation ends; until then the response is `null`. Reaches only your organization's conversations: another's answers 404.

Authentication: `Authorization: Bearer <token>`. Token: An API key from your organization's API keys page on the platform, `nk_…`. Server only.

Parameters:

| Name | In | Type | Required | Description |
| --- | --- | --- | --- | --- |
| `conversation_id` | path | string (uuid) | yes | The conversation's id. |

Response 200: Successful Response

Content type `application/json`, TranscriptResponse | null.

A conversation's transcript.

| Field | Type | Description |
| --- | --- | --- |
| `turns` | TranscriptTurn[] | What was said, oldest first: one turn per stretch of one speaker's speech. |
| `turns[].role` | string | Who spoke: `user` for the person, `assistant` for the persona. |
| `turns[].content` | string | What they said. |
| `turns[].start` | number | When the turn starts, in seconds from the start of the conversation's recording. |
| `turns[].end` | number | When the turn ends, in seconds from the start of the conversation's recording. |
| `turns[].words` | TimedWord[] | The turn's words in order, each with its time. |
| `turns[].words[].text` | string | The word, as it appears in the turn's `content`. |
| `turns[].words[].offset` | integer | Where the word starts in the turn's `content`, as a character index. |
| `turns[].words[].start` | number | When the word starts, in seconds from the start of the conversation's recording. |
| `turns[].words[].end` | number | When the word ends, in seconds from the start of the conversation's recording. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.