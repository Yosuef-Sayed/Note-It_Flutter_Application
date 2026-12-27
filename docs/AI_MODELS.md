# On-device AI models

Nothing is bundled with the app. People download models in **Settings → On-device AI** and see only simple choices: three for speech, three for the organizer, three for the scanner. Everything below runs on the phone; there is no online fallback.

The catalog is [model_catalog.dart](../lib/features/model_management/model_catalog.dart). Every file is pinned to a commit on Hugging Face and checked for its exact size and SHA-256 before it is used. `python3 tool/verify_model_catalog.py` compares the catalog with Hugging Face, and checks that each file downloads without an account and can be resumed (last run 2026-12-27: 15 files, 0 wrong).

## Speech (whisper.cpp)

| Choice | Files | Download | Memory |
|---|---|---|---|
| Light | Whisper Small q5_1 | 190 MB | 620 MB |
| Balanced | Whisper Large V3 Turbo q5_0 | 574 MB | 1500 MB |
| Accurate | Whisper Large V3 q5_0 | 1.08 GB | 2100 MB |

All are multilingual; the English-only `.en` models can't hear Arabic. Each choice also installs Silero VAD (0.9 MB), which skips silence, the main cause of invented sentences. Light and Balanced show a short note that mistakes are more likely.

## Organizer (llama.cpp)

One download installs two models: an Arabic one and an English one. They are never in memory together.

| Choice | Arabic | English | Download | Memory |
|---|---|---|---|---|
| Light | Jais 3 0.9B Q4_K_M | Qwen3 0.6B Q8_0 | 1.31 GB | 1250 MB |
| Balanced | Gemma 4 E2B Q4_0 | Qwen3 1.7B Q8_0 | 4.68 GB | 2600 MB |
| Accurate | Nile-Chat 4B Q4_K_M | Qwen3 4B Q4_K_M | 4.99 GB | 3350 MB |

Correct answers in our own cases ([organizer_cases.dart](../tool/bench/organizer_cases.dart)), run with the app's prompt, grammar and checks. The second set was written after the prompt and the rules were finished.

| Model | First set (40) | Second set (35) | English only (28) |
|---|---|---|---|
| Jais 3 0.9B | 37 | 31 | 26 |
| Qwen3 0.6B | 31 | 26 | 22 |
| Gemma 4 E2B | 38 | 32 | 27 |
| Qwen3 1.7B | 35 | 30 | 24 |
| Nile-Chat 4B | 40 | 32 | – |
| Qwen3 4B | 38 | 32 | 27 |

In the first two choices the Arabic model therefore also sorts English recordings (`arabicSortsAll`); the English one does the English writing tools.

The model never decides alone. It may only quote what was said: each item needs a quote that is really in the transcript, dates are worked out by the app from the quoted words, and an answer that breaks the rules is dropped. An unusable transcript never reaches the model.

## Scanner (llama.cpp, vision)

| Choice | Writes the text | Reads the picture | Download | Memory |
|---|---|---|---|---|
| Light | Nuqta Arabic OCR 0.8B Q4_K_M | Qwen3.5 0.8B vision Q8 | 676 MB | 1270 MB |
| Balanced | the same file | Nuqta 0.8B vision f16 | 765 MB | 1380 MB |
| Accurate | Nuqta Arabic OCR 4B Q4_K_M | Qwen3.5 4B vision Q8 | 3.27 GB | 3950 MB (estimate) |

Someone who has Light downloads only 205 MB more for Balanced.

Mistakes on our test pages (Mac, the same files as on the phone). Printed: ten pages with Arabic, English, mixed text, lists and tables. Handwritten: seven small Arabic samples, so take these as a ranking, not a promise.

| Model | Printed: letters / words wrong | Handwritten: letters / words wrong |
|---|---|---|
| **Nuqta 0.8B Q4 + Q8 picture reader** | 1.1 % / 3.3 % | 28.8 % / 59.8 % |
| **Nuqta 0.8B Q4 + f16 picture reader** | 0.8 % / 2.9 % | 15.7 % / 39.4 % |
| Nuqta 0.8B Q8 + f16 picture reader | 1.0 % / 3.0 % | 15.9 % / 39.1 % |
| **Nuqta 4B Q4 + Q8 picture reader** | 1.4 % / 2.7 % | 13.0 % / 28.7 % |
| Nuqta 4B Q4 + f16 picture reader | 1.2 % / 2.9 % | 11.3 % / 25.1 % |
| Arabic-English handwritten OCR v3 (3B) | 7.1 % / 15.3 % | 10.7 % / 28.3 % |
| Qari-OCR 2B | 10.0 % / 14.2 % | – |
| Qwen3.5 2B | 21.1 % / 27.1 % | 34.2 % / 75.3 % |
| Arabic-Qwen3.5-OCR v4 | 53.6 % / 81.5 % | 27.2 % / 55.3 % |

Also tried and dropped: Arabic-GLM-OCR v2, PaddleOCR-VL and Qwen3-VL 2B. Handwriting is hard for all of them, which is why the text is always shown for correction before anything is saved.

## Measured on a phone

Oppo CPH2687: Snapdragon 680, 8 GB, a slow processor by today's standards. Memory is the highest the whole app reached, including parts of the model file the system can drop at any time.

| Model | First result | Later results | Peak |
|---|---|---|---|
| Jais 3 0.9B | 40 s | 6–8 s | 1374 MB |
| Qwen3 0.6B | 18 s | 5–9 s | 2061 MB |
| Gemma 4 E2B | 29 s | 9–15 s | 3265 MB |
| Qwen3 1.7B | – | 16–29 s | 4014 MB |
| Scanner Light, one article page | 33 s | same | 1136 MB |
| Scanner Balanced, one article page | 44 s | same | 1234 MB |

Speech, in the app, for two recordings of about ten seconds in Egyptian Arabic:

| Choice | Time | Words |
|---|---|---|
| Light (Small) | 26 s and 32 s | Several slips. «كمان ٣ أيام» was heard as «وكما انت لا تأيام», so that task got no date. |
| Balanced (Large V3 Turbo) | 141 s for one recording | One slip in 16 words («لبني» for «لبن و») |

Whisper always works through half a minute at a time, so a five-second recording takes about as long as a twenty-five-second one. With automatic language detection the engine used to do the first half minute twice; [our copy of it](../third_party/whisper_ggml/README.md) doesn't, which halved the time of Light from 50–86 s. On this phone the app recommends Light and marks Balanced as slow.

From the end of a recording to finished tasks, Light took 46–49 s in all.

The Accurate choices were not run on a phone: this one doesn't have the memory. The app doesn't offer them there.

## Which choices a phone is offered

[device_profile.dart](../lib/features/model_management/device_profile.dart)

- **Before a download:** the memory in the tables must fit in a share of the phone's RAM: 32 % on Android phones under 5 GB, 34 % under 7 GB, 37 % above, 18 % on phones Android calls low-memory, 36 % on iPhone. 32-bit phones stop at 900 MB. What doesn't fit is marked too large and can't be downloaded or selected.
- **Recommended** is the best choice that fits and that the processor handles well: without dot-product instructions Light, with them Balanced, with matrix instructions Accurate. A larger one that fits is marked slow.
- **Before every load** the app asks how much memory is free now and needs the model's figure plus 10 %. If it isn't there, the work waits and nothing is lost.
- Two large models are never in memory at once ([ai_gate.dart](../lib/features/ai_assistant/ai_gate.dart)).

This makes a crash unlikely, not impossible: another app can take memory while a model runs. Recordings and scans are saved before a model is loaded.

## Licences

Whisper and Silero: MIT. Qwen, Nuqta, Jais and Gemma 4: Apache-2.0. Nile-Chat 4B is built on an earlier Gemma and follows the [Gemma Terms of Use](https://ai.google.dev/gemma/terms); the app links to them. All of these allow commercial use. The app lists every model with its licence under **Model names and licences**.
