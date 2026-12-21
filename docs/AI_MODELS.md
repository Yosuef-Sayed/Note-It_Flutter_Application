# On-device AI models

No model is bundled. Users download models in **Settings → On-device AI**. Files come from Hugging Face, pinned to a repository commit, and are verified by exact byte size and SHA-256 before use (`.part` → verify → atomic rename). Verified on 2026-12-19 with `tool/verify_model_catalog.py`.

## Speech (whisper.cpp, MIT) — multilingual only

| Label | File | Size | Est. peak RAM |
|---|---|---|---|
| Lightweight | ggml-tiny-q5_1.bin | 32.2 MB | 220 MB |
| Lightweight | ggml-tiny-q8_0.bin | 43.5 MB | 240 MB |
| Balanced | ggml-base-q5_1.bin | 59.7 MB | 320 MB |
| Balanced | ggml-base-q8_0.bin | 81.8 MB | 350 MB |
| Balanced | ggml-small-q5_1.bin | 190.1 MB | 620 MB |
| Balanced | ggml-small-q8_0.bin | 264.5 MB | 720 MB |
| High accuracy | ggml-medium-q5_0.bin | 539.2 MB | 1350 MB |
| High accuracy | ggml-large-v3-turbo-q5_0.bin | 574.0 MB | 1500 MB |

English-only `.en` variants are excluded because they cannot transcribe Arabic.

## Organizer (llama.cpp via llamadart, Apache-2.0 Qwen)

| Label | File | Size | Est. peak RAM (ctx 2048) |
|---|---|---|---|
| Lightweight | Qwen3-0.6B-Q8_0.gguf | 639 MB | 1100 MB |
| Balanced | qwen2.5-1.5b-instruct-q4_k_m.gguf | 1.12 GB | 1450 MB |
| Balanced | Qwen3-1.7B-Q8_0.gguf | 1.83 GB | 2350 MB |
| High accuracy | Qwen3-4B-Q4_K_M.gguf | 2.50 GB | 3050 MB |

Excluded: Qwen2.5-3B (non-commercial "Qwen Research" license), Gemma (gated download requiring account acceptance).

## Compatibility policy — `device_profile.dart`

- Budget = physical RAM × 0.30 (Android), × 0.18 (Android low-RAM devices), × 0.33 (iOS); 32-bit processes capped at 900 MB.
- A model whose estimated **peak** exceeds the budget is shown as "Too large for this device" and cannot be downloaded.
- "Recommended" = best model fitting within 75 % of the budget (Whisper Small needs ≥ ~6 GB phones, Large-v3 Turbo ≥ ~10 GB).
- Before every load the app re-reads live available memory (Android `ActivityManager.MemoryInfo.availMem`, iOS `os_proc_available_memory`) and refuses if peak × 1.15 doesn't fit; the capture stays queued.
- RAM figures are conservative planning estimates (weights + KV cache + compute buffers), not guarantees. They should be re-measured per release on reference devices.

## Pipeline

`recorded → transcribing → transcribed → analyzing → completed` (or `needsModel` / `failed`). Audio is recorded as 16 kHz mono WAV (whisper's native format). The organizer is constrained to `organizerSchema` and validated by `OrganizerValidator`: dates are recomputed from quoted phrases that must appear in the transcript; control/bidi-override characters are stripped; malformed output becomes a note.
