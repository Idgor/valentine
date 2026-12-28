# JavaScript SDK (/js-sdk)

`@nuancelabs/js-sdk` runs a conversation in a web page. It creates the conversation, connects the call with the user's microphone and camera, and sends and receives [events](/how-a-conversation-works#terminology) for you. The [Quickstart](/quickstart) builds a first page with it, and the [reference](/reference/js-sdk) lists its whole API.

```bash
npm install @nuancelabs/js-sdk
```

The SDK is below 1.0, so a new minor version (0.x) can change its API, while a patch only fixes bugs. `npm install` saves a version range that takes patches but not new minor versions.

<Callout type="info">
  The SDK is for web pages. For a native app, see [Native apps](/native-apps). The API and events are the same.
</Callout>

## What it needs [#what-it-needs]

- A secure page: `https`, or `localhost` while you develop. Browsers only allow the microphone and camera on secure pages.
- A browser with WebRTC, which handles the call's audio and video. Safari needs version 16 or newer.
- A bundler, or another way to load ES modules. The package has no CommonJS build.

Once per call, the SDK tells Nuance how long each step of the call's start took (for example, the room joined, or the persona in view) and how the start ended. It sends only those times, to the same address as its other requests, and nothing the user said or showed.

## Start a conversation [#start-a-conversation]

Create a conversation with `createNuanceConversation`, giving it a `token` function that asks your server for a [session token](/how-a-conversation-works#setup). The SDK calls it each time it starts a conversation, and never sees your API key.

The camera is on by default, so the browser asks for it. Pass `mediaDevices: { cameraEnabled: false }` to start without it; `conversation.user.enableVideo()` turns it on later. To keep the persona from using the camera at all, set `interface_setup.video.input.camera` to `false` when you [configure the conversation](/configure).

The call doesn't wait for the microphone or camera: the state can become `connected` before they are on. Each one turns on as soon as it opens, and `tracks-changed`, `microphone-changed` and `camera-changed` tell you when, so read `conversation.user`'s tracks on those events, not just once after `connect()`.

`createNuanceConversation` also takes `timezone` (from 0.45.0, not on npm yet; npm has 0.44.0, which sends the browser's time zone automatically: pass an IANA time zone such as `"Europe/London"` or a function returning one if you want the persona to know the user's local date and time; leave it out for no clock context, and unrecognized values are ignored by the server), `maxSessionSeconds` ([Time limit](/limits#time-limit)), `videoCapture` for the camera's size, and `mediaDevices.cameraFacing` (`"user"` or `"environment"`). The [reference](/reference/js-sdk) lists every option.

## Track the call [#follow-the-conversation]

`conversation.onChange` tells you how the call is going, from connecting to ending.

| Event | What happened |
| --- | --- |
| `state-changed` | The call's `state` changed: `connecting`, `queued` (Nuance was busy, and the SDK is waiting to try again), `connected`, `disconnected` or `failed`. |
| `session-created` | The conversation was created. `conversation.id` is its id. |
| `avatar-preparing` | The persona is getting ready, which can take up to about half a minute. |
| `tracks-changed` | The persona's video or audio arrived or changed. Attach them to your page. |
| `avatar-ready` | The first frame of the persona's video reached the page. |
| `avatar-presented` | The persona is in view. If you want it to speak first, send `response.create` now. |
| `speaking-changed` | The user or the persona started or stopped speaking. |
| `time-remaining` | How much time the conversation has left, if it has a time limit. |
| `network-changed` | The connection is `good`, `poor` or `lost`. |
| `join-slow` | The call still hasn't connected after 10 seconds. Tell the user it's still trying; a VPN or privacy setting can block calls. |
| `link-poor` | The connection has been poor for a while. You might offer to end the call. |
| `mic-silent-changed` | The microphone is on but no sound is getting through (`silent: true`), or sound is back. |
| `microphone-changed`, `camera-changed` | The microphone or camera turned on, or the user switched it. |
| `media-failed` | The microphone couldn't be opened after the call connected. `error` is a `MediaAccessError`. The call stays up with the microphone off: tell the user, then call `user.unmuteAudio()` to try again, or end the call. |
| `session-ended` | The conversation is over; `reason` says why. The SDK hangs up and turns off the microphone and camera. |

### When the persona counts as in view [#when-the-persona-counts-as-in-view]

`startOn` sets when `avatar-presented` happens:

- `"first-frame"` (the default): as soon as the first frame arrives. The video can look soft for the first few seconds.
- `"full-quality"`: once the video is at full quality, or after about 12 seconds. Hide the persona until then.

## Events and tools [#events-and-tools]

- `conversation.onInterfaceEvent` gives you each event the persona sends ([Follow the conversation](/follow)). Set it up before `connect()`, so you don't miss `session.started`.
- `conversation.sendInterfaceEvent` sends an event ([Direct the persona live](/talk)), and `conversation.append` is a shortcut for appends.
- `onToolCall`, `sendToolResult` and `setTools` handle your tools ([Tools](/tools#run-a-call-with-the-sdk) has an example).

## Handle errors [#handle-errors]

`connect()` fails with an error when the conversation can't start. Check which kind of error it is with `instanceof`, not by reading its message.

| Error | When |
| --- | --- |
| `ApiError` | The API refused; `status` and `code` say why ([Errors](/errors#starting-a-conversation)). |
| `ActiveSessionError` | Too many conversations at once. End one from your server first. |
| `MediaAccessError` | The microphone couldn't be opened; `device` and `reason` say which and why. A microphone that fails after the call connected comes as the `media-failed` event instead. |
| `PolicyCurfewError` | New conversations for this user are paused after repeated policy violations. |
| `LegalRequiredError` | The account that made your API key hasn't accepted the agreements. |
| `MaintenanceError` | Nuance is under maintenance; its message is safe to show. |
| `WebRTCUnavailableError` | WebRTC is turned off in this browser. Ask the user to turn it on or use another browser. |
| `JoinTimeoutError` | The call didn't connect within a minute, usually because a VPN or privacy extension blocks calls. |

When Nuance is busy, the SDK tries again a few times on its own. If it still can't start, `connect()` fails, and you can let the user try again.

## React [#react]

`@nuancelabs/js-sdk/react` has a hook that runs one conversation in a component.

```tsx
// In a React app: one conversation in a component, with the SDK's hook.
import { useNuanceConversation } from "@nuancelabs/js-sdk/react";

async function fetchToken(): Promise<string> {
  const response = await fetch("/api/nuance-token", { method: "POST" });
  if (!response.ok) throw new Error(await response.text());
  return ((await response.json()) as { token: string }).token;
}

export function AvatarCall() {
  const { state, error, videoRef, audioRef, start, end } =
    useNuanceConversation({ token: fetchToken });
  const live = state === "connecting" || state === "connected";

  return (
    <div>
      <video ref={videoRef} autoPlay playsInline />
      <audio ref={audioRef} autoPlay />
      {live ? (
        <button type="button" onClick={end}>
          Hang up
        </button>
      ) : (
        <button type="button" onClick={start}>
          Start
        </button>
      )}
      {error && <p>Couldn't start the conversation.</p>}
    </div>
  );
}
```

`start()` starts a conversation, ending any current one, and `end()` ends it. For anything the hook doesn't cover, such as `onInterfaceEvent`, use `conversation`, the current conversation. The hook hangs up when the conversation ends or the component unmounts.
