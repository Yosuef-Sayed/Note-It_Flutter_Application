/// Catalog of downloadable on-device models.
///
/// Every entry was verified against the Hugging Face API on 2026-12-19:
/// file name, exact byte size and SHA-256 (the LFS object id). URLs are
/// pinned to a repository commit so the bytes behind a URL can never change
/// under a recorded checksum. Model metadata lives here as data; no model
/// file is bundled with the app.
library;

enum ModelKind { speech, organizer, translator }

enum ModelTier { lightweight, balanced, highAccuracy }

class ModelSpec {
  const ModelSpec({
    required this.id,
    required this.kind,
    required this.tier,
    required this.displayName,
    required this.repo,
    required this.revision,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.peakRamMb,
    required this.license,
    this.speedRank = 1,
    this.notes = '',
  });

  final String id;
  final ModelKind kind;
  final ModelTier tier;
  final String displayName;
  final String repo;
  final String revision;
  final String fileName;
  final int sizeBytes;
  final String sha256;

  /// Conservative estimate of peak resident memory while running: weights
  /// (mmapped) + KV cache at our context size + compute buffers + audio
  /// buffers. These are planning estimates, refined by on-device checks of
  /// currently available memory before every load.
  final int peakRamMb;
  final String license;

  /// 1 = fastest … 3 = slowest (relative within its kind).
  final int speedRank;
  final String notes;

  Uri get url => Uri.parse('https://huggingface.co/$repo/resolve/$revision/$fileName');
}

const _whisperRepo = 'ggerganov/whisper.cpp';
const _whisperRev = '5359861c739e955e79d9a303bcbc70fb988958b1';

/// Multilingual Whisper models only: English-only `.en` variants cannot
/// transcribe Arabic and are deliberately excluded.
const speechModels = <ModelSpec>[
  ModelSpec(
    id: 'whisper-tiny-q5_1',
    kind: ModelKind.speech,
    tier: ModelTier.lightweight,
    displayName: 'Whisper Tiny',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-tiny-q5_1.bin',
    sizeBytes: 32152673,
    sha256: '818710568da3ca15689e31a743197b520007872ff9576237bda97bd1b469c3d7',
    peakRamMb: 220,
    license: 'MIT',
    speedRank: 1,
  ),
  ModelSpec(
    id: 'whisper-tiny-q8_0',
    kind: ModelKind.speech,
    tier: ModelTier.lightweight,
    displayName: 'Whisper Tiny (precise)',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-tiny-q8_0.bin',
    sizeBytes: 43537433,
    sha256: 'c2085835d3f50733e2ff6e4b41ae8a2b8d8110461e18821b09a15c40c42d1cca',
    peakRamMb: 240,
    license: 'MIT',
    speedRank: 1,
  ),
  ModelSpec(
    id: 'whisper-base-q5_1',
    kind: ModelKind.speech,
    tier: ModelTier.balanced,
    displayName: 'Whisper Base',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-base-q5_1.bin',
    sizeBytes: 59707625,
    sha256: '422f1ae452ade6f30a004d7e5c6a43195e4433bc370bf23fac9cc591f01a8898',
    peakRamMb: 320,
    license: 'MIT',
    speedRank: 1,
  ),
  ModelSpec(
    id: 'whisper-base-q8_0',
    kind: ModelKind.speech,
    tier: ModelTier.balanced,
    displayName: 'Whisper Base (precise)',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-base-q8_0.bin',
    sizeBytes: 81768585,
    sha256: 'c577b9a86e7e048a0b7eada054f4dd79a56bbfa911fbdacf900ac5b567cbb7d9',
    peakRamMb: 350,
    license: 'MIT',
    speedRank: 2,
  ),
  ModelSpec(
    id: 'whisper-small-q5_1',
    kind: ModelKind.speech,
    tier: ModelTier.balanced,
    displayName: 'Whisper Small',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-small-q5_1.bin',
    sizeBytes: 190085487,
    sha256: 'ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb',
    peakRamMb: 620,
    license: 'MIT',
    speedRank: 2,
    notes: 'Good Arabic accuracy for its size.',
  ),
  ModelSpec(
    id: 'whisper-small-q8_0',
    kind: ModelKind.speech,
    tier: ModelTier.balanced,
    displayName: 'Whisper Small (precise)',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-small-q8_0.bin',
    sizeBytes: 264464607,
    sha256: '49c8fb02b65e6049d5fa6c04f81f53b867b5ec9540406812c643f177317f779f',
    peakRamMb: 720,
    license: 'MIT',
    speedRank: 2,
  ),
  ModelSpec(
    id: 'whisper-medium-q5_0',
    kind: ModelKind.speech,
    tier: ModelTier.highAccuracy,
    displayName: 'Whisper Medium',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-medium-q5_0.bin',
    sizeBytes: 539212467,
    sha256: '19fea4b380c3a618ec4723c3eef2eb785ffba0d0538cf43f8f235e7b3b34220f',
    peakRamMb: 1350,
    license: 'MIT',
    speedRank: 3,
  ),
  ModelSpec(
    id: 'whisper-large-v3-turbo-q5_0',
    kind: ModelKind.speech,
    tier: ModelTier.highAccuracy,
    displayName: 'Whisper Large v3 Turbo',
    repo: _whisperRepo,
    revision: _whisperRev,
    fileName: 'ggml-large-v3-turbo-q5_0.bin',
    sizeBytes: 574041195,
    sha256: '394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2',
    peakRamMb: 1500,
    license: 'MIT',
    speedRank: 3,
    notes: 'Best Arabic and English accuracy.',
  ),
];

/// Apache-2.0 instruction models with strong Arabic + English and reliable
/// structured output. (Qwen2.5-3B is excluded: non-commercial license.
/// Gemma is excluded: gated download requiring account acceptance.)
const organizerModels = <ModelSpec>[
  ModelSpec(
    id: 'qwen3-0.6b-q8_0',
    kind: ModelKind.organizer,
    tier: ModelTier.lightweight,
    displayName: 'Qwen3 0.6B',
    repo: 'Qwen/Qwen3-0.6B-GGUF',
    revision: '23749fefcc72300e3a2ad315e1317431b06b590a',
    fileName: 'Qwen3-0.6B-Q8_0.gguf',
    sizeBytes: 639446688,
    sha256: '9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031',
    peakRamMb: 1250,
    license: 'Apache-2.0',
    speedRank: 1,
  ),
  ModelSpec(
    id: 'qwen2.5-1.5b-q4_k_m',
    kind: ModelKind.organizer,
    tier: ModelTier.balanced,
    displayName: 'Qwen2.5 1.5B Instruct',
    repo: 'Qwen/Qwen2.5-1.5B-Instruct-GGUF',
    revision: '91cad51170dc346986eccefdc2dd33a9da36ead9',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    sizeBytes: 1117320736,
    sha256: '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e',
    peakRamMb: 1550,
    license: 'Apache-2.0',
    speedRank: 2,
  ),
  ModelSpec(
    id: 'qwen3-1.7b-q8_0',
    kind: ModelKind.organizer,
    tier: ModelTier.balanced,
    displayName: 'Qwen3 1.7B',
    repo: 'Qwen/Qwen3-1.7B-GGUF',
    revision: '90862c4b9d2787eaed51d12237eafdfe7c5f6077',
    fileName: 'Qwen3-1.7B-Q8_0.gguf',
    sizeBytes: 1834426016,
    sha256: '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a',
    peakRamMb: 2550,
    license: 'Apache-2.0',
    speedRank: 2,
  ),
  ModelSpec(
    id: 'qwen3-4b-q4_k_m',
    kind: ModelKind.organizer,
    tier: ModelTier.highAccuracy,
    displayName: 'Qwen3 4B',
    repo: 'Qwen/Qwen3-4B-GGUF',
    revision: 'bc640142c66e1fdd12af0bd68f40445458f3869b',
    fileName: 'Qwen3-4B-Q4_K_M.gguf',
    sizeBytes: 2497280256,
    sha256: '7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5',
    peakRamMb: 3350,
    license: 'Apache-2.0',
    speedRank: 3,
  ),
];

/// Arabic ↔ English translation models (Hala, LFM2 architecture) converted
/// to GGUF. See docs/AI_MODELS.md for provenance and license.
const translatorModels = <ModelSpec>[];

const allModels = [...speechModels, ...organizerModels, ...translatorModels];

List<ModelSpec> modelsOf(ModelKind k) => switch (k) {
  ModelKind.speech => speechModels,
  ModelKind.organizer => organizerModels,
  ModelKind.translator => translatorModels,
};

ModelSpec? modelById(String? id) {
  if (id == null) return null;
  for (final m in allModels) {
    if (m.id == id) return m;
  }
  return null;
}
