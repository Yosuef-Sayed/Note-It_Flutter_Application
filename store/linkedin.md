# LinkedIn post (draft, not published)

Pictures: `portfolio/voice_and_ai_en.png`, `portfolio/dashboard_en.png`, `portfolio/notes_and_tasks_en.png`.

---

Two years ago I made Note It!, my first complete app: notes in folders, saved on the phone.

This is its big brother: نوتة (Nauta). A new app, written from zero around one question: can an app organize what you say without sending it anywhere?

You press record and talk. "I need to finish my Flutter project tomorrow, buy groceries on Friday, and I want to remember this idea for an app." It becomes a task for tomorrow, a shopping list for Friday and a note. The speech and language models run on the phone, in Arabic and English, with no internet.

The hard parts taught me the most:

• Small models invent things. Given a silent recording, an early version answered with four tasks nobody had mentioned. Now the model may only point at words that are really in the transcript, and plain code works out the dates.

• Writing down ten seconds of speech took 50 seconds on my test phone. The engine was processing the audio twice, once to recognize the language and once for the words. Reusing the first result brought it to 26.

• Everything works offline first. An account is optional, and connecting one asks before it moves anything: keep what is on the phone, or take what is in the account. If two phones change the same note, both texts are kept.

It also scans pages, and has a calendar, flashcards, a clock and private encrypted notes. Built with Flutter, whisper.cpp, llama.cpp, SQLite and Supabase.

Note It! stays where it is, as the place I started from.

نوتة isn't in the store yet; I'm preparing it for testing on Google Play. If you'd like to try it early, write me a message.

Portfolio: https://yousef-sayed-hafeez.vercel.app/en/work/nauta
Code: https://github.com/Yosuef-Sayed/Note-It_Flutter_Application

#Flutter #OnDeviceAI #MobileDevelopment #Supabase
