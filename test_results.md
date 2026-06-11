# Arsitektur Deteksi Filler — PresentationCoach

## Overview

Sistem deteksi filler menggunakan **3 sumber data independen** yang saling melengkapi untuk mengatasi keterbatasan masing-masing:

```mermaid
graph TD
    A["🎤 Audio Input"] --> B["AudioFillerDetector"]
    A --> C["WhisperKit"]
    C --> D["FillerWordDetector"]
    B --> E["TranscriptAnnotationMerger"]
    C --> E
    D --> E
    E --> F["🖥️ UI Transcript"]
```

---

## Komponen 1: AudioFillerDetector
**File:** [AudioFillerDetector.swift](file:///Users/habil/Coding/ADA 2026/PresentationCoach/PresentationCoach/Core/Audio/AudioFillerDetector.swift)

### Apa yang dilakukan?
Memproses audio **secara real-time** menggunakan analisis RMS (Root Mean Square) untuk membedakan antara **suara** dan **keheningan**.

### Cara kerjanya:

```
Audio buffer masuk setiap ~0.1 detik
         │
         ▼
   Hitung RMS energy
         │
         ▼
   RMS < 0.015? ──── Ya ──→ Tandai sebagai SILENCE
         │                         │
        Tidak                      ▼
         │              Silence sudah > 1.5 detik?
         ▼              ├── Ya → Emit FillerEvent(.pause)
   Silence sedang       └── > 0.35 detik?
   berjalan?                 ├── Ya → Emit FillerEvent(.shortSilence)
   ├── Ya → Catat            └── Tidak → Abaikan
   │   "silence interrupted"
   └── Tidak → Lanjut
```

### Output:
Daftar `FillerEvent` dengan tipe:
- **`.pause`** — keheningan ≥ 1.5 detik (ditampilkan di UI sebagai `[pause]`)
- **`.shortSilence`** — keheningan 0.35–1.5 detik (hanya digunakan internal, tidak ditampilkan)

### Mengapa shortSilence penting?
Short silence digunakan oleh komponen lain untuk:
1. Mencegah false positive pada stretched word (proximity filter)
2. Menentukan apakah sebuah gap di transcript berisi suara atau keheningan

---

## Komponen 2: WhisperKit (Transcription)
**File:** [WhisperRecognizer.swift](file:///Users/habil/Coding/ADA 2026/PresentationCoach/PresentationCoach/Core/Whisper/WhisperRecognizer.swift)

### Apa yang dilakukan?
Mengonversi audio menjadi teks menggunakan model Whisper large-v3, lengkap dengan **timestamp per kata**.

### Keterbatasan kritis WhisperKit:

| Masalah | Contoh | Dampak |
|---------|--------|--------|
| Menelan filler verbal | "um" → hilang dari transcript | Filler tidak terdeteksi |
| Normalisasi stretch | "presentasiiii" → "presentasi" | Stretch tidak terdeteksi |
| Timestamp absorption | Menyerap durasi silence ke kata sebelah | Kata normal tampak berdurasi panjang |
| Inkonsistensi | Kadang "um" muncul, kadang tidak | Deteksi tidak reliable |

### Output:
- Teks transcript lengkap
- Array `WordSegment` dengan `start`, `end`, `word`, `confidence` per kata

---

## Komponen 3: FillerWordDetector
**File:** [FillerWordDetector.swift](file:///Users/habil/Coding/ADA 2026/PresentationCoach/PresentationCoach/Core/NLP/FillerWordDetector.swift)

### Apa yang dilakukan?
Menganalisis teks transcript untuk mendeteksi **3 jenis filler**:

### 3a. Text-Based Filler (Kamus)
```
Daftar kata: "sebenarnya", "sebenernya", "basically", "kayak", dll.
Jika kata ada di kamus → tandai sebagai filler
```

### 3b. Repeated Character Stretch (Teks)
```
"presentasiiii" → trailing 'i' berulang ≥ 3x → STRETCHED
"haluuuu"       → trailing 'u' berulang ≥ 3x → STRETCHED
```
> [!NOTE]
> Ini hanya bekerja jika WhisperKit menuliskan huruf berulang. Sering kali tidak.

### 3c. Acoustic Stretch Detection (Audio + Teks)

Ini adalah deteksi paling kompleks. Ada **2 level**:

#### Level 1: Direct Duration Check
```
Ambil timestamp WhisperKit untuk kata ini
Jika durasi ≥ 1.2 detik DAN rasio durasi/karakter ≥ 0.15 → STRETCHED

Tapi cek dulu: apakah kata ini dekat silence event?
├── Ya → FALSE POSITIVE (WhisperKit menyerap silence) → Abaikan
└── Tidak → Benar-benar stretched → Tandai
```

#### Level 2: Duration Redistribution (Heuristik Baru)
Ketika WhisperKit "mencuri" durasi stretch dan memberikannya ke kata berikutnya:

```
Contoh nyata dari data:
  Word[8]: 'presentasi' [3.92-4.82] = 0.9s  ← tampak normal
  Word[9]: 'mengenai'   [4.82-8.14] = 3.32s ← 5x lebih panjang dari normal!

Algoritma:
  1. "presentasi" gagal direct check (0.9s < 1.2s)
  2. Cek kata berikutnya ("mengenai"):
     a. Gap = 0.0s < 0.15s?        ✅ (continuous)
     b. Rasio = 3.32/8 = 0.42?     ✅ (> 0.25, inflated)
     c. Dekat silence event?        ✅ (pause di 8.90)
     d. "presentasi" akhir vokal?   ✅ (akhir "i")
  3. Hitung redistribusi:
     Expected "mengenai" = max(0.5, 8 × 0.08) = 0.64s
     Stolen = 3.32 - 0.64 = 2.68s
     Redistributed = 0.9 + 2.68 = 3.58s
  4. 3.58s ≥ 1.5s? ✅ → STRETCHED!
```

---

## Komponen 4: TranscriptAnnotationMerger
**File:** [TranscriptAnnotationMerger.swift](file:///Users/habil/Coding/ADA 2026/PresentationCoach/PresentationCoach/Core/NLP/TranscriptAnnotationMerger.swift)

### Apa yang dilakukan?
Menggabungkan hasil dari ketiga komponen di atas menjadi satu transcript visual yang akurat.

### Fitur 4a: Pause Injection
```
Masukkan token [pause] di posisi yang tepat berdasarkan AudioFillerDetector.
Cegah duplikasi jika text filler sudah ada di posisi yang sama.
```

### Fitur 4b: Gap-Based Swallowed Filler Detection ⭐

Ini adalah inovasi kunci yang menyelesaikan inkonsistensi WhisperKit:

```
Untuk setiap pasang kata berurutan di transcript:
  Gap = Word[i+1].start - Word[i].end

  Jika gap > 0.4 detik:
    Kurangi semua silence events dari gap
    Hitung "sound portions" yang tersisa

    ┌─────────────────────────────────────────────┐
    │  Gap antara "UI" (8.70) dan "Sebenernya" (13.06)  │
    │                                             │
    │  [8.70]──┬──[8.90]════════[12.70]──┬──[13.06]    │
    │    0.20s │    PAUSE 3.80s          │  0.36s      │
    │   (skip) │   (silence, skip)       │  SOUND!     │
    │          │                         │  = "um"     │
    └─────────────────────────────────────────────┘

    Sound portion 0.36s > 0.3s? → Ya → Inject [filler]!
```

### Mengapa ini bekerja?

| Sumber | Kekuatan | Kelemahan |
|--------|----------|-----------|
| WhisperKit | Tahu posisi kata | Menelan filler, timestamp tidak akurat |
| AudioFillerDetector | Tahu mana suara vs diam | Tidak tahu kata apa yang diucapkan |
| **Gabungan** | **Tahu ada suara di gap yang tidak di-transcribe** | — |

> [!IMPORTANT]
> Kunci insight: Jika WhisperKit meninggalkan **celah waktu** antara dua kata, dan AudioFillerDetector **TIDAK** mendeteksi silence di celah itu, maka pasti ada **suara** di sana yang WhisperKit buang → itu adalah filler verbal yang ditelan.

---

## Aliran Data Lengkap (End-to-End)

```mermaid
sequenceDiagram
    participant Mic as 🎤 Microphone
    participant AFD as AudioFillerDetector
    participant WK as WhisperKit
    participant FWD as FillerWordDetector
    participant TAM as TranscriptAnnotationMerger
    participant UI as 🖥️ UI

    Mic->>AFD: Audio buffers (real-time)
    Note over AFD: Deteksi silence/sound via RMS
    AFD-->>TAM: [pause] + [shortSilence] events

    Mic->>WK: Full audio (saat stop)
    Note over WK: Transcribe → teks + word timestamps
    WK-->>FWD: Teks + WordSegments
    AFD-->>FWD: Audio events (untuk stretch detection)

    Note over FWD: 1. Cek kamus filler<br/>2. Cek huruf berulang<br/>3. Cek acoustic stretch<br/>4. Cek duration redistribution
    FWD-->>TAM: FillerResult (kata + isFiller)

    Note over TAM: 1. Align kata dengan timestamps<br/>2. Inject [pause] di posisi tepat<br/>3. Deteksi gap → inject [filler]<br/>4. Hitung residual sound portions
    TAM-->>UI: [HighlightedSegment] array

    Note over UI: Render transcript:<br/>🔴 filler/stretch = merah<br/>⚪ [pause] = abu-abu<br/>⚫ normal = putih
```

---

## Contoh Output Nyata

Input yang diucapkan:
> "Halo semuanya, nama saya Habil. Hari ini saya akan melakukan **presentasiiii** mengenai desain UI. *[diam 3 detik]* **um** sebenarnya **eee** ada beberapa hal penting yang harus kita perhatikan. Jadi, mari kita mulai."

Output di UI:
> halo semuanya nama saya habil hari saya melakukan **`presentasi`** mengenai design ui `[pause]` **`[filler]`** **`sebenernya`** **`[filler]`** ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai

| Token | Warna | Dideteksi oleh | Alasan |
|-------|-------|----------------|--------|
| `presentasi` | 🔴 Merah | Duration Redistribution | WhisperKit beri 0.9s, tapi kata berikutnya inflated 3.3s |
| `[pause]` | ⚪ Normal | AudioFillerDetector | Silence 3.3 detik terdeteksi |
| `[filler]` #1 | 🔴 Merah | Gap Detection + Residual Sound | Gap 3.78s, sisa suara 0.36s setelah pause = "um" |
| `sebenernya` | 🔴 Merah | Text Filler (kamus) | Ada di daftar conversational fillers |
| `[filler]` #2 | 🔴 Merah | Gap Detection | Gap 1.42s tanpa silence = "eee" ditelan |


---

# Data Log & Skenario Uji

This document contains the 5 recorded test scenarios. For each scenario, the raw spoken input, expected annotated output, and all 3 system logs are provided in full without any truncations.

---


## Test Scenario 1

### Input (spoken)
"Jadi, menurut saya... eee... proyek ini sebenarnya sudah, um, cukup bagus. Tapi ada, eee, beberapa hal yang perlu kita perbaiki."

### Expected Output
Jadi menurut saya [filler] proyek ini sebenarnya sudah [filler] cukup bagus 
Tapi ada [filler] beberapa hal yang perlu kita perbaiki

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.40 (RMS: 0.12266892)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.70 (RMS: 0.07195226)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.50 (RMS: 0.037064306)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 3.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.90 (RMS: 0.06396487)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.20 (RMS: 0.037561074)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.00 (RMS: 0.0820315)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.80 (RMS: 0.08221581)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.60 (RMS: 0.085330896)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-29FF628A-8DF1-4152-8391-48A5B17F8D1C.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Jadi menurut saya proyek ini sebenarnya sudah cukup bagus, tapi ada beberapa hal yang perlu kita perbaiki.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 17 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Jadi' [0.36-0.64]s conf=0.68
DEBUG WhisperRecognizer: Word[1]: 'menurut' [0.64-1.22]s conf=0.94
DEBUG WhisperRecognizer: Word[2]: 'saya' [1.22-1.68]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'proyek' [1.68-3.80]s conf=0.90
DEBUG WhisperRecognizer: Word[4]: 'ini' [3.80-4.00]s conf=0.99
DEBUG WhisperRecognizer: Word[5]: 'sebenarnya' [4.00-4.42]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'sudah' [4.42-4.72]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'cukup' [4.72-5.60]s conf=0.94
DEBUG WhisperRecognizer: Word[8]: 'bagus,' [5.60-5.88]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'tapi' [6.84-6.98]s conf=0.83
DEBUG WhisperRecognizer: Word[10]: 'ada' [6.98-7.30]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'beberapa' [7.30-8.90]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'hal' [8.90-9.04]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'yang' [9.04-9.22]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'perlu' [9.22-9.46]s conf=0.99
DEBUG WhisperRecognizer: Word[15]: 'kita' [9.46-9.70]s conf=1.00
DEBUG WhisperRecognizer: Word[16]: 'perbaiki.' [9.70-10.16]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: [proyek] dur=2.12s, chars=6, ratio=0.353 (threshold=0.253) -> STRETCHED
DEBUG AcousticStretch: Duration Redistribution: 'ada' actual=0.32s + stolen=0.84s from 'beberapa' → total=1.16s, ratio=0.386 (threshold=0.253) → STRETCHED
DEBUG AcousticStretch: [ada] dur=0.32s, chars=3, ratio=0.107 (threshold=0.253) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 17 words, 17 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 11.3s
[RecordingVM] 📖 Word Segments    : 17
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 3
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 17
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (106 chars):
─────────────────────────────────────────────────────
Jadi menurut saya proyek ini sebenarnya sudah cukup bagus, tapi ada beberapa hal yang perlu kita perbaiki.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (110 chars):
─────────────────────────────────────────────────────
jadi menurut saya proyek... ini sebenarnya sudah cukup bagus tapi ada... beberapa hal yang perlu kita perbaiki
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.80 (RMS: 0.074844845)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.00 (RMS: 0.0586502)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.00 (RMS: 0.06688814)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.30 (RMS: 0.031041102)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.70 (RMS: 0.028682763)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.90 (RMS: 0.04311263)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.30 (RMS: 0.027231857)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.70 (RMS: 0.03671369)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 6.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.50 (RMS: 0.11756863)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 8.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.40 (RMS: 0.07555725)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 9.40 (RMS: 0.088469245)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.10 (RMS: 0.061077494)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.70
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-C03B01AF-C782-4A1F-83C7-66020D49D784.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Jadi menurut saya proyek ini sebenarnya sudah cukup bagus. Tapi ada beberapa hal yang perlu kita perbaiki.]
DEBUG WhisperRecognizer: Parsed 2 text segments and 17 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Jadi' [0.30-0.98]s conf=0.72
DEBUG WhisperRecognizer: Word[1]: 'menurut' [0.98-1.54]s conf=0.94
DEBUG WhisperRecognizer: Word[2]: 'saya' [1.54-1.98]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'proyek' [1.98-4.18]s conf=0.93
DEBUG WhisperRecognizer: Word[4]: 'ini' [4.18-4.48]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'sebenarnya' [4.48-4.94]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'sudah' [4.94-5.30]s conf=1.00
DEBUG WhisperRecognizer: Word[7]: 'cukup' [5.30-6.46]s conf=1.00
DEBUG WhisperRecognizer: Word[8]: 'bagus.' [6.46-6.76]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'Tapi' [7.52-7.68]s conf=1.00
DEBUG WhisperRecognizer: Word[10]: 'ada' [7.68-8.04]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'beberapa' [8.04-9.88]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'hal' [9.88-10.08]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'yang' [10.08-10.38]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'perlu' [10.38-10.58]s conf=1.00
DEBUG WhisperRecognizer: Word[15]: 'kita' [10.58-10.90]s conf=1.00
DEBUG WhisperRecognizer: Word[16]: 'perbaiki.' [10.90-11.42]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG AcousticStretch: [proyek] dur=2.20s, chars=6, ratio=0.367 (threshold=0.285) -> STRETCHED
DEBUG AcousticStretch: Duration Redistribution: 'ada' actual=0.36s + stolen=0.92s from 'beberapa' → total=1.28s, ratio=0.427 (threshold=0.285) → STRETCHED
DEBUG AcousticStretch: [ada] dur=0.36s, chars=3, ratio=0.120 (threshold=0.285) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 17 words, 17 whisper segments, 4 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 12.6s
[RecordingVM] 📖 Word Segments    : 17
[RecordingVM] 🤫 Audio Fillers    : 4
[RecordingVM] 🔍 NLP Filler Count : 3
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 17
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (106 chars):
─────────────────────────────────────────────────────
Jadi menurut saya proyek ini sebenarnya sudah cukup bagus. Tapi ada beberapa hal yang perlu kita perbaiki.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (110 chars):
─────────────────────────────────────────────────────
jadi menurut saya proyek... ini sebenarnya sudah cukup bagus tapi ada... beberapa hal yang perlu kita perbaiki
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.80 (RMS: 0.028229108)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.80 (RMS: 0.064676896)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.40 (RMS: 0.048956033)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.40
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.50 (RMS: 0.04228728)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.80 (RMS: 0.033522993)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 5.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.10 (RMS: 0.025418902)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.20 (RMS: 0.06428443)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.60 (RMS: 0.027086984)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.20
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 9.80 (RMS: 0.0957951)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.20
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-DC9D8721-9B1A-4A41-A734-2A4C57811537.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Jadi menurut saya proyek ini sebenarnya sudah cukup bagus tapi ada beberapa hal yang perlu kita perbaiki.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 17 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Jadi' [0.28-1.06]s conf=0.49
DEBUG WhisperRecognizer: Word[1]: 'menurut' [1.06-1.70]s conf=0.93
DEBUG WhisperRecognizer: Word[2]: 'saya' [1.70-2.30]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'proyek' [2.30-4.76]s conf=0.67
DEBUG WhisperRecognizer: Word[4]: 'ini' [4.76-4.88]s conf=0.97
DEBUG WhisperRecognizer: Word[5]: 'sebenarnya' [4.88-5.32]s conf=0.96
DEBUG WhisperRecognizer: Word[6]: 'sudah' [5.32-5.58]s conf=0.97
DEBUG WhisperRecognizer: Word[7]: 'cukup' [5.58-6.64]s conf=0.98
DEBUG WhisperRecognizer: Word[8]: 'bagus' [6.64-6.98]s conf=0.99
DEBUG WhisperRecognizer: Word[9]: 'tapi' [6.98-7.78]s conf=0.35
DEBUG WhisperRecognizer: Word[10]: 'ada' [7.78-8.06]s conf=0.98
DEBUG WhisperRecognizer: Word[11]: 'beberapa' [8.06-10.20]s conf=0.99
DEBUG WhisperRecognizer: Word[12]: 'hal' [10.20-10.44]s conf=0.98
DEBUG WhisperRecognizer: Word[13]: 'yang' [10.44-10.66]s conf=0.98
DEBUG WhisperRecognizer: Word[14]: 'perlu' [10.66-10.94]s conf=0.95
DEBUG WhisperRecognizer: Word[15]: 'kita' [10.94-11.38]s conf=0.96
DEBUG WhisperRecognizer: Word[16]: 'perbaiki.' [11.38-11.96]s conf=0.99
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG AcousticStretch: [proyek] dur=2.46s, chars=6, ratio=0.410 (threshold=0.323) -> STRETCHED
DEBUG AcousticStretch: Duration Redistribution: 'ada' actual=0.28s + stolen=1.11s from 'beberapa' → total=1.39s, ratio=0.462 (threshold=0.323) → STRETCHED
DEBUG AcousticStretch: [ada] dur=0.28s, chars=3, ratio=0.093 (threshold=0.323) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 17 words, 17 whisper segments, 5 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 13.0s
[RecordingVM] 📖 Word Segments    : 17
[RecordingVM] 🤫 Audio Fillers    : 5
[RecordingVM] 🔍 NLP Filler Count : 3
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 17
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (105 chars):
─────────────────────────────────────────────────────
Jadi menurut saya proyek ini sebenarnya sudah cukup bagus tapi ada beberapa hal yang perlu kita perbaiki.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (110 chars):
─────────────────────────────────────────────────────
jadi menurut saya proyek... ini sebenarnya sudah cukup bagus tapi ada... beberapa hal yang perlu kita perbaiki
═════════════════════════════════════════════════════
```
</details>

---

## Test Scenario 2

### Input (spoken)
"Kita perlu melihaaaat... hasil dari riset ini sebelum mengambil keputusan."

### Expected Output
Kita perlu melihat... hasil dari riset ini sebelum mengambil keputusan

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.00 (RMS: 0.20194076)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.00s, Conf: 0.77
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.40 (RMS: 0.034487285)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-D116B995-9256-43C5-A76C-A9E6823A2864.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Kita perlu melihat hasil dari riset ini sebelum mengambil keputusan.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 10 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Kita' [0.26-1.12]s conf=0.68
DEBUG WhisperRecognizer: Word[1]: 'perlu' [1.12-1.32]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'melihat' [1.32-2.66]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'hasil' [2.66-4.60]s conf=0.91
DEBUG WhisperRecognizer: Word[4]: 'dari' [4.60-4.80]s conf=0.99
DEBUG WhisperRecognizer: Word[5]: 'riset' [4.80-5.14]s conf=0.77
DEBUG WhisperRecognizer: Word[6]: 'ini' [5.14-5.30]s conf=1.00
DEBUG WhisperRecognizer: Word[7]: 'sebelum' [5.30-5.74]s conf=0.99
DEBUG WhisperRecognizer: Word[8]: 'mengambil' [5.74-6.14]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'keputusan.' [6.14-6.74]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [hasil] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 10 words, 10 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 7.8s
[RecordingVM] 📖 Word Segments    : 10
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 0
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 10
[RecordingVM] 🗂  Master Segments  : 10
[RecordingVM] 📜 Raw Transcript (68 chars):
─────────────────────────────────────────────────────
Kita perlu melihat hasil dari riset ini sebelum mengambil keputusan.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (67 chars):
─────────────────────────────────────────────────────
kita perlu melihat hasil dari riset ini sebelum mengambil keputusan
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.30 (RMS: 0.05755698)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.30s, Conf: 0.806
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.70 (RMS: 0.016114285)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.90 (RMS: 0.057025097)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.20
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-340F19B1-19DC-4C01-AA24-7740F482CCEA.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [kita perlu melihat hasil dari Richard ini sebelum mengambil keputusan]
DEBUG WhisperRecognizer: Parsed 1 text segments and 10 word segments.
DEBUG WhisperRecognizer: Word[0]: 'kita' [0.58-1.40]s conf=0.47
DEBUG WhisperRecognizer: Word[1]: 'perlu' [1.40-1.66]s conf=0.96
DEBUG WhisperRecognizer: Word[2]: 'melihat' [1.66-2.64]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'hasil' [2.64-4.88]s conf=0.85
DEBUG WhisperRecognizer: Word[4]: 'dari' [4.88-5.02]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'Richard' [5.02-5.34]s conf=0.24
DEBUG WhisperRecognizer: Word[6]: 'ini' [5.34-5.56]s conf=0.97
DEBUG WhisperRecognizer: Word[7]: 'sebelum' [5.56-6.06]s conf=0.95
DEBUG WhisperRecognizer: Word[8]: 'mengambil' [6.06-6.44]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'keputusan' [6.44-6.96]s conf=0.99
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [kita] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Duration Redistribution: 'perlu' actual=0.26s + stolen=0.48s from 'melihat' → total=0.74s, ratio=0.148 (threshold=0.120) → STRETCHED
DEBUG AcousticStretch: [perlu] dur=0.26s, chars=5, ratio=0.052 (threshold=0.120) -> STRETCHED
DEBUG AcousticStretch: Ignored [melihat] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [hasil] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 10 words, 10 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 8.0s
[RecordingVM] 📖 Word Segments    : 10
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 10
[RecordingVM] 🗂  Master Segments  : 10
[RecordingVM] 📜 Raw Transcript (69 chars):
─────────────────────────────────────────────────────
kita perlu melihat hasil dari Richard ini sebelum mengambil keputusan
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (72 chars):
─────────────────────────────────────────────────────
kita perlu... melihat hasil dari richard ini sebelum mengambil keputusan
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.10 (RMS: 0.09739034)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.70 (RMS: 0.043057278)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.30
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-EB9C25C1-2EF7-4A46-A2EF-64E46A3CDC42.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [kita perlu melihat hasil dari riset ini sebelum mengambil keputusan]
DEBUG WhisperRecognizer: Parsed 1 text segments and 10 word segments.
DEBUG WhisperRecognizer: Word[0]: 'kita' [0.06-1.28]s conf=0.47
DEBUG WhisperRecognizer: Word[1]: 'perlu' [1.28-1.50]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'melihat' [1.50-2.46]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'hasil' [2.46-3.94]s conf=0.89
DEBUG WhisperRecognizer: Word[4]: 'dari' [3.94-4.14]s conf=0.99
DEBUG WhisperRecognizer: Word[5]: 'riset' [4.14-4.48]s conf=0.68
DEBUG WhisperRecognizer: Word[6]: 'ini' [4.48-4.68]s conf=0.98
DEBUG WhisperRecognizer: Word[7]: 'sebelum' [4.68-5.14]s conf=0.96
DEBUG WhisperRecognizer: Word[8]: 'mengambil' [5.14-5.56]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'keputusan' [5.56-6.14]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG AcousticStretch: Ignored [kita] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [melihat] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [hasil] dur=1.48s, chars=5, ratio=0.296 (threshold=0.120) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 10 words, 10 whisper segments, 2 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 7.3s
[RecordingVM] 📖 Word Segments    : 10
[RecordingVM] 🤫 Audio Fillers    : 2
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 10
[RecordingVM] 🗂  Master Segments  : 10
[RecordingVM] 📜 Raw Transcript (67 chars):
─────────────────────────────────────────────────────
kita perlu melihat hasil dari riset ini sebelum mengambil keputusan
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (70 chars):
─────────────────────────────────────────────────────
kita perlu melihat hasil... dari riset ini sebelum mengambil keputusan
═════════════════════════════════════════════════════
```
</details>

---

## Test Scenario 3

### Input (spoken)
"Oke, jadi saat ini kita sedang fokus pada tiga hal utama.
[diam total 2.5 detik]
um... yang pertama adalah desain."

### Expected Output
Oke jadi saat ini kita sedang fokus pada tiga hal utama [pause] [filler] yang pertama adalah desain

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.00 (RMS: 0.02226715)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.00s, Conf: 0.77
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.60 (RMS: 0.08333859)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.00 (RMS: 0.06286696)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.30 (RMS: 0.05153473)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.70 (RMS: 0.044099793)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.60s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.00 (RMS: 0.084414765)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-7030E18F-CABA-4EE7-8258-F0D9B3546E4B.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Oke jadi saat ini kita sedang fokus pada tiga hal utama yang pertama adalah desain]
DEBUG WhisperRecognizer: Parsed 2 text segments and 15 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Oke' [1.02-1.22]s conf=0.74
DEBUG WhisperRecognizer: Word[1]: 'jadi' [1.22-1.76]s conf=0.48
DEBUG WhisperRecognizer: Word[2]: 'saat' [1.76-1.94]s conf=0.90
DEBUG WhisperRecognizer: Word[3]: 'ini' [1.94-2.14]s conf=1.00
DEBUG WhisperRecognizer: Word[4]: 'kita' [2.14-2.36]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'sedang' [2.36-2.62]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'fokus' [2.62-2.88]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'pada' [2.88-3.14]s conf=0.98
DEBUG WhisperRecognizer: Word[8]: 'tiga' [3.14-3.48]s conf=0.87
DEBUG WhisperRecognizer: Word[9]: 'hal' [3.48-3.58]s conf=0.99
DEBUG WhisperRecognizer: Word[10]: 'utama' [3.58-3.96]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'yang' [7.42-8.06]s conf=0.37
DEBUG WhisperRecognizer: Word[12]: 'pertama' [8.06-8.38]s conf=0.98
DEBUG WhisperRecognizer: Word[13]: 'adalah' [8.38-8.70]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'desain' [8.70-9.18]s conf=0.89
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [yang] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 15 words, 15 whisper segments, 3 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [6.70-7.42]s = 0.72s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [3.96-7.42]s (post-pause start: 6.70s, separators: 0 → 1 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 10.3s
[RecordingVM] 📖 Word Segments    : 15
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 0
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 15
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (82 chars):
─────────────────────────────────────────────────────
Oke jadi saat ini kita sedang fokus pada tiga hal utama yang pertama adalah desain
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (99 chars):
─────────────────────────────────────────────────────
oke jadi saat ini kita sedang fokus pada tiga hal utama [pause] [filler] yang pertama adalah desain
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.90 (RMS: 0.049080335)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.50 (RMS: 0.15075806)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.00 (RMS: 0.04362184)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.90 (RMS: 0.021344224)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.20
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.00 (RMS: 0.098905556)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.80s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.10 (RMS: 0.13082497)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.50
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-EC58241D-3A19-4C8D-9906-ED504111EF3D.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Oke, jadi saat ini kita sedang fokus pada tiga hal utama. Hmm, yang pertama adalah desain.]
DEBUG WhisperRecognizer: Parsed 2 text segments and 16 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Oke,' [0.44-1.08]s conf=0.71
DEBUG WhisperRecognizer: Word[1]: 'jadi' [1.52-1.68]s conf=0.88
DEBUG WhisperRecognizer: Word[2]: 'saat' [1.68-1.86]s conf=0.97
DEBUG WhisperRecognizer: Word[3]: 'ini' [1.86-2.06]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'kita' [2.06-2.30]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'sedang' [2.30-2.56]s conf=1.00
DEBUG WhisperRecognizer: Word[6]: 'fokus' [2.56-2.84]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'pada' [2.84-3.12]s conf=0.98
DEBUG WhisperRecognizer: Word[8]: 'tiga' [3.12-3.54]s conf=0.78
DEBUG WhisperRecognizer: Word[9]: 'hal' [3.54-3.64]s conf=0.99
DEBUG WhisperRecognizer: Word[10]: 'utama.' [3.64-4.04]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'Hmm,' [6.98-7.22]s conf=0.49
DEBUG WhisperRecognizer: Word[12]: 'yang' [7.88-8.22]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'pertama' [8.22-8.58]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'adalah' [8.58-8.92]s conf=1.00
DEBUG WhisperRecognizer: Word[15]: 'desain.' [8.92-9.40]s conf=0.95
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG TranscriptAnnotationMerger: Merging 16 words, 16 whisper segments, 3 audio events.
DEBUG TranscriptAnnotationMerger: Sound portion [1.08-1.52]s = 0.44s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [1.08-1.52]s (post-pause start: 1.08s, separators: 0 → 1 filler(s))
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [7.22-7.88]s = 0.66s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [7.22-7.88]s (post-pause start: 7.22s, separators: 0 → 1 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 10.2s
[RecordingVM] 📖 Word Segments    : 16
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 2
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 16
[RecordingVM] 🗂  Master Segments  : 19
[RecordingVM] 📜 Raw Transcript (90 chars):
─────────────────────────────────────────────────────
Oke, jadi saat ini kita sedang fokus pada tiga hal utama. Hmm, yang pertama adalah desain.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (112 chars):
─────────────────────────────────────────────────────
oke [filler] jadi saat ini kita sedang fokus pada tiga hal utama [pause] hmm [filler] yang pertama adalah desain
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.80 (RMS: 0.043686457)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.40 (RMS: 0.07623872)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.70 (RMS: 0.022844493)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.70s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.10 (RMS: 0.13506435)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.50
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-4597A6F0-3F51-4F8A-BFF0-409943AAD3D0.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Oke jadi saat ini kita sedang fokus pada tiga hal utama yang pertama adalah desain]
DEBUG WhisperRecognizer: Parsed 2 text segments and 15 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Oke' [0.34-0.98]s conf=0.59
DEBUG WhisperRecognizer: Word[1]: 'jadi' [0.98-1.56]s conf=0.71
DEBUG WhisperRecognizer: Word[2]: 'saat' [1.56-1.74]s conf=0.94
DEBUG WhisperRecognizer: Word[3]: 'ini' [1.74-1.94]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'kita' [1.94-2.18]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'sedang' [2.18-2.46]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'fokus' [2.46-2.70]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'pada' [2.70-2.98]s conf=0.97
DEBUG WhisperRecognizer: Word[8]: 'tiga' [2.98-3.32]s conf=0.81
DEBUG WhisperRecognizer: Word[9]: 'hal' [3.32-3.46]s conf=0.99
DEBUG WhisperRecognizer: Word[10]: 'utama' [3.46-3.88]s conf=0.99
DEBUG WhisperRecognizer: Word[11]: 'yang' [7.34-8.14]s conf=0.46
DEBUG WhisperRecognizer: Word[12]: 'pertama' [8.14-8.54]s conf=0.99
DEBUG WhisperRecognizer: Word[13]: 'adalah' [8.54-8.94]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'desain' [8.94-9.44]s conf=0.84
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Duration Redistribution: 'oke' actual=0.64s + stolen=0.08s from 'jadi' → total=0.72s, ratio=0.240 (threshold=0.201) → STRETCHED
DEBUG AcousticStretch: [oke] dur=0.64s, chars=3, ratio=0.213 (threshold=0.201) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 15 words, 15 whisper segments, 3 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [6.70-7.34]s = 0.64s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [3.88-7.34]s (post-pause start: 6.70s, separators: 0 → 1 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 10.5s
[RecordingVM] 📖 Word Segments    : 15
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 15
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (82 chars):
─────────────────────────────────────────────────────
Oke jadi saat ini kita sedang fokus pada tiga hal utama yang pertama adalah desain
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (102 chars):
─────────────────────────────────────────────────────
oke... jadi saat ini kita sedang fokus pada tiga hal utama [pause] [filler] yang pertama adalah desain
═════════════════════════════════════════════════════
```
</details>

---

## Test Scenario 4

### Input (spoken)
"Saya rasa itu sudah cukup jelas, ya... um."

### Expected Output
Saya rasa itu sudah cukup jelas ya... [filler]

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.80 (RMS: 0.098814555)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.90 (RMS: 0.02253749)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.20 (RMS: 0.062283777)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.60 (RMS: 0.057133175)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.70 (RMS: 0.039609086)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 5.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.00s, Conf: 0.77
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-4A53D872-2A98-43DC-81CD-6989941549C1.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Saya rasa itu sudah cukup jelas ya...]
DEBUG WhisperRecognizer: Parsed 1 text segments and 7 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Saya' [0.32-0.86]s conf=0.56
DEBUG WhisperRecognizer: Word[1]: 'rasa' [0.86-1.22]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'itu' [1.22-1.48]s conf=0.98
DEBUG WhisperRecognizer: Word[3]: 'sudah' [1.48-1.72]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'cukup' [1.72-2.10]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'jelas' [2.10-2.44]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'ya...' [2.44-4.76]s conf=0.57
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG TranscriptAnnotationMerger: Merging 7 words, 7 whisper segments, 2 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 6.0s
[RecordingVM] 📖 Word Segments    : 7
[RecordingVM] 🤫 Audio Fillers    : 2
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 7
[RecordingVM] 🗂  Master Segments  : 7
[RecordingVM] 📜 Raw Transcript (37 chars):
─────────────────────────────────────────────────────
Saya rasa itu sudah cukup jelas ya...
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (34 chars):
─────────────────────────────────────────────────────
saya rasa itu sudah cukup jelas ya
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.60 (RMS: 0.04902626)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.40 (RMS: 0.037670206)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.70 (RMS: 0.04206184)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 1.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.00 (RMS: 0.06825682)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.80 (RMS: 0.07190822)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.90 (RMS: 0.0155210905)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
DEBUG AudioFillerDetector: Silence started at 5.00
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-CF295D6B-AFD9-49D8-9FBB-B8B052835A0F.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Saya rasa itu sudah cukup jelas ya... Om...]
DEBUG WhisperRecognizer: Parsed 2 text segments and 8 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Saya' [0.20-0.66]s conf=0.74
DEBUG WhisperRecognizer: Word[1]: 'rasa' [0.66-0.98]s conf=0.97
DEBUG WhisperRecognizer: Word[2]: 'itu' [0.98-1.22]s conf=0.64
DEBUG WhisperRecognizer: Word[3]: 'sudah' [1.22-1.50]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'cukup' [1.50-1.86]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'jelas' [1.86-2.26]s conf=1.00
DEBUG WhisperRecognizer: Word[6]: 'ya...' [2.26-4.38]s conf=0.28
DEBUG WhisperRecognizer: Word[7]: 'Om...' [4.42-4.62]s conf=0.40
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG TranscriptAnnotationMerger: Merging 8 words, 8 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 5.5s
[RecordingVM] 📖 Word Segments    : 8
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 8
[RecordingVM] 🗂  Master Segments  : 8
[RecordingVM] 📜 Raw Transcript (43 chars):
─────────────────────────────────────────────────────
Saya rasa itu sudah cukup jelas ya... Om...
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (37 chars):
─────────────────────────────────────────────────────
saya rasa itu sudah cukup jelas ya om
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.60 (RMS: 0.054976452)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.10 (RMS: 0.046265505)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.00 (RMS: 0.059641942)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.30 (RMS: 0.01998263)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
DEBUG AudioFillerDetector: Silence started at 5.40
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-2C6B3C8B-6423-4D5C-BA7D-1B1E5B66CD66.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Saya rasa itu sudah cukup jelas yaa um]
DEBUG WhisperRecognizer: Parsed 1 text segments and 8 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Saya' [0.24-0.88]s conf=0.58
DEBUG WhisperRecognizer: Word[1]: 'rasa' [0.88-0.90]s conf=0.98
DEBUG WhisperRecognizer: Word[2]: 'itu' [0.90-1.36]s conf=0.98
DEBUG WhisperRecognizer: Word[3]: 'sudah' [1.36-1.60]s conf=0.98
DEBUG WhisperRecognizer: Word[4]: 'cukup' [1.60-2.00]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'jelas' [2.00-2.40]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'yaa' [2.40-4.54]s conf=0.33
DEBUG WhisperRecognizer: Word[7]: 'um' [4.54-4.64]s conf=0.18
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG TranscriptAnnotationMerger: Merging 8 words, 8 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 6.0s
[RecordingVM] 📖 Word Segments    : 8
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 0
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 8
[RecordingVM] 🗂  Master Segments  : 8
[RecordingVM] 📜 Raw Transcript (38 chars):
─────────────────────────────────────────────────────
Saya rasa itu sudah cukup jelas yaa um
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (38 chars):
─────────────────────────────────────────────────────
saya rasa itu sudah cukup jelas yaa um
═════════════════════════════════════════════════════
```
</details>

---

## Test Scenario 5

### Input (spoken)
"Selamat pagi semuanya. Saya akan mempresentasikaaaan...
[diam 2 detik]
um... eeee... rencana kerja kita untuk, um, kuartal berikutnya. Jadi, ada tigaaa... poin utama yang ingin saya sampaikan."

### Expected Output
Selamat pagi semuanya Saya akan mempresentasikan... [pause] [filler] rencana kerja 
kita untuk [filler] kuartal berikutnya Jadi ada tiga... poin utama yang ingin saya sampaikan

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.50 (RMS: 0.14633685)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.00 (RMS: 0.116003156)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.50 (RMS: 0.26157078)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.10s, Conf: 0.902
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 8.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.80 (RMS: 0.13213709)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 10.30 (RMS: 0.053154584)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.00 (RMS: 0.023921305)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.60 (RMS: 0.051761772)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.90 (RMS: 0.035476375)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.80 (RMS: 0.09188016)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 16.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.30 (RMS: 0.05477174)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 17.90 (RMS: 0.07497401)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 18.10
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
DEBUG AudioFillerDetector: Detected 6 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-2E25DB18-1AD8-465C-BCFE-45C214964F95.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Selamat pagi semuanya. Saya akan mempresentasikan recana kerja kita untuk um kuartal berikutnya. Jadi ada 3 poin utama yang ingin saya sampaikan.]
DEBUG WhisperRecognizer: Parsed 2 text segments and 22 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Selamat' [0.14-0.74]s conf=0.96
DEBUG WhisperRecognizer: Word[1]: 'pagi' [0.74-1.02]s conf=1.00
DEBUG WhisperRecognizer: Word[2]: 'semuanya.' [1.02-1.44]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'Saya' [1.70-2.14]s conf=0.83
DEBUG WhisperRecognizer: Word[4]: 'akan' [2.14-2.36]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'mempresentasikan' [2.36-3.26]s conf=0.97
DEBUG WhisperRecognizer: Word[6]: 'recana' [3.26-10.62]s conf=0.79
DEBUG WhisperRecognizer: Word[7]: 'kerja' [10.62-10.98]s conf=1.00
DEBUG WhisperRecognizer: Word[8]: 'kita' [10.98-11.22]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'untuk' [11.22-11.68]s conf=1.00
DEBUG WhisperRecognizer: Word[10]: 'um' [11.68-12.24]s conf=0.55
DEBUG WhisperRecognizer: Word[11]: 'kuartal' [12.24-12.84]s conf=0.80
DEBUG WhisperRecognizer: Word[12]: 'berikutnya.' [12.84-13.34]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'Jadi' [13.90-14.06]s conf=0.93
DEBUG WhisperRecognizer: Word[14]: 'ada' [14.06-14.32]s conf=0.97
DEBUG WhisperRecognizer: Word[15]: '3' [14.32-14.82]s conf=0.79
DEBUG WhisperRecognizer: Word[16]: 'poin' [14.82-16.48]s conf=0.96
DEBUG WhisperRecognizer: Word[17]: 'utama' [16.48-16.88]s conf=1.00
DEBUG WhisperRecognizer: Word[18]: 'yang' [16.88-17.00]s conf=1.00
DEBUG WhisperRecognizer: Word[19]: 'ingin' [17.00-17.30]s conf=1.00
DEBUG WhisperRecognizer: Word[20]: 'saya' [17.30-17.46]s conf=1.00
DEBUG WhisperRecognizer: Word[21]: 'sampaikan.' [17.46-17.90]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 6 pause events.
DEBUG AcousticStretch: Ignored [recana] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [poin] dur=1.66s, chars=4, ratio=0.415 (threshold=0.359) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 22 words, 22 whisper segments, 6 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 19.0s
[RecordingVM] 📖 Word Segments    : 22
[RecordingVM] 🤫 Audio Fillers    : 6
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 22
[RecordingVM] 🗂  Master Segments  : 23
[RecordingVM] 📜 Raw Transcript (145 chars):
─────────────────────────────────────────────────────
Selamat pagi semuanya. Saya akan mempresentasikan recana kerja kita untuk um kuartal berikutnya. Jadi ada 3 poin utama yang ingin saya sampaikan.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (153 chars):
─────────────────────────────────────────────────────
selamat pagi semuanya saya akan mempresentasikan recana [pause] kerja kita untuk um kuartal berikutnya jadi ada 3 poin... utama yang ingin saya sampaikan
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.50 (RMS: 0.015327219)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.90 (RMS: 0.07512069)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.40 (RMS: 0.118400455)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.40s, Conf: 0.938
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.20
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 10.50 (RMS: 0.061188508)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.00 (RMS: 0.032358367)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.40 (RMS: 0.08084592)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.90 (RMS: 0.04024176)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.80 (RMS: 0.14331509)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 16.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.40 (RMS: 0.12114521)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 18.30
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-5FE486CE-2331-4960-90F1-866088D8F9BE.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Selamat pagi semuanya. Saya akan mempresentasikan rencana kerja kita untuk kuartal berikutnya. Jadi ada 3 poin utama yang ingin saya sampaikan.]
DEBUG WhisperRecognizer: Parsed 2 text segments and 21 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Selamat' [0.06-0.84]s conf=0.97
DEBUG WhisperRecognizer: Word[1]: 'pagi' [0.84-1.14]s conf=1.00
DEBUG WhisperRecognizer: Word[2]: 'semuanya.' [1.14-1.52]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'Saya' [1.70-2.04]s conf=0.89
DEBUG WhisperRecognizer: Word[4]: 'akan' [2.04-2.26]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'mempresentasikan' [2.26-3.18]s conf=0.96
DEBUG WhisperRecognizer: Word[6]: 'rencana' [3.18-10.84]s conf=0.94
DEBUG WhisperRecognizer: Word[7]: 'kerja' [10.84-11.22]s conf=1.00
DEBUG WhisperRecognizer: Word[8]: 'kita' [11.22-11.46]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'untuk' [11.46-11.86]s conf=1.00
DEBUG WhisperRecognizer: Word[10]: 'kuartal' [11.86-12.62]s conf=0.76
DEBUG WhisperRecognizer: Word[11]: 'berikutnya.' [12.62-13.16]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'Jadi' [13.81-14.06]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'ada' [14.06-14.30]s conf=0.96
DEBUG WhisperRecognizer: Word[14]: '3' [14.30-14.76]s conf=0.57
DEBUG WhisperRecognizer: Word[15]: 'poin' [14.76-16.58]s conf=0.97
DEBUG WhisperRecognizer: Word[16]: 'utama' [16.58-16.96]s conf=1.00
DEBUG WhisperRecognizer: Word[17]: 'yang' [16.96-17.14]s conf=1.00
DEBUG WhisperRecognizer: Word[18]: 'ingin' [17.14-17.48]s conf=1.00
DEBUG WhisperRecognizer: Word[19]: 'saya' [17.48-17.64]s conf=1.00
DEBUG WhisperRecognizer: Word[20]: 'sampaikan.' [17.64-18.10]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG AcousticStretch: Ignored [rencana] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [poin] dur=1.82s, chars=4, ratio=0.455 (threshold=0.344) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 21 words, 21 whisper segments, 4 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 19.2s
[RecordingVM] 📖 Word Segments    : 21
[RecordingVM] 🤫 Audio Fillers    : 4
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 21
[RecordingVM] 🗂  Master Segments  : 22
[RecordingVM] 📜 Raw Transcript (143 chars):
─────────────────────────────────────────────────────
Selamat pagi semuanya. Saya akan mempresentasikan rencana kerja kita untuk kuartal berikutnya. Jadi ada 3 poin utama yang ingin saya sampaikan.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (151 chars):
─────────────────────────────────────────────────────
selamat pagi semuanya saya akan mempresentasikan rencana [pause] kerja kita untuk kuartal berikutnya jadi ada 3 poin... utama yang ingin saya sampaikan
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.90 (RMS: 0.07634832)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.70 (RMS: 0.061445147)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.90 (RMS: 0.04219131)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 10.00 (RMS: 0.052654985)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 3.50s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.20 (RMS: 0.13183928)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.70 (RMS: 0.08292665)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 13.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.40 (RMS: 0.06123987)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.80 (RMS: 0.030507227)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 15.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.90 (RMS: 0.05695933)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 19.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 19.40 (RMS: 0.05683436)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 21.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 21.20 (RMS: 0.043814488)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 21.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 6 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-3A67A2CA-E6FF-4E89-87E5-A2E0AB37C076.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Selamat pagi semuanya. Saya akan mempresentasikan rencana kerja kita untuk kuartal berikutnya. Jadi ada 3 poin utama yang ingin saya sampaikan.]
DEBUG WhisperRecognizer: Parsed 2 text segments and 21 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Selamat' [0.06-1.16]s conf=0.97
DEBUG WhisperRecognizer: Word[1]: 'pagi' [1.16-1.44]s conf=1.00
DEBUG WhisperRecognizer: Word[2]: 'semuanya.' [1.44-1.92]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'Saya' [2.22-2.86]s conf=0.91
DEBUG WhisperRecognizer: Word[4]: 'akan' [2.86-3.04]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'mempresentasikan' [3.04-4.14]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'rencana' [4.14-12.48]s conf=0.90
DEBUG WhisperRecognizer: Word[7]: 'kerja' [12.48-12.88]s conf=1.00
DEBUG WhisperRecognizer: Word[8]: 'kita' [12.88-13.18]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'untuk' [13.18-13.72]s conf=1.00
DEBUG WhisperRecognizer: Word[10]: 'kuartal' [13.72-15.14]s conf=0.99
DEBUG WhisperRecognizer: Word[11]: 'berikutnya.' [15.14-15.70]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'Jadi' [17.00-17.12]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'ada' [17.12-17.44]s conf=0.97
DEBUG WhisperRecognizer: Word[14]: '3' [17.44-17.86]s conf=0.58
DEBUG WhisperRecognizer: Word[15]: 'poin' [17.86-19.58]s conf=0.97
DEBUG WhisperRecognizer: Word[16]: 'utama' [19.58-20.08]s conf=1.00
DEBUG WhisperRecognizer: Word[17]: 'yang' [20.08-20.24]s conf=1.00
DEBUG WhisperRecognizer: Word[18]: 'ingin' [20.24-20.58]s conf=1.00
DEBUG WhisperRecognizer: Word[19]: 'saya' [20.58-20.74]s conf=1.00
DEBUG WhisperRecognizer: Word[20]: 'sampaikan.' [20.74-21.34]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 6 pause events.
DEBUG AcousticStretch: Ignored [selamat] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [saya] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [rencana] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [kuartal] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [poin] dur=1.72s, chars=4, ratio=0.430 (threshold=0.155) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 21 words, 21 whisper segments, 6 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 22.4s
[RecordingVM] 📖 Word Segments    : 21
[RecordingVM] 🤫 Audio Fillers    : 6
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 2
[RecordingVM] 🔢 Total Words      : 21
[RecordingVM] 🗂  Master Segments  : 23
[RecordingVM] 📜 Raw Transcript (143 chars):
─────────────────────────────────────────────────────
Selamat pagi semuanya. Saya akan mempresentasikan rencana kerja kita untuk kuartal berikutnya. Jadi ada 3 poin utama yang ingin saya sampaikan.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (159 chars):
─────────────────────────────────────────────────────
selamat pagi semuanya saya akan mempresentasikan rencana [pause] kerja kita untuk kuartal berikutnya [pause] jadi ada 3 poin... utama yang ingin saya sampaikan
═════════════════════════════════════════════════════
```
</details>

---
