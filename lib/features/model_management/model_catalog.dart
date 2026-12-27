/// Catalog of downloadable on-device models.
///
/// People choose between three options for each feature. An option is made of
/// one or more parts (files) that are downloaded, checked and removed
/// together, so nobody has to know that the organizer uses one model for
/// Arabic and another for English.
///
/// Every part is pinned to a repository commit, with its exact size and
/// SHA-256 (the LFS object id) from the Hugging Face API, so the bytes behind
/// a URL can never change under a recorded checksum. Nothing here is bundled
/// with the app.
library;

enum ModelKind { speech, organizer, scanner }

enum ModelTier { low, mid, high }

enum PartRole {
  /// The model itself. For the organizer: English and everything not Arabic.
  main,

  /// The organizer's Arabic half: Egyptian, standard, mixed and Arabizi.
  arabic,

  /// Turns a page into something the scanner's main model can read.
  vision,

  /// Tells speech from silence, so silence isn't "transcribed".
  voiceActivity,
}

class ModelPart {
  const ModelPart({
    required this.id,
    required this.role,
    required this.label,
    required this.repo,
    required this.revision,
    required this.remotePath,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.peakRamMb,
    required this.license,
    this.terms,
  });

  final String id;
  final PartRole role;

  /// Name and version, for the "About these models" line and the licences.
  final String label;
  final String repo;
  final String revision;
  final String remotePath;

  /// Name on disk. Unique in the catalog.
  final String fileName;
  final int sizeBytes;
  final String sha256;

  /// Peak memory while running, measured with the app's own settings (see
  /// docs/AI_MODELS.md) and rounded up.
  final int peakRamMb;
  final String license;

  /// Conditions the person accepts by using the model, where its licence asks
  /// for them to be shown.
  final String? terms;

  Uri get url => Uri.parse('https://huggingface.co/$repo/resolve/$revision/$remotePath');
}

class ModelOption {
  const ModelOption({
    required this.id,
    required this.kind,
    required this.tier,
    required this.parts,
    this.arabicSortsAll = false,
  });
  final String id;
  final ModelKind kind;
  final ModelTier tier;
  final List<ModelPart> parts;

  /// The Arabic half also sorts English recordings, because it does that
  /// better than the English half (measured, see docs/AI_MODELS.md). The
  /// English half still does the English writing tools.
  final bool arabicSortsAll;

  int get sizeBytes => parts.fold(0, (a, p) => a + p.sizeBytes);

  /// The organizer's two halves are never in memory together: a recording
  /// goes to one of them. The scanner needs both of its parts at once.
  int get peakRamMb => kind == ModelKind.scanner
      ? parts.fold(0, (a, p) => a + p.peakRamMb)
      : parts.fold(0, (a, p) => p.peakRamMb > a ? p.peakRamMb : a);

  ModelPart? part(PartRole role) {
    for (final p in parts) {
      if (p.role == role) return p;
    }
    return null;
  }

  ModelPart get main => part(PartRole.main)!;
}

// ------------------------------------------------------------------ speech

const _whisperRepo = 'ggerganov/whisper.cpp';
const _whisperRev = '5359861c739e955e79d9a303bcbc70fb988958b1';

const _vad = ModelPart(
  id: 'silero-vad-v6.2.0',
  role: PartRole.voiceActivity,
  label: 'Silero VAD 6.2',
  repo: 'ggml-org/whisper-vad',
  revision: '9ffd54a1e1ee413ddf265af9913beaf518d1639b',
  remotePath: 'ggml-silero-v6.2.0.bin',
  fileName: 'ggml-silero-v6.2.0.bin',
  sizeBytes: 885098,
  sha256: '2aa269b785eeb53a82983a20501ddf7c1d9c48e33ab63a41391ac6c9f7fb6987',
  peakRamMb: 5,
  license: 'MIT',
);

/// Multilingual models only: the English-only `.en` ones can't hear Arabic.
const speechOptions = <ModelOption>[
  ModelOption(
    id: 'speech-low',
    kind: ModelKind.speech,
    tier: ModelTier.low,
    parts: [
      ModelPart(
        id: 'whisper-small-q5_1',
        role: PartRole.main,
        label: 'Whisper Small',
        repo: _whisperRepo,
        revision: _whisperRev,
        remotePath: 'ggml-small-q5_1.bin',
        fileName: 'ggml-small-q5_1.bin',
        sizeBytes: 190085487,
        sha256: 'ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb',
        peakRamMb: 620,
        license: 'MIT',
      ),
      _vad,
    ],
  ),
  ModelOption(
    id: 'speech-mid',
    kind: ModelKind.speech,
    tier: ModelTier.mid,
    parts: [
      ModelPart(
        id: 'whisper-large-v3-turbo-q5_0',
        role: PartRole.main,
        label: 'Whisper Large V3 Turbo',
        repo: _whisperRepo,
        revision: _whisperRev,
        remotePath: 'ggml-large-v3-turbo-q5_0.bin',
        fileName: 'ggml-large-v3-turbo-q5_0.bin',
        sizeBytes: 574041195,
        sha256: '394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2',
        peakRamMb: 1500,
        license: 'MIT',
      ),
      _vad,
    ],
  ),
  ModelOption(
    id: 'speech-high',
    kind: ModelKind.speech,
    tier: ModelTier.high,
    parts: [
      ModelPart(
        id: 'whisper-large-v3-q5_0',
        role: PartRole.main,
        label: 'Whisper Large V3',
        repo: _whisperRepo,
        revision: _whisperRev,
        remotePath: 'ggml-large-v3-q5_0.bin',
        fileName: 'ggml-large-v3-q5_0.bin',
        sizeBytes: 1081140203,
        sha256: 'd75795ecff3f83b5faa89d1900604ad8c780abd5739fae406de19f23ecd98ad1',
        peakRamMb: 2100,
        license: 'MIT',
      ),
      _vad,
    ],
  ),
];

// --------------------------------------------------------------- organizer

const _qwenSmall = ModelPart(
  id: 'qwen3-0.6b-q8_0',
  role: PartRole.main,
  label: 'Qwen3 0.6B',
  repo: 'Qwen/Qwen3-0.6B-GGUF',
  revision: '23749fefcc72300e3a2ad315e1317431b06b590a',
  remotePath: 'Qwen3-0.6B-Q8_0.gguf',
  fileName: 'Qwen3-0.6B-Q8_0.gguf',
  sizeBytes: 639446688,
  sha256: '9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031',
  peakRamMb: 1250,
  license: 'Apache-2.0',
);

const _qwenMid = ModelPart(
  id: 'qwen3-1.7b-q8_0',
  role: PartRole.main,
  label: 'Qwen3 1.7B',
  repo: 'Qwen/Qwen3-1.7B-GGUF',
  revision: '90862c4b9d2787eaed51d12237eafdfe7c5f6077',
  remotePath: 'Qwen3-1.7B-Q8_0.gguf',
  fileName: 'Qwen3-1.7B-Q8_0.gguf',
  sizeBytes: 1834426016,
  sha256: '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a',
  peakRamMb: 2550,
  license: 'Apache-2.0',
);

const _qwenLarge = ModelPart(
  id: 'qwen3-4b-q4_k_m',
  role: PartRole.main,
  label: 'Qwen3 4B',
  repo: 'Qwen/Qwen3-4B-GGUF',
  revision: 'bc640142c66e1fdd12af0bd68f40445458f3869b',
  remotePath: 'Qwen3-4B-Q4_K_M.gguf',
  fileName: 'Qwen3-4B-Q4_K_M.gguf',
  sizeBytes: 2497280256,
  sha256: '7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5',
  peakRamMb: 3350,
  license: 'Apache-2.0',
);

/// Understands Egyptian and standard Arabic, mixed sentences and Arabizi far
/// better than a Qwen of the same size. See docs/AI_MODELS.md for the numbers.
const _jaisSmall = ModelPart(
  id: 'jais3-0.9b-q4_k_m',
  role: PartRole.arabic,
  label: 'Jais 3 0.9B',
  repo: 'IFM/Jais-3-0.9B-GGUF',
  revision: 'f8a89a2434489e7de33ef3d21e2d0949424f396d',
  remotePath: 'Jais-3-0.9B-Q4_K_M.gguf',
  fileName: 'Jais-3-0.9B-Q4_K_M.gguf',
  sizeBytes: 666192384,
  sha256: 'e56a4b769c397a1fd2620cf1eec94513debb1664092d0dfad4af01083c2ac3b0',
  peakRamMb: 1250,
  license: 'Apache-2.0',
);

/// Same purpose as [_jaisSmall], for phones with 8 GB and more.
///
/// The engine rearranges the weights for ARM as it loads them: 1.7 GB of its
/// own memory. The file behind it is mapped, so the system takes those pages
/// back when it needs them (3.0 GB resident at the peak, 1.7 GB while
/// answering, at the same speed).
const _gemmaMid = ModelPart(
  id: 'gemma-4-e2b-q4_0',
  role: PartRole.arabic,
  label: 'Gemma 4 E2B',
  repo: 'ggml-org/gemma-4-E2B-it-GGUF',
  revision: '2a8538c2e2d4687953a86c422c7c623cfd022880',
  remotePath: 'gemma-4-E2B-it-Q4_0.gguf',
  fileName: 'gemma-4-E2B-it-Q4_0.gguf',
  sizeBytes: 2841481184,
  sha256: '8e30dff3ac4c8434c49a7036fa15564bdbb6044e42bf04550bf1a096ad7e6a52',
  peakRamMb: 2600,
  license: 'Apache-2.0',
);

/// Trained on Egyptian Arabic, in Arabic and Latin letters.
const _nileLarge = ModelPart(
  id: 'nile-chat-4b-q4_k_m',
  role: PartRole.arabic,
  label: 'Nile-Chat 4B',
  repo: 'mradermacher/Nile-Chat-4B-GGUF',
  revision: '3e4cf41e8a0cd6292831f09afef27644125c26fa',
  remotePath: 'Nile-Chat-4B.Q4_K_M.gguf',
  fileName: 'Nile-Chat-4B.Q4_K_M.gguf',
  sizeBytes: 2489894752,
  sha256: '9ab2de4f11195f5cb0e106403cf20a39785728aa12d9418b7a939b6df27e61d2',
  peakRamMb: 3350,
  license: 'Gemma Terms of Use',
  terms: 'https://ai.google.dev/gemma/terms',
);

const organizerOptions = <ModelOption>[
  ModelOption(
    id: 'organizer-low',
    kind: ModelKind.organizer,
    tier: ModelTier.low,
    parts: [_qwenSmall, _jaisSmall],
    arabicSortsAll: true,
  ),
  ModelOption(
    id: 'organizer-mid',
    kind: ModelKind.organizer,
    tier: ModelTier.mid,
    parts: [_qwenMid, _gemmaMid],
    arabicSortsAll: true,
  ),
  ModelOption(id: 'organizer-high', kind: ModelKind.organizer, tier: ModelTier.high, parts: [_qwenLarge, _nileLarge]),
];

// ----------------------------------------------------------------- scanner

const _nuqtaRepo = 'SalahALHaismawi/Nuqta-Arabic-OCR-0.8B-GGUF';
const _nuqtaRev = '65f1372ac46f891145b453606af0659fd87e5913';

const _nuqtaSmall = ModelPart(
  id: 'nuqta-0.8b-q4_k_m',
  role: PartRole.main,
  label: 'Nuqta Arabic OCR 0.8B',
  repo: _nuqtaRepo,
  revision: _nuqtaRev,
  remotePath: 'nuqta-ocr-0.8b-Q4_K_M.gguf',
  fileName: 'nuqta-ocr-0.8b-Q4_K_M.gguf',
  sizeBytes: 559595520,
  sha256: 'e68f6da1531330fa499e30f4b8d240936299ee6e1e2865dd01aa8ec482960f07',
  peakRamMb: 1080,
  license: 'Apache-2.0',
);

/// One family of models, trained on printed and handwritten Arabic pages and
/// good with English. The others we tried read Arabic worse, or lost whole
/// lines (see docs/AI_MODELS.md).
///
/// The first two share the model that writes the text. What makes the second
/// better with handwriting is the more exact picture reader.
const scannerOptions = <ModelOption>[
  ModelOption(
    id: 'scanner-low',
    kind: ModelKind.scanner,
    tier: ModelTier.low,
    parts: [
      _nuqtaSmall,
      // Nuqta kept the picture reader of the model it was made from, so the
      // smaller file of that one fits.
      ModelPart(
        id: 'qwen3.5-0.8b-vision-q8_0',
        role: PartRole.vision,
        label: 'Qwen3.5 0.8B vision',
        repo: 'ggml-org/Qwen3.5-0.8B-GGUF',
        revision: '1c0b5292de5ccd62235595d1557c0d70d46c3d9d',
        remotePath: 'mmproj-Qwen3.5-0.8B-Q8_0.gguf',
        fileName: 'mmproj-Qwen3.5-0.8B-Q8_0.gguf',
        sizeBytes: 115923616,
        sha256: '6c956be1be0cedf25f0c0452c0ec3d084608a5207ffca064f28ced88ace4d84d',
        peakRamMb: 190,
        license: 'Apache-2.0',
      ),
    ],
  ),
  ModelOption(
    id: 'scanner-mid',
    kind: ModelKind.scanner,
    tier: ModelTier.mid,
    parts: [
      _nuqtaSmall,
      ModelPart(
        id: 'nuqta-0.8b-vision-f16',
        role: PartRole.vision,
        label: 'Nuqta Arabic OCR 0.8B vision',
        repo: _nuqtaRepo,
        revision: _nuqtaRev,
        remotePath: 'nuqta-ocr-0.8b-mmproj-f16.gguf',
        fileName: 'nuqta-ocr-0.8b-mmproj-f16.gguf',
        sizeBytes: 204986688,
        sha256: 'ca24aaf3a572147676411ba661f754eeadb66aa1daf8d133dc001e556370ed41',
        peakRamMb: 300,
        license: 'Apache-2.0',
      ),
    ],
  ),
  ModelOption(
    id: 'scanner-high',
    kind: ModelKind.scanner,
    tier: ModelTier.high,
    parts: [
      ModelPart(
        id: 'nuqta-4b-q4_k_m',
        role: PartRole.main,
        label: 'Nuqta Arabic OCR 4B',
        repo: 'SalahALHaismawi/Nuqta-Arabic-OCR-4B-GGUF',
        revision: '4b464825e9cd34d0a03de04d9905136f8f3d0401',
        remotePath: 'nuqta-ocr-4b-Q4_K_M.gguf',
        fileName: 'nuqta-ocr-4b-Q4_K_M.gguf',
        sizeBytes: 2899676000,
        sha256: 'f404e54dbedd6984058b512c5401fa3288b3debf14f4213cd1bc2ce31e961e5e',
        peakRamMb: 3500,
        license: 'Apache-2.0',
      ),
      ModelPart(
        id: 'qwen3.5-4b-vision-q8_0',
        role: PartRole.vision,
        label: 'Qwen3.5 4B vision',
        repo: 'ggml-org/Qwen3.5-4B-GGUF',
        revision: '8d43d974efc48399cb58957ad49c8b26bf5a109c',
        remotePath: 'mmproj-Qwen3.5-4B-Q8_0.gguf',
        fileName: 'mmproj-Qwen3.5-4B-Q8_0.gguf',
        sizeBytes: 366894560,
        sha256: '5a5ba634d46f9888599963bfc52194eadf099e1efdbee46d71957d911cf62654',
        peakRamMb: 450,
        license: 'Apache-2.0',
      ),
    ],
  ),
];

// ----------------------------------------------------------------- lookups

const allOptions = [...speechOptions, ...organizerOptions, ...scannerOptions];

List<ModelOption> optionsOf(ModelKind k) => switch (k) {
  ModelKind.speech => speechOptions,
  ModelKind.organizer => organizerOptions,
  ModelKind.scanner => scannerOptions,
};

ModelOption? optionById(String? id) {
  for (final o in allOptions) {
    if (o.id == id) return o;
  }
  return null;
}

/// Every distinct file (a part may belong to several options).
final List<ModelPart> allParts = {
  for (final o in allOptions)
    for (final p in o.parts) p.id: p,
}.values.toList();

ModelPart? partById(String? id) {
  for (final p in allParts) {
    if (p.id == id) return p;
  }
  return null;
}

/// A model an earlier version offered. It isn't offered or used any more,
/// but its file may still be on the device. The person decides when to free
/// the space; nothing is removed for them.
class RetiredModel {
  const RetiredModel(this.id, this.label, this.fileName);
  final String id;
  final String label;
  final String fileName;
}

const retiredModels = <RetiredModel>[
  RetiredModel('whisper-tiny-q5_1', 'Whisper Tiny', 'ggml-tiny-q5_1.bin'),
  RetiredModel('whisper-tiny-q8_0', 'Whisper Tiny (precise)', 'ggml-tiny-q8_0.bin'),
  RetiredModel('whisper-base-q5_1', 'Whisper Base', 'ggml-base-q5_1.bin'),
  RetiredModel('whisper-base-q8_0', 'Whisper Base (precise)', 'ggml-base-q8_0.bin'),
  RetiredModel('whisper-small-q8_0', 'Whisper Small (precise)', 'ggml-small-q8_0.bin'),
  RetiredModel('whisper-medium-q5_0', 'Whisper Medium', 'ggml-medium-q5_0.bin'),
  RetiredModel('qwen2.5-1.5b-q4_k_m', 'Qwen2.5 1.5B', 'qwen2.5-1.5b-instruct-q4_k_m.gguf'),
];

/// Settings written by earlier versions name a single model. They carry over
/// to the option that contains it.
String? optionIdFromStored(String? stored, ModelKind kind) {
  if (stored == null) return null;
  if (optionById(stored)?.kind == kind) return stored;
  for (final o in optionsOf(kind)) {
    if (o.parts.any((p) => p.id == stored)) return o.id;
  }
  return null;
}
