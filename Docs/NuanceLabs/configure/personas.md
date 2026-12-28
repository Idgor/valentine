# Personas (/configure/personas)

<Callout type="info">
  Mira is the one persona available today. Sam and Sonia were early personas built for the alpha, at lower quality than the new Mira, and have been retired: a request or session token that names `sam` or `sonia` is refused with a `400` ([`persona_unavailable`](/errors)). New personas are rolling out in the coming weeks.
</Callout>

The persona's face and voice come from `personality.persona_id`, in the same `personality` object as the prompt.

```json
{
  "personality": {
    "persona_id": "mira",
    "system_prompt": "You are Mira, the front-desk assistant at Riverside Library."
  }
}
```

The API has one persona, `mira`, and it is the default: a conversation that names no `persona_id` is drawn as `mira`. The id sets only how the persona looks and sounds: it is called Mira only if your prompt says so. The name you [give it](/configure/prompt#name) should suit the face.

![Mira: four stills from a live conversation, calm, smiling, laughing and talking](/images/personas/mira.jpg)
