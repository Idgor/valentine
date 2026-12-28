# Create a session token (/reference/api/server/create-a-session-token)

`POST /session-tokens`

Mints a session token that your page or app can start one Nuance Live conversation with. Call it from your server with an API key, never from a browser. What you send here (the interface and its setup, the personality and your id for the person) is fixed for the conversation the token creates.

Authentication: `Authorization: Bearer <token>`. Token: An API key from your organization's API keys page on the platform, `nk_…`. Server only.

Request body (required):

Content type `application/json`, CreateSessionTokenRequest.

What the conversation the token creates will be, and who it is for. Send `end_user_id` with every token; leave the other fields out for the defaults.

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `personality` | PersonalityChoice \| null | no | Who the persona is in the conversation, fixed for its whole life. Leave it out for the default personality. |
| `personality.system_prompt` | string \| null | no | Your own prompt, in plain text: who the persona is, where it works, what it knows about the person and the situation. Give the persona a name in it: it has none otherwise. Length 1 to 64000. |
| `personality.persona_id` | string \| null | no | Who the persona looks and sounds like: `mira`, the one persona ([Personas](/configure/personas)). Left out, `mira`. Any other id is refused with a `400`. Pattern: `^[a-z0-9][a-z0-9_-]{0,63}$`. |
| `end_user_id` | string \| null | no | Your own id for the person the conversation is for, such as a hash of your user id. Repeated policy violations then pause new conversations for this person only. Letters, digits and `_ . : -`, up to 128 characters; never an email address or a name. Pattern: `^[A-Za-z0-9_.:\-]{1,128}$`. |
| `interface` | string \| null | no | `nuance_live`, the default, so you can leave it out. |
| `interface_setup` | InterfaceSetup \| null | no | A Nuance Live session's own settings. See [Configure the conversation](/configure). |
| `interface_setup.delegation` | object \| null | no | Who does the work the persona hands off: `{"type": "client"}`, the default, `{"type": "responses", "responses": {…}}` for a backend that calls your tools, or `{"type": "none"}` for nobody. See [Tools](/tools). |
| `interface_setup.video` | InterfaceVideo \| null | no | `{"input": {"camera": false}}` keeps the persona from using the user's camera. |
| `interface_setup.video.input` | object \| null | no | `{"camera": false}` keeps the persona from using the camera your page publishes. Left out, the persona uses it. |
| `interface_setup.runtime_tools` | object \| null | no | The persona's own tools, each `true` or `false`: `stay_quiet` (on by default), `end_call` and `call_time` (off by default). See [the persona's own tools](/configure#the-personas-own-tools). |
| `expressiveness` | number \| null | no | How much the persona's face and head move, from 0 to 2: lower is calmer, higher more expressive. Leave it out for 1, the persona's own tuned level. A value outside 0 to 2 is refused with `422`. From 0 to 2. |

Response 201: Successful Response

Content type `application/json`, SessionTokenResponse.

A session token to hand to your page.

| Field | Type | Description |
| --- | --- | --- |
| `token` | string | The session token, `st_…`, for your page or app to create the conversation with. |
| `expires_at` | string (date-time) | When the token stops being able to start a conversation (UTC). Once it has started one, it lasts as long as that conversation. |
| `warnings` | string[] | What to change in how you mint tokens; empty when nothing. Without `end_user_id`, it says that policy pauses count against all your organization's conversations without one. |

Errors: [Errors](/errors) lists each status and `code` this route can answer.