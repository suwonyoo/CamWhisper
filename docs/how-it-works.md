# How CamWhisper picks a cue

The model proposes words in order. CamWhisper decides which ones can appear and when. The app uses the microphone and the selected speech recognizer. It does not need camera access.

[Watch the 35-second demo](https://github.com/suwonyoo/CamWhisper/releases/latest/download/CamWhisper-Demo-4K.mp4). The selection sequence starts at 0:16 and the language comparison starts at 0:22.

## One phrase, two sessions

We supplied *“The ability to bounce back…”* to Apple Intelligence twice, changing the session notes. These are the four suggestions in the order the app received and retained them.

| Session notes | First | Second | Third | Fourth |
| --- | --- | --- | --- | --- |
| Our first launch failed. We regrouped and tried again. | **resilience** | adaptability | recovery | elasticity |
| Testing how rubber balls return to their original shape. | **elasticity** | flexibility | rigidity | resilience |

The animation condenses the notes and uses short English definitions for readability. The language comparison shows separate preview settings. Choose **Meaning language** before starting a session. Wording and ordering vary by model, transcript and settings.

## From speech to the camera

1. **Transcribe.** The recognizer revises its current text as you speak. A separate [voice activity detector](../Textream/Textream/VoiceActivityDetector.swift) tracks the last time the microphone detected speech. A changed transcript cancels the previous request and clears its cues.
2. **Prepare.** For automatic AI suggestions, the app waits for at least 350 ms of unchanged text and at least 1.6 seconds between requests. An unfinished phrase can trigger a request while you are still speaking. The app skips automatic requests that end in sentence-final punctuation.
3. **Provide context.** The model receives up to 480 characters of the current transcript, the first 1,200 characters of session notes, 600 characters of optional vocabulary and up to three matching file excerpts. A word can be suggested even if it never appears in your vocabulary.
4. **Rank and filter.** The model orders candidates by relevance to the latest speech. The app preserves that order. It skips empty, duplicate, oversized and already-spoken strings. Automatic suggestions also skip cues shown in the previous 12 seconds.
5. **Display.** By default, after two seconds of silence, the app can show up to four cues for up to four seconds. Speech, a correction or an expired display window clears them. If no candidate survives, the overlay stays clear. **⇧⌘J** requests a cue immediately and bypasses the pause, punctuation and repeat timer.

The app limits ordinary cues to four words and 32 characters. Optional thought cues allow up to ten words and 55 characters. Definitions are parsed separately, so their text does not affect filtering.

### What gets filtered?

In another sample response the model returned `resilience`, `recovery`, `bounce back` and `adaptability`. The phrase already contained *bounce back*, so it was dropped. If *recovery* was also shown five seconds ago, the remaining automatic cues would be **resilience** and **adaptability**.

### How are attachments searched?

CamWhisper indexes extracted text on your Mac. It splits passages at line breaks and common sentence endings, keeps up to 600 characters per passage and removes duplicate passages. It compares the last 28 eligible transcript words with passage words, ignoring case, short words and common English fillers.

A passage gets one point per distinct matching keyword. The highest three positive matches are used, with ties resolved by file name and passage order. These scores select **excerpts only**. Candidate words have no app-generated confidence percentages. Matching works best in text with word boundaries. A matching passage can still contain unrelated details.

### What if I skip AI?

**Prepared terms** uses your entries in order with the same display filters. Enter `grit | keep trying` to provide a meaning. There is no automatic translation of prepared terms. If the selected AI provider reports an error, the app can fall back to the supplied vocabulary. With no vocabulary, you can still use captions.

## Read the code

- [Conversation timing and prompts](../Textream/Textream/Conversation.swift)
- [Attachment matching, cue filtering and definitions](../Textream/Textream/CueEngine.swift)
- [Model requests](../Textream/Textream/ConversationAI.swift)
- [Regression examples](../Tests/Cues/main.swift)
- [Data handling](../PRIVACY.md)
