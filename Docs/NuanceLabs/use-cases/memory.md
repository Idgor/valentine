# Bring your own memory (/use-cases/memory)

Every conversation you start with the API begins fresh: the [persona](/how-a-conversation-works#terminology) keeps nothing from a user's earlier conversations. To help it remember someone, your server keeps its own notes about each user and gives them to the persona when that user's next conversation starts.

## How it works [#how]

1. Your server keys its notes by `end_user_id`, your own id for the user.
2. When it creates the token, your server puts the notes in `personality.system_prompt`, right after the lines that say who the persona is ([Your own prompt](/configure/prompt)).
3. After each conversation, your server reads what was said and adds what is worth keeping.

For the third step, your page sends the conversation's id to your server once it has one. Your server identifies the user from its own sign-in check, never from the page, and fetches what was said with [Get a transcript](/reference/api/server/get-a-transcript).

The transcript is `null` until it is written, shortly after the conversation ends, so retry with increasing delays. A conversation that ended before it got going never gets one, so stop after a few minutes.

## Example [#example]

```ts
// On your server: keep notes about each person between conversations, and give
// them to the AI persona when the person's next conversation starts.
const NUANCE_API = process.env.NUANCE_API_URL ?? "https://api.nuancelabs.ai";
const HEADERS = {
  Authorization: `Bearer ${process.env.NUANCE_API_KEY}`,
  "Content-Type": "application/json",
};

const PROMPT = `You are Mira, the front-desk assistant at Riverside Library: calm, patient and plain-spoken.
You help members with questions about their loans, holds and library cards.`;

// Stand-ins for your own database: the notes you keep about each person and
// the conversations each person's own page reported, both by `end_user_id`,
// and the conversations already folded into notes.
const notes = new Map<string, string>();
const reported = new Map<string, Set<string>>();
const folded = new Set<string>();

/** Mints a token whose persona starts out knowing your notes about `endUserId`. */
export async function mintToken(endUserId: string): Promise<string> {
  const remembered = notes.get(endUserId);
  const systemPrompt = remembered
    ? `${PROMPT}\n\nWhat you remember about this member from earlier conversations:\n${remembered}`
    : PROMPT;
  const response = await fetch(`${NUANCE_API}/session-tokens`, {
    method: "POST",
    headers: HEADERS,
    body: JSON.stringify({
      personality: { system_prompt: systemPrompt },
      end_user_id: endUserId,
    }),
  });
  if (!response.ok) {
    throw new Error(
      `Couldn't mint a token: ${response.status} ${await response.text()}`,
    );
  }
  const { token } = (await response.json()) as { token: string };
  return token;
}

/**
 * Your page sends the id of the conversation it created. Take `endUserId`
 * from your own sign-in check, never from the page. This example trusts the
 * ids your page reports: verify that each one belongs to the signed-in person
 * before you fold it.
 */
export function reportConversation(
  endUserId: string,
  conversationId: string,
): void {
  const ids = reported.get(endUserId) ?? new Set<string>();
  reported.set(endUserId, ids.add(conversationId));
}

interface Turn {
  role: "user" | "assistant";
  content: string;
}

/**
 * The conversation's turns, once its transcript is ready. A conversation that
 * ended before it started never gets one: its transcript stays null, so this
 * gives up after about 2 minutes.
 */
async function transcript(conversationId: string): Promise<Turn[]> {
  for (let wait = 2_000; ; wait *= 2) {
    const response = await fetch(
      `${NUANCE_API}/conversation/${encodeURIComponent(conversationId)}/transcript`,
      { headers: HEADERS },
    );
    if (!response.ok) {
      throw new Error(
        `Couldn't read the transcript: ${response.status} ${await response.text()}`,
      );
    }
    const body = (await response.json()) as { turns: Turn[] } | null;
    if (body !== null) {
      return body.turns;
    }
    if (wait > 64_000) {
      throw new Error(`The transcript of ${conversationId} is not ready yet`);
    }
    // Not ready yet: it is written shortly after the conversation ends.
    await new Promise((resolve) => setTimeout(resolve, wait));
  }
}

/**
 * Your own step: rewrite the notes with what is worth keeping from `turns`,
 * for example with a language model of your choice. Write them yourself,
 * short and in English, rather than pasting what was said: they go into
 * your prompt. This one only records that a conversation took place.
 */
async function updateNotes(current: string, turns: Turn[]): Promise<string> {
  const today = new Date().toISOString().slice(0, 10);
  return `${current}\n- ${today}: a conversation of ${turns.length} turns`.trim();
}

/** After a conversation ends: folds what was said into your notes about the person. */
export async function remember(
  endUserId: string,
  conversationId: string,
): Promise<void> {
  if (!reported.get(endUserId)?.has(conversationId)) {
    throw new Error(`This person's page didn't report ${conversationId}`);
  }
  if (folded.has(conversationId)) {
    return;
  }
  const turns = await transcript(conversationId);
  // Run one update at a time for each person, so that two conversations that
  // end together don't overwrite each other's notes.
  notes.set(endUserId, await updateNotes(notes.get(endUserId) ?? "", turns));
  folded.add(conversationId);
}
```

`updateNotes` here only records that a conversation took place. In your app, write the notes with your own summary step, such as a language model of your choice.

The example trusts the ids your page reports. Your server should check that each id belongs to the signed-in user, use each conversation once, and update one user's notes one conversation at a time.

## Write the notes yourself [#write]

Keep notes short, in English and in your own words, never a paste of what was said. They are part of your prompt, so the same [rules](/safety) and [length limit](/configure/prompt#write-it-for-a-voice) (see Tips for a good prompt) apply; rewrite notes that grow too long rather than cutting them off.

## Notes that don't fit the prompt [#more]

- Give the persona a [tool](/tools) that searches your notes, and answer its tool calls from your store.
- Pass along what your page learns during the conversation as `session.thinking.append` lines ([Direct the persona live](/talk#appends)).
