# JavaScript SDK (/reference/js-sdk)

Every option, method and property of `@nuancelabs/js-sdk`. For how to use it, see [JavaScript SDK](/js-sdk).

```ts
import { createNuanceConversation } from "@nuancelabs/js-sdk";
import { useNuanceConversation } from "@nuancelabs/js-sdk/react";
```

## createNuanceConversation(options) [#createnuanceconversationoptions]

Returns a `Conversation`, idle until you call `connect()`.

| Name | Type | Description |
| --- | --- | --- |
| `token?` | `(() => Promise<string>) \| undefined` | Fetches a session token, for authenticating from a web page. Your server mints the token with its API key (`POST /session-tokens`) and returns it to the page. The SDK asks for a fresh one each time it starts a conversation, since a token creates one conversation and then reaches only that conversation. The conversation's settings are fixed when your server mints the token. |
| `visitorId?` | `boolean \| undefined` | Whether a conversation started with a CreateNuanceConversationOptions.token sends this browser's anonymous id (getVisitorId, kept in `localStorage`), shown on the platform where your server named no `end_user_id`. `false` sends none and keeps nothing in the browser. Default `true`. |
| `personality?` | `PersonalityChoice \| undefined` | Who the persona is in the conversation, such as your own SessionPersonality.system_prompt. Left out, it is the default personality. Only for a conversation the SDK creates with an API key, which a page never holds. With a CreateNuanceConversationOptions.token, the personality is set when your server mints the token: the token fixes it, and a conversation that sets its own is refused. |
| `maxSessionSeconds?` | `number \| undefined` | The longest the conversation may run, in seconds. The server holds it to the account's maximum, so a longer value runs for that maximum; left out, the conversation runs for the maximum. |
| `videoCapture?` | `VideoCaptureConstraints \| undefined` | Capture constraints for the user's camera. When omitted, 720p by default. |
| `mediaDevices?` | `MediaDevicePreferences \| (() => MediaDevicePreferences) \| undefined` | Local capture preferences, resolved once for each connection attempt. |
| `startOn?` | `StartOn \| undefined` | When `avatar-presented` fires. The persona doesn't speak first: send `response.create` on `avatar-presented` to have it open, or wait for the user to speak. - `"first-frame"`: as soon as the persona's first frame reaches the page. `avatar-presented` follows `avatar-ready` at once. The video may be soft for its first few seconds while the connection ramps up. - `"full-quality"`: once the video has reached its full size and held it, or after at most about 12 seconds. The persona is in view in between, so a page using this should cover it until `avatar-presented`. Default: `"first-frame"` |
| `greenScreen?` | `boolean \| undefined` | Sends the persona over solid green (`#00FF00`), so your page can key the green out and draw the persona over its own background. Only where the deployment offers it: elsewhere the conversation is refused and `connect()` throws an ApiError with code `green_screen_not_offered`. Some personas cannot be drawn over green (their cutout would miss part of them), so a token that asks for one of them and the green screen is refused when it is minted: choose another persona, or leave this out. Default: `false` |
| `stayConnectedOnEnd?` | `boolean \| undefined` | Stays in the call after the conversation ends on the server's side (its goodbye, the time limit, a policy end, an age check), with the camera and microphone on, until you call `disconnect()`. Left out, the SDK leaves the call and stops the camera and microphone right after it reports `session-ended`. `useNuanceConversation` leaves on every end whatever this says. Default: `false` |

### MediaDevicePreferences [#mediadevicepreferences]

What `mediaDevices` takes.

| Name | Type | Description |
| --- | --- | --- |
| `microphoneId?` | `string \| undefined` |  |
| `cameraId?` | `string \| undefined` |  |
| `cameraEnabled?` | `boolean \| undefined` | Whether to capture video on connect. Defaults to true; video can be enabled later. |
| `cameraFacing?` | `CameraFacing \| undefined` | Required camera direction; takes precedence over cameraId. |

## Conversation [#conversation]

| Name | Type | Description |
| --- | --- | --- |
| `onToolCall` | `(handler: (call: ToolCall) => void) => () => void` | Subscribes to calls of your tools in a `responses` delegation. Each call arrives once, as soon as the persona makes it; answer every call with Conversation.sendToolResult. A call waits for its result for as long as the session lasts, and the persona keeps talking meanwhile. |
| `sendToolResult` | `(callId: string, output: ToolOutput, options?: ToolResultOptions) => Promise<void>` | Answers a tool call. Calls the persona made together are answered together: their results are sent once every one of them has a result, and then the persona carries on. Results of calls the session withdraws, or that fail, are dropped. Pass `{ reply: false }` for a result the persona should not reply to (ToolResultOptions.reply). |
| `setTools` | `(tools: NuanceLiveTool[]) => Promise<void>` | Replaces the tools the persona may call, from its next call on: pass every tool that can run now, each as you listed it in the session token. The persona is told what it can do now. |
| `append` | `(kind: AppendKind, content: string, options?: AppendOptions) => Promise<void>` | Adds a line of up to 2,000 characters to the conversation, without asking the persona to speak: - `"thinking"`: quiet context, such as what just happened in your app. While the persona and the user are both quiet, the persona may speak on the line or let it pass; to have it answer, send `response.create` after. - `"instructions"`: an instruction the persona acts on in a turn of its own. - `"commentary"`: something to tell the user in the persona's own words. An empty `"thinking"` line turns off the persona's wait line for the tasks under way. |
| `connect` | `() => Promise<void>` | Starts the conversation. This creates or joins the underlying session and requests local camera and microphone access when required. A session the server ends while it joins is left at once: `connect()` then resolves after `session-ended`, with the state `"disconnected"`. |
| `disconnect` | `() => Promise<void>` | Ends the conversation and releases local connection resources. |
| `state` | `"connected" \| "connecting" \| "disconnected" \| "failed" \| "idle" \| "queued"` | Current lifecycle state for the conversation. |
| `id` | `string \| null` | Server-assigned conversation id, available once connected. Remains readable after disconnect so callers can reference the session. Null before the conversation has been created. |
| `lastJoin` | `JoinReport \| null` | How the last Conversation.connect went: how far it got, and what the browser check found. Read it when `connect()` rejects, to report where a start failed. Null before the first `connect()`. |
| `user` | `UserParticipant` | Local user participant. |
| `avatar` | `AvatarParticipant` | The AI persona, the remote participant. |
| `interface` | `string` | The interface the session runs on, whose events Conversation.onInterfaceEvent and Conversation.sendInterfaceEvent carry: `"nuance_live"`. |
| `onChange` | `(handler: (event: ConversationEvent) => void) => () => void` | Subscribes to conversation lifecycle and media events. |
| `onInterfaceEvent` | `(handler: (event: Record<string, unknown>) => void) => () => void` | Subscribes to the session's Nuance Live events: each JSON object the runtime sends on the interface's topic, parsed, in the order it was sent. What the user and the persona say, its turns, its tool calls through a delegation and the session's end all arrive here. An event too large for one packet arrives as `message.part` packets; the handler gets the event they carry, in its place, and never the parts. Subscribe before `connect()` to see the session's first events; a handler stays subscribed when the conversation connects again. Events sent while the connection was down are not delivered again. |
| `sendInterfaceEvent` | `(event: Record<string, unknown>) => Promise<void>` | Sends one Nuance Live event, such as `response.create` or `response.item.create`, as JSON on the interface's topic: one reliable packet, or, for an event over 64,000 bytes as JSON (UTF-8), one text stream. A `response.create` sent after a streamed event waits for the runtime to read it. |

`state` is `idle`, `connecting`, `queued` (Nuance was busy, and the SDK is waiting to try again), `connected`, `disconnected` or `failed`. [Track the call](/js-sdk#follow-the-conversation) lists the events `onChange` reports, and [Follow the conversation](/follow) the Nuance Live events `onInterfaceEvent` gives you.

### ToolCall [#toolcall]

What `onToolCall` gives you: one tool call. [Events and tools](/js-sdk#events-and-tools) lists the calls, and [Tools](/tools#handle-tool-calls) shows the round trip.

| Name | Type | Description |
| --- | --- | --- |
| `callId` | `string` | The call's id, which its result names. |
| `name` | `string` | The tool's name, as you listed it. |
| `arguments` | `Record<string, unknown> \| null` | The arguments, parsed from ToolCall.argumentsJson, or `null` when that is not a JSON object. The persona fills them in from the conversation: check them against the tool's `parameters` before use. |
| `argumentsJson` | `string` | The arguments as the persona wrote them: a JSON string. |
| `delegationId` | `string` | The request the call belongs to. Calls the persona made together share it. |

`sendToolResult` takes a string, an object (sent as JSON text) or parts: `{ type: "input_text", text }` and up to 4 `{ type: "input_image", image_url }`, each a base64 `data:` URL of a JPEG or PNG.

### AppendOptions [#appendoptions]

What `append` takes after its kind and content.

| Name | Type | Description |
| --- | --- | --- |
| `whileSpeaking?` | `"finish" \| "revise" \| undefined` | `"finish"`, the default, lets the persona finish the reply as drafted; `"revise"` cuts it and has the persona carry on with the line. |

## AvatarParticipant [#avatarparticipant]

`conversation.avatar`, the AI persona in the call, once connected.

| Name | Type | Description |
| --- | --- | --- |
| `videoTrack` | `VideoTrack \| null` | The persona's video, when available. |
| `audioTrack` | `AudioTrack \| null` | The persona's audio, when available. |
| `muteAudio` | `() => Promise<void>` | Mutes the persona's audio playback locally. |
| `unmuteAudio` | `() => Promise<void>` | Unmutes the persona's audio playback locally. |
| `isMuted` | `boolean` | Whether the persona's audio playback is muted locally. |
| `isVideoEnabled` | `boolean` | Whether the persona's video is currently enabled. |
| `isReady` | `boolean` | Whether the persona is ready to be shown — its first audiovisual output has reached the client. Audio playback is gated on this automatically (kept muted while attached so buffers warm, then unmuted on ready), so consumers only need this to gate visual presentation, e.g. revealing the video once in sync. |

## UserParticipant [#userparticipant]

`conversation.user`, once connected.

| Name | Type | Description |
| --- | --- | --- |
| `videoTrack` | `VideoTrack \| null` | Local camera video, when available. |
| `audioTrack` | `AudioTrack \| null` | Local microphone audio, when available. |
| `microphoneId` | `string \| null` | Current microphone device id, or the selected device while muted. |
| `setMicrophone` | `(deviceId: string) => Promise<void>` | Changes the microphone without ending the conversation or changing mute. |
| `cameraId` | `string \| null` | Current camera device id, or the selected device while the camera is off. |
| `setCamera` | `(deviceId: string) => Promise<void>` | Changes the camera without ending the conversation or enabling video. |
| `cameraFacing` | `CameraFacing \| null` | Current camera direction, or the selected direction while video is off. |
| `setCameraFacing` | `(facing: CameraFacing) => Promise<void>` | Selects the front or back camera without enabling video. |
| `enableVideo` | `() => Promise<void>` | Enables the local camera. |
| `disableVideo` | `() => Promise<void>` | Disables the local camera. |
| `muteAudio` | `() => Promise<void>` | Mutes the local microphone. |
| `unmuteAudio` | `() => Promise<void>` | Unmutes the local microphone. |
| `isMuted` | `boolean` | Whether the local microphone is muted. |
| `isVideoEnabled` | `boolean` | Whether the local camera is enabled. |
| `isSpeaking` | `boolean` | Whether the user is currently detected as speaking. |

## VideoTrack and AudioTrack [#videotrack-and-audiotrack]

| Name | Type | Description |
| --- | --- | --- |
| `attach` | `(element: HTMLVideoElement) => void` | Attaches the video track to an HTML video element. |
| `detach` | `() => void` | Detaches the track from its currently attached element, if any. |
| `isEnabled` | `boolean` | Whether the video track is currently enabled. |

| Name | Type | Description |
| --- | --- | --- |
| `attach` | `(element: HTMLAudioElement) => void` | Attaches the audio track to an HTML audio element. |
| `detach` | `() => void` | Detaches the track from its currently attached element, if any. |
| `isEnabled` | `boolean` | Whether the audio track is currently enabled. |
| `mediaStreamTrack?` | `MediaStreamTrack \| null \| undefined` | The underlying media track, when the provider exposes one — feeds local visualizations (e.g. an analyser-driven waveform). |

## Errors [#errors]

`connect()` rejects with one of these when the conversation can't start. Test with `instanceof`, and act on the fields, never on `message`.

### ApiError [#apierror]

| Name | Type | Description |
| --- | --- | --- |
| `cause?` | `unknown` |  |
| `status` | `number` | The HTTP status, such as `401` or `503`. |
| `code` | `string \| null` | The error's `code` when the server sent one, such as `"busy"` or `"unavailable"`. |
| `retryAfterSeconds` | `number \| null` | How long to wait before trying again, when the server said. |
| `renewsAt` | `string \| null` | When the allowance the refusal is about renews (UTC, ISO 8601), when the server said, such as today's credits for a `429`. |
| `body` | `unknown` | The parsed JSON body of the answer, or `null` when it had none. |
| `name` | `string` |  |
| `message` | `string` |  |
| `stack?` | `string \| undefined` |  |

### MediaAccessError [#mediaaccesserror]

| Name | Type | Description |
| --- | --- | --- |
| `device` | `MediaDevice` |  |
| `reason` | `MediaErrorReason` |  |
| `name` | `string` |  |
| `message` | `string` |  |
| `stack?` | `string \| undefined` |  |
| `cause?` | `unknown` |  |

### PolicyCurfewError [#policycurfewerror]

| Name | Type | Description |
| --- | --- | --- |
| `retryAfterSeconds` | `number \| null` |  |
| `name` | `string` |  |
| `message` | `string` |  |
| `stack?` | `string \| undefined` |  |
| `cause?` | `unknown` |  |

`MaintenanceError` has only a `message`, written to show the user.

## useNuanceConversation(options) [#usenuanceconversationoptions]

From `@nuancelabs/js-sdk/react`. Takes the same options as `createNuanceConversation`, and returns:

| Name | Type | Description |
| --- | --- | --- |
| `state` | `"connected" \| "connecting" \| "disconnected" \| "failed" \| "idle" \| "queued"` | The conversation's state; `"idle"` before the first start. |
| `error` | `Error \| null` | Why the last start or end failed, as thrown: test it with `instanceof` (`ApiError`, `MediaAccessError`, ...). Null after a start succeeds. |
| `conversation` | `Conversation \| null` | The latest conversation, for anything the hook does not cover; kept after it ends, for its id. Null before the first start. |
| `videoRef` | `(element: HTMLVideoElement \| null) => void` | Pass to a `<video>`'s `ref`: the persona's video plays there. |
| `audioRef` | `(element: HTMLAudioElement \| null) => void` | Pass to an `<audio autoPlay>`'s `ref`: the persona's voice plays there. |
| `start` | `() => Promise<void>` | Starts a conversation, ending any current one. Call it from a click. |
| `end` | `() => Promise<void>` | Ends the current conversation. |

## Session token types [#session-token-types]

The SDK also exports the shapes your server sends to and gets from [`POST /session-tokens`](/reference/api/server/create-a-session-token), for a TypeScript server.

| Name | Type | Description |
| --- | --- | --- |
| `personality?` | `SessionPersonality \| undefined` | Who the persona is in the conversation. Leave it out for the default personality. |
| `end_user_id?` | `string \| undefined` | Your own id for the person this conversation is for, such as a hash of your user id. After repeated policy violations, new conversations pause for this person only, not for your whole app. Letters, digits and `_ . : -`, up to 128 characters: never an email address or a name. |
| `interface?` | `"nuance_live" \| undefined` | The interface the conversation runs: Nuance Live, the default, whose events your page sends and receives with `conversation.sendInterfaceEvent` and `conversation.onInterfaceEvent`. Leave it out. |
| `interface_setup?` | `NuanceLiveSetup \| undefined` | Nuance Live's settings for the session, fixed by the token: who does the work the persona hands off, its own tools, and whether it sees the user's camera. Any key it doesn't list is refused with `422` `interface_setup`. |
| `expressiveness?` | `number \| undefined` | How much the persona's face and head move, from 0 to 2: lower is calmer, higher more expressive. Leave it out for 1, the persona's own tuned level. A value outside 0 to 2 is refused with `422`. |

| Name | Type | Description |
| --- | --- | --- |
| `token` | `string` | The session token, `st_…`: pass it to CreateNuanceConversationOptions.token. |
| `expires_at` | `string` | When the token stops being able to start a conversation (UTC, ISO 8601). |
| `warnings?` | `string[] \| undefined` | What to change in how you mint tokens; empty when nothing. |
