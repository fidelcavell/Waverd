# Prompt untuk Analisis & Perbaikan Kode AI (Claude)

Silakan _copy-paste_ seluruh isi dokumen ini ke Claude:

***

## TUGAS ANDA

Saya sedang mengembangkan aplikasi iOS (dengan bahasa Swift) bernama **PresentationCoach** yang mendeteksi penggunaan 'filler words' secara real-time. Karena keterbatasan model transkripsi lokal (Whisper) yang sering "menelan" kata-kata filler (menggabungkan *timestamp*-nya dengan kata di sebelahnya sehingga durasinya memanjang dan *gap* menjadi 0 detik), saya membangun arsitektur khusus yang mengawinkan data akustik (AVFoundation) dengan data teks (WhisperKit).

Tugas Anda adalah **MENGANALISIS 5 log pengujian terbaru di bawah ini** dan **MEMBERIKAN PERBAIKAN KODE** (khususnya pada file `TranscriptAnnotationMerger.swift`, `FillerWordDetector.swift`, dan `AudioFillerDetector.swift`) agar semua skenario uji bisa lulus 100% dan menghasilkan *Annotated Transcript* yang persis sama dengan *Expected Output*.

---

## Arsitektur Deteksi Filler — PresentationCoach

Sistem deteksi filler menggunakan **3 komponen utama** independen yang saling melengkapi:

1. **AudioFillerDetector (AVFoundation)**: Memproses audio secara *real-time* menggunakan analisis RMS (*Root Mean Square*) untuk membedakan antara suara dan keheningan mutlak. Menghasilkan event seperti `pause` (jeda panjang) dan durasi suara di sela-sela pause. Ini adalah sumber kebenaran (Source of Truth) untuk deteksi suara secara fisik.
2. **FillerWordDetector (NLP)**: Menganalisis kata-kata dari WhisperKit. Fokus utama mengecek *stretch* (tarikan nada) berdasarkan perbandingan durasi kata dengan jumlah karakternya. Jika terdeteksi *stretch* atau ada indikasi satu kata memanjang karena "menyedot" durasi kata filler di sebelahnya (*Duration Redistribution*), akan disisipkan indikator `...` atau diletakkan target `[filler]`.
3. **TranscriptAnnotationMerger**: Menggabungkan hasil dari Whisper dan *audio events*. Merupakan tempat di mana token `[pause]` (untuk metrik) dan `[filler]` (fallback jika ada jeda suara tanpa transkrip Whisper) disisipkan ke dalam kalimat.

**Heuristik Penting:**
- **Penyisipan `[pause]`**: Kode secara eksplisit mendeteksi jeda hening mutlak (absolute silence) di atas durasi tertentu sebagai `.pause` event. Sistem menyisipkan token `[pause]` agar bisa dianalisis/dilacak sebagai metrik. Namun, pada level User Interface (UI), token `[pause]` ini **TIDAK** ditampilkan kepada pengguna.
- **Penyisipan `[filler]` dan `...`**: Penggunaan token ini hanya digunakan sebagai **fallback** jika WhisperKit dan NLP gagal men-transcript. Kita tahu itu gagal jika AVFoundation mendeteksi ada *sound duration* di antara *pause* namun Whisper tidak mengeluarkan teks, atau jika durasi sebuah kata tercatat terlalu lama (*stretch/absorption*).

---

## 5 Skenario Uji (Test Results)

Tugas Anda: Bandingkan "Annotated Transcript" di bagian akhir tiap Log dengan "Expected Output" yang diharapkan. Analisis mengapa algoritma gagal menyisipkan token yang tepat di posisi yang benar.

*(Silakan baca log pengujian di bawah ini, lalu berikan kesimpulan analisis masalah utama (khususnya Whisper Absorption, kegagalan Duration Redistribution, atau masalah di Gap-based detection) dan berikan Solusi Kode untuk memperbaikinya.)*

---
# Hasil Pengujian Terbaru (Tanpa Analisis)

## Skenario Uji 1

### Input (spoken):
"Jadi, menurut saya... eee... proyek ini sebenarnya sudah, um, cukup bagus. Tapi ada, eee, beberapa hal yang perlu kita perbaiki."

### Expected output:
Jadi menurut saya [filler] proyek ini sebenarnya sudah [filler] cukup bagus 
Tapi ada [filler] beberapa hal yang perlu kita perbaiki

### Logs

<details><summary><b>Log no 1</b></summary>

```
[KeynoteTrack] Recording started.
[KeynoteTrack]   pollPath     = C3 - Nama Tim
[KeynoteTrack]   fallbackPath = C3 - Nama Tim
[KeynoteTrack]   activeKeynoteFilePath set to: C3 - Nama Tim
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.10 (RMS: 0.054346494)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.40 (RMS: 0.029548263)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.40 (RMS: 0.030513557)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.70 (RMS: 0.026512977)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 4.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.90 (RMS: 0.017943328)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.30 (RMS: 0.017319426)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.80 (RMS: 0.028572887)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 5.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.30 (RMS: 0.023399295)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.60 (RMS: 0.053451516)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 6.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.50 (RMS: 0.015308215)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 8.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.20 (RMS: 0.16872585)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.00 (RMS: 0.023507982)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.20
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-E21858E9-371B-453A-9479-067506CE7014.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Jadi menurut saya Proyek ini sebenarnya sudah cukup bagus Tapi ada beberapa hal yang perlu kita perbaiki]
DEBUG WhisperRecognizer: Parsed 3 text segments and 17 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Jadi' [0.04-1.30]s conf=0.50
DEBUG WhisperRecognizer: Word[1]: 'menurut' [1.30-1.86]s conf=0.96
DEBUG WhisperRecognizer: Word[2]: 'saya' [1.86-2.30]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'Proyek' [4.54-4.64]s conf=0.90
DEBUG WhisperRecognizer: Word[4]: 'ini' [4.64-4.74]s conf=0.99
DEBUG WhisperRecognizer: Word[5]: 'sebenarnya' [4.74-5.12]s conf=0.97
DEBUG WhisperRecognizer: Word[6]: 'sudah' [5.12-5.48]s conf=0.85
DEBUG WhisperRecognizer: Word[7]: 'cukup' [5.48-6.30]s conf=0.94
DEBUG WhisperRecognizer: Word[8]: 'bagus' [6.30-6.60]s conf=0.97
DEBUG WhisperRecognizer: Word[9]: 'Tapi' [7.40-7.62]s conf=0.99
DEBUG WhisperRecognizer: Word[10]: 'ada' [7.62-7.92]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'beberapa' [7.92-9.54]s conf=0.97
DEBUG WhisperRecognizer: Word[12]: 'hal' [9.54-9.78]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'yang' [9.78-10.12]s conf=0.93
DEBUG WhisperRecognizer: Word[14]: 'perlu' [10.12-10.36]s conf=0.99
DEBUG WhisperRecognizer: Word[15]: 'kita' [10.36-10.56]s conf=1.00
DEBUG WhisperRecognizer: Word[16]: 'perbaiki' [10.56-11.02]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG AcousticStretch: Ignored [jadi] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Duration Redistribution: 'ada' actual=0.30s + stolen=1.01s from 'beberapa' → total=1.31s, ratio=0.438 (threshold=0.174) → Redistribution filler before 'beberapa'
DEBUG AcousticStretch: [beberapa] dur=1.62s, chars=8, ratio=0.202 (threshold=0.174) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 17 words, 17 whisper segments, 4 audio events.
DEBUG TranscriptAnnotationMerger: Sound portion [2.30-4.54]s = 2.24s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [2.30-4.54]s (post-pause start: 2.30s, separators: 0 → 1 filler(s))
DEBUG TranscriptAnnotationMerger: Injecting [filler] before [beberapa] (Duration Redistribution target at index 11)
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 12.2s
[RecordingVM] 📖 Word Segments    : 17
[RecordingVM] 🤫 Audio Fillers    : 4
[RecordingVM] 🔍 NLP Filler Count : 2
[RecordingVM] 🧩 Injected Fillers : 2
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 17
[RecordingVM] 🗂  Master Segments  : 19
[RecordingVM] 📜 Raw Transcript (104 chars):
─────────────────────────────────────────────────────
Jadi menurut saya Proyek ini sebenarnya sudah cukup bagus Tapi ada beberapa hal yang perlu kita perbaiki
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (122 chars):
─────────────────────────────────────────────────────
jadi menurut saya [filler] proyek ini sebenarnya sudah cukup bagus tapi ada [filler] beberapa hal yang perlu kita perbaiki
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.00 (RMS: 0.048641033)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.00s, Conf: 0.77
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.80 (RMS: 0.031918842)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.00 (RMS: 0.027485127)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.70 (RMS: 0.04240035)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 5.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.10 (RMS: 0.045705233)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.60
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.30 (RMS: 0.042820603)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 10.70 (RMS: 0.041228887)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 10.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-EA2152FF-DAB6-4D4B-8746-D3E0B6F9C20E.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Jadi menurut saya proyek ini sebenarnya sudah cukup bagus tapi ada beberapa hal yang perlu kita perbaiki.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 17 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Jadi' [0.34-1.20]s conf=0.57
DEBUG WhisperRecognizer: Word[1]: 'menurut' [1.20-1.72]s conf=0.93
DEBUG WhisperRecognizer: Word[2]: 'saya' [1.72-2.18]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'proyek' [2.18-4.58]s conf=0.80
DEBUG WhisperRecognizer: Word[4]: 'ini' [4.58-4.74]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'sebenarnya' [4.74-5.16]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'sudah' [5.16-5.40]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'cukup' [5.40-6.12]s conf=1.00
DEBUG WhisperRecognizer: Word[8]: 'bagus' [6.12-6.42]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'tapi' [6.42-7.44]s conf=0.29
DEBUG WhisperRecognizer: Word[10]: 'ada' [7.44-7.70]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'beberapa' [7.70-9.22]s conf=0.99
DEBUG WhisperRecognizer: Word[12]: 'hal' [9.22-9.48]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'yang' [9.48-9.70]s conf=0.99
DEBUG WhisperRecognizer: Word[14]: 'perlu' [9.70-9.94]s conf=0.99
DEBUG WhisperRecognizer: Word[15]: 'kita' [9.94-10.18]s conf=0.99
DEBUG WhisperRecognizer: Word[16]: 'perbaiki.' [10.18-10.66]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: [proyek] dur=2.40s, chars=6, ratio=0.400 (threshold=0.217) -> STRETCHED
DEBUG AcousticStretch: Ignored [tapi] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 17 words, 17 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 11.8s
[RecordingVM] 📖 Word Segments    : 17
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 2
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 17
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (105 chars):
─────────────────────────────────────────────────────
Jadi menurut saya proyek ini sebenarnya sudah cukup bagus tapi ada beberapa hal yang perlu kita perbaiki.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (107 chars):
─────────────────────────────────────────────────────
jadi menurut saya proyek... ini sebenarnya sudah cukup bagus tapi ada beberapa hal yang perlu kita perbaiki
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
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.10 (RMS: 0.06381269)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
DEBUG AudioFillerDetector: Silence started at 1.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.50 (RMS: 0.07526582)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.30 (RMS: 0.06528083)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.10 (RMS: 0.045899916)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.60 (RMS: 0.056013625)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 5.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.10 (RMS: 0.045428507)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.30 (RMS: 0.041271698)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.00
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-80A6AA99-2AC0-4A43-8F55-4CB784AF1D72.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Jadi menurut saya proyek ini sebenarnya sudah cukup bagus. Tapi ada beberapa hal yang perlu kita perbaiki.]
DEBUG WhisperRecognizer: Parsed 2 text segments and 17 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Jadi' [0.24-1.26]s conf=0.55
DEBUG WhisperRecognizer: Word[1]: 'menurut' [1.26-1.78]s conf=0.94
DEBUG WhisperRecognizer: Word[2]: 'saya' [1.78-2.22]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'proyek' [2.22-4.52]s conf=0.88
DEBUG WhisperRecognizer: Word[4]: 'ini' [4.52-4.66]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'sebenarnya' [4.66-5.00]s conf=0.89
DEBUG WhisperRecognizer: Word[6]: 'sudah' [5.00-5.28]s conf=0.98
DEBUG WhisperRecognizer: Word[7]: 'cukup' [5.28-6.06]s conf=0.99
DEBUG WhisperRecognizer: Word[8]: 'bagus.' [6.06-6.34]s conf=0.99
DEBUG WhisperRecognizer: Word[9]: 'Tapi' [7.15-7.40]s conf=0.99
DEBUG WhisperRecognizer: Word[10]: 'ada' [7.40-7.70]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'beberapa' [7.70-9.14]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'hal' [9.14-9.40]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'yang' [9.40-9.78]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'perlu' [9.78-9.96]s conf=1.00
DEBUG WhisperRecognizer: Word[15]: 'kita' [9.96-10.28]s conf=1.00
DEBUG WhisperRecognizer: Word[16]: 'perbaiki.' [10.28-10.76]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [jadi] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [proyek] dur=2.30s, chars=6, ratio=0.383 (threshold=0.166) -> STRETCHED
DEBUG AcousticStretch: [beberapa] dur=1.44s, chars=8, ratio=0.180 (threshold=0.166) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 17 words, 17 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 11.7s
[RecordingVM] 📖 Word Segments    : 17
[RecordingVM] 🤫 Audio Fillers    : 3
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
jadi menurut saya proyek... ini sebenarnya sudah cukup bagus tapi ada beberapa... hal yang perlu kita perbaiki
═════════════════════════════════════════════════════
```
</details>

---

## Skenario Uji 2

### Input (spoken):
"Kita perlu melihaaaat... hasil dari riset ini sebelum mengambil keputusan."

### Expected output:
Kita perlu melihat... hasil dari riset ini sebelum mengambil keputusan

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.30 (RMS: 0.08472218)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.30s, Conf: 0.806
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.10 (RMS: 0.033213444)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.60 (RMS: 0.018985244)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.00
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.10 (RMS: 0.02997176)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.00 (RMS: 0.04096375)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.60
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.50s, Conf: 0.83
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-A1A11148-CCDB-43C5-8A6E-8500E17F02F1.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Kita perlu melihat hasil dari riset ini sebelum mengambil keputusan.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 10 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Kita' [0.04-1.50]s conf=0.79
DEBUG WhisperRecognizer: Word[1]: 'perlu' [1.50-1.70]s conf=1.00
DEBUG WhisperRecognizer: Word[2]: 'melihat' [1.70-2.94]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'hasil' [2.94-4.14]s conf=0.97
DEBUG WhisperRecognizer: Word[4]: 'dari' [4.14-4.32]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'riset' [4.32-4.66]s conf=0.76
DEBUG WhisperRecognizer: Word[6]: 'ini' [4.66-4.86]s conf=1.00
DEBUG WhisperRecognizer: Word[7]: 'sebelum' [4.86-5.44]s conf=1.00
DEBUG WhisperRecognizer: Word[8]: 'mengambil' [5.44-5.84]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'keputusan.' [5.84-6.48]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [kita] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 10 words, 10 whisper segments, 3 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 8.1s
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
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.90 (RMS: 0.025660237)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.40 (RMS: 0.024114242)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.60 (RMS: 0.015454844)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.30 (RMS: 0.023176901)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.60 (RMS: 0.019491931)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-221597D5-230D-4A78-875D-2BA51F84C5A5.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Kita perlu melihat hasil dari riset ini sebelum mengambil keputusan.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 10 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Kita' [0.30-1.06]s conf=0.51
DEBUG WhisperRecognizer: Word[1]: 'perlu' [1.06-1.36]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'melihat' [1.36-2.36]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'hasil' [2.36-3.70]s conf=0.98
DEBUG WhisperRecognizer: Word[4]: 'dari' [3.70-3.90]s conf=0.99
DEBUG WhisperRecognizer: Word[5]: 'riset' [3.90-4.22]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'ini' [4.22-4.42]s conf=1.00
DEBUG WhisperRecognizer: Word[7]: 'sebelum' [4.42-4.90]s conf=0.99
DEBUG WhisperRecognizer: Word[8]: 'mengambil' [4.90-5.30]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'keputusan.' [5.30-5.92]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG TranscriptAnnotationMerger: Merging 10 words, 10 whisper segments, 2 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 7.2s
[RecordingVM] 📖 Word Segments    : 10
[RecordingVM] 🤫 Audio Fillers    : 2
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

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.80 (RMS: 0.0535756)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.30 (RMS: 0.018168487)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
DEBUG AudioFillerDetector: Silence started at 3.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.50 (RMS: 0.024053242)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 3.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.10 (RMS: 0.021118918)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 5.30 (RMS: 0.049338467)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 1.00s
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-AFD56E99-4ED8-43F1-A9A1-8920BDD2D3B6.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Kita perlu melihat hasil dari riset ini sebelum mengambil keputusan.]
DEBUG WhisperRecognizer: Parsed 1 text segments and 10 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Kita' [0.74-0.92]s conf=0.54
DEBUG WhisperRecognizer: Word[1]: 'perlu' [0.92-1.20]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'melihat' [1.20-2.44]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'hasil' [2.44-3.52]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'dari' [3.52-3.68]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'riset' [3.68-4.04]s conf=0.74
DEBUG WhisperRecognizer: Word[6]: 'ini' [4.04-4.22]s conf=1.00
DEBUG WhisperRecognizer: Word[7]: 'sebelum' [4.22-4.72]s conf=0.99
DEBUG WhisperRecognizer: Word[8]: 'mengambil' [4.72-5.16]s conf=1.00
DEBUG WhisperRecognizer: Word[9]: 'keputusan.' [5.16-5.82]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG AcousticStretch: [hasil] dur=1.08s, chars=5, ratio=0.216 (threshold=0.200) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 10 words, 10 whisper segments, 2 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 6.9s
[RecordingVM] 📖 Word Segments    : 10
[RecordingVM] 🤫 Audio Fillers    : 2
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 10
[RecordingVM] 🗂  Master Segments  : 10
[RecordingVM] 📜 Raw Transcript (68 chars):
─────────────────────────────────────────────────────
Kita perlu melihat hasil dari riset ini sebelum mengambil keputusan.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (70 chars):
─────────────────────────────────────────────────────
kita perlu melihat hasil... dari riset ini sebelum mengambil keputusan
═════════════════════════════════════════════════════
```
</details>

---

## Skenario Uji 3

### Input (spoken):
"Oke, jadi saat ini kita sedang fokus pada tiga hal utama.
[diam total 2.5 detik]
um... yang pertama adalah desain."

### Expected output:
Oke jadi saat ini kita sedang fokus pada tiga hal utama [pause] [filler] yang pertama adalah desain

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.20 (RMS: 0.035131555)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.20s, Conf: 0.794
DEBUG AudioFillerDetector: Silence started at 1.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.80 (RMS: 0.043028604)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.10 (RMS: 0.06647972)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.80 (RMS: 0.040570766)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.10 (RMS: 0.031686895)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.00s, Conf: 0.89
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.10 (RMS: 0.07638107)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 8.30
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-A4AE7559-9133-4DB1-B09E-1E1972E75957.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Oke, jadi saat ini kita serang fokus pada 3 hal utama Yang pertama adalah desain]
DEBUG WhisperRecognizer: Parsed 2 text segments and 15 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Oke,' [1.06-1.26]s conf=0.67
DEBUG WhisperRecognizer: Word[1]: 'jadi' [1.78-1.92]s conf=0.90
DEBUG WhisperRecognizer: Word[2]: 'saat' [1.92-2.08]s conf=0.96
DEBUG WhisperRecognizer: Word[3]: 'ini' [2.08-2.24]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'kita' [2.24-2.44]s conf=0.96
DEBUG WhisperRecognizer: Word[5]: 'serang' [2.44-2.72]s conf=0.60
DEBUG WhisperRecognizer: Word[6]: 'fokus' [2.72-2.98]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'pada' [2.98-3.18]s conf=0.98
DEBUG WhisperRecognizer: Word[8]: '3' [3.18-3.38]s conf=0.57
DEBUG WhisperRecognizer: Word[9]: 'hal' [3.38-3.56]s conf=0.98
DEBUG WhisperRecognizer: Word[10]: 'utama' [3.56-3.94]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'Yang' [6.56-7.12]s conf=0.80
DEBUG WhisperRecognizer: Word[12]: 'pertama' [7.12-7.40]s conf=1.00
DEBUG WhisperRecognizer: Word[13]: 'adalah' [7.40-7.74]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'desain' [7.74-8.20]s conf=0.72
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG TranscriptAnnotationMerger: Merging 15 words, 15 whisper segments, 4 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [6.10-6.56]s = 0.46s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [3.94-6.56]s (post-pause start: 6.10s, separators: 0 → 1 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 8.8s
[RecordingVM] 📖 Word Segments    : 15
[RecordingVM] 🤫 Audio Fillers    : 4
[RecordingVM] 🔍 NLP Filler Count : 0
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 15
[RecordingVM] 🗂  Master Segments  : 17
[RecordingVM] 📜 Raw Transcript (80 chars):
─────────────────────────────────────────────────────
Oke, jadi saat ini kita serang fokus pada 3 hal utama Yang pertama adalah desain
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (96 chars):
─────────────────────────────────────────────────────
oke jadi saat ini kita serang fokus pada 3 hal utama [pause] [filler] yang pertama adalah desain
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.90 (RMS: 0.048460145)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.40 (RMS: 0.045266643)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.60 (RMS: 0.042289454)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.70 (RMS: 0.029986173)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.90s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.80 (RMS: 0.07608759)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.20
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-BAED895B-2887-4205-9AAC-A91A185AF874.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Oke jadi saat ini kita sedang fokus pada tiga hal utama yang pertama adalah desain]
DEBUG WhisperRecognizer: Parsed 2 text segments and 15 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Oke' [0.82-1.08]s conf=0.76
DEBUG WhisperRecognizer: Word[1]: 'jadi' [1.08-1.52]s conf=0.61
DEBUG WhisperRecognizer: Word[2]: 'saat' [1.52-1.66]s conf=0.94
DEBUG WhisperRecognizer: Word[3]: 'ini' [1.66-1.86]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'kita' [1.86-2.08]s conf=0.98
DEBUG WhisperRecognizer: Word[5]: 'sedang' [2.08-2.34]s conf=0.95
DEBUG WhisperRecognizer: Word[6]: 'fokus' [2.34-2.62]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'pada' [2.62-2.88]s conf=0.98
DEBUG WhisperRecognizer: Word[8]: 'tiga' [2.88-3.20]s conf=0.88
DEBUG WhisperRecognizer: Word[9]: 'hal' [3.20-3.30]s conf=0.99
DEBUG WhisperRecognizer: Word[10]: 'utama' [3.30-3.72]s conf=1.00
DEBUG WhisperRecognizer: Word[11]: 'yang' [7.22-7.90]s conf=0.27
DEBUG WhisperRecognizer: Word[12]: 'pertama' [7.90-8.24]s conf=0.99
DEBUG WhisperRecognizer: Word[13]: 'adalah' [8.24-8.62]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'desain' [8.62-9.12]s conf=0.89
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [yang] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 15 words, 15 whisper segments, 3 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [6.70-7.22]s = 0.52s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [3.72-7.22]s (post-pause start: 6.70s, separators: 0 → 1 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 9.9s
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

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.10 (RMS: 0.10311026)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
DEBUG AudioFillerDetector: Silence started at 1.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.70 (RMS: 0.046510834)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.10
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.20 (RMS: 0.048708763)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 7.20 (RMS: 0.029211957)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.90s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.00
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-6C65ACA3-367E-45D1-99FE-69001720E9C6.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Oke jadi secara ini kita sedang fokus pada tiga hal utama yang pertama adalah di desain]
DEBUG WhisperRecognizer: Parsed 2 text segments and 16 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Oke' [1.68-2.72]s conf=0.33
DEBUG WhisperRecognizer: Word[1]: 'jadi' [2.72-3.76]s conf=0.78
DEBUG WhisperRecognizer: Word[2]: 'secara' [3.76-4.24]s conf=0.38
DEBUG WhisperRecognizer: Word[3]: 'ini' [4.24-4.56]s conf=0.87
DEBUG WhisperRecognizer: Word[4]: 'kita' [4.56-4.96]s conf=0.81
DEBUG WhisperRecognizer: Word[5]: 'sedang' [4.96-5.42]s conf=0.32
DEBUG WhisperRecognizer: Word[6]: 'fokus' [5.42-6.14]s conf=0.83
DEBUG WhisperRecognizer: Word[7]: 'pada' [6.14-6.62]s conf=0.55
DEBUG WhisperRecognizer: Word[8]: 'tiga' [6.62-7.14]s conf=0.55
DEBUG WhisperRecognizer: Word[9]: 'hal' [7.14-7.52]s conf=0.98
DEBUG WhisperRecognizer: Word[10]: 'utama' [7.52-8.04]s conf=0.96
DEBUG WhisperRecognizer: Word[11]: 'yang' [16.00-17.04]s conf=0.42
DEBUG WhisperRecognizer: Word[12]: 'pertama' [17.04-17.62]s conf=0.97
DEBUG WhisperRecognizer: Word[13]: 'adalah' [17.62-18.74]s conf=0.91
DEBUG WhisperRecognizer: Word[14]: 'di' [18.74-19.14]s conf=0.30
DEBUG WhisperRecognizer: Word[15]: 'desain' [19.14-19.66]s conf=0.64
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 3 pause events.
DEBUG AcousticStretch: Ignored [oke] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 16 words, 16 whisper segments, 3 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [8.04-10.00]s = 1.96s (pre-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [8.04-16.00]s (post-pause start: 8.04s, separators: 1 → 2 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 10.7s
[RecordingVM] 📖 Word Segments    : 16
[RecordingVM] 🤫 Audio Fillers    : 3
[RecordingVM] 🔍 NLP Filler Count : 0
[RecordingVM] 🧩 Injected Fillers : 2
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 16
[RecordingVM] 🗂  Master Segments  : 19
[RecordingVM] 📜 Raw Transcript (87 chars):
─────────────────────────────────────────────────────
Oke jadi secara ini kita sedang fokus pada tiga hal utama yang pertama adalah di desain
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (113 chars):
─────────────────────────────────────────────────────
oke jadi secara ini [pause] kita sedang fokus pada tiga hal utama [filler] [filler] yang pertama adalah di desain
═════════════════════════════════════════════════════
```
</details>

---

## Skenario Uji 4

### Input (spoken):
"Saya rasa itu sudah cukup jelas, ya... um."

### Expected output:
Saya rasa itu sudah cukup jelas ya... [filler]

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.20 (RMS: 0.042900592)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.20s, Conf: 0.794
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.30 (RMS: 0.01700313)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 2.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.60 (RMS: 0.055735882)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 4.80 (RMS: 0.04749989)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.00
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-E7999088-5B77-4F73-A337-0D8A4A3DE886.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Saya rasa itu sudah cukup jelas ya]
DEBUG WhisperRecognizer: Parsed 1 text segments and 7 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Saya' [1.06-1.30]s conf=0.60
DEBUG WhisperRecognizer: Word[1]: 'rasa' [1.30-1.56]s conf=0.98
DEBUG WhisperRecognizer: Word[2]: 'itu' [1.56-1.90]s conf=0.95
DEBUG WhisperRecognizer: Word[3]: 'sudah' [1.90-2.14]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'cukup' [2.14-2.46]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'jelas' [2.46-2.76]s conf=0.99
DEBUG WhisperRecognizer: Word[6]: 'ya' [2.76-3.00]s conf=0.94
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG TranscriptAnnotationMerger: Merging 7 words, 7 whisper segments, 2 audio events.
DEBUG TranscriptAnnotationMerger: Sound portion [3.00-5.00]s = 2.00s (pre-silence)
DEBUG TranscriptAnnotationMerger: Trailing sound after last word [3.00-5.90]s = 2.90s → injecting trailing [filler]
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 6.0s
[RecordingVM] 📖 Word Segments    : 7
[RecordingVM] 🤫 Audio Fillers    : 2
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 7
[RecordingVM] 🗂  Master Segments  : 8
[RecordingVM] 📜 Raw Transcript (34 chars):
─────────────────────────────────────────────────────
Saya rasa itu sudah cukup jelas ya
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (43 chars):
─────────────────────────────────────────────────────
saya rasa itu sudah cukup jelas ya [filler]
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 2</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.90 (RMS: 0.05388543)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.80 (RMS: 0.055104062)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 2.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.10 (RMS: 0.018039376)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 2.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.30 (RMS: 0.030592164)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.90 (RMS: 0.047626425)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 4.50
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-317B0DBE-ED6D-4EF1-AF51-5CFAD86FCEFB.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Saya rasa itu sudah cukup jelas yaa...]
DEBUG WhisperRecognizer: Parsed 1 text segments and 7 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Saya' [0.38-1.08]s conf=0.74
DEBUG WhisperRecognizer: Word[1]: 'rasa' [1.08-1.30]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'itu' [1.30-1.64]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'sudah' [1.64-1.84]s conf=0.53
DEBUG WhisperRecognizer: Word[4]: 'cukup' [1.84-2.18]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'jelas' [2.18-2.58]s conf=1.00
DEBUG WhisperRecognizer: Word[6]: 'yaa...' [2.58-4.34]s conf=0.33
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG AcousticStretch: [yaa] dur=1.76s, chars=3, ratio=0.587 (threshold=0.400) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 7 words, 7 whisper segments, 2 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 5.5s
[RecordingVM] 📖 Word Segments    : 7
[RecordingVM] 🤫 Audio Fillers    : 2
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 7
[RecordingVM] 🗂  Master Segments  : 7
[RecordingVM] 📜 Raw Transcript (38 chars):
─────────────────────────────────────────────────────
Saya rasa itu sudah cukup jelas yaa...
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (38 chars):
─────────────────────────────────────────────────────
saya rasa itu sudah cukup jelas yaa...
═════════════════════════════════════════════════════
```
</details>

<details><summary><b>Log no 3</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.50 (RMS: 0.13682556)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.20 (RMS: 0.09434942)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.70
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-15359160-82EC-450B-95EA-8D4422A998CC.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Saya rasa itu sudah cukup jelas Ya... Emm...]
DEBUG WhisperRecognizer: Parsed 3 text segments and 8 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Saya' [0.40-0.58]s conf=0.72
DEBUG WhisperRecognizer: Word[1]: 'rasa' [0.58-0.78]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'itu' [0.78-1.04]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'sudah' [1.04-1.30]s conf=0.96
DEBUG WhisperRecognizer: Word[4]: 'cukup' [1.30-1.62]s conf=1.00
DEBUG WhisperRecognizer: Word[5]: 'jelas' [1.62-1.96]s conf=1.00
DEBUG WhisperRecognizer: Word[6]: 'Ya...' [2.30-3.24]s conf=0.60
DEBUG WhisperRecognizer: Word[7]: 'Emm...' [3.56-3.80]s conf=0.43
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 2 pause events.
DEBUG AcousticStretch: [ya] dur=0.94s, chars=2, ratio=0.470 (threshold=0.385) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 8 words, 8 whisper segments, 2 audio events.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 4.5s
[RecordingVM] 📖 Word Segments    : 8
[RecordingVM] 🤫 Audio Fillers    : 2
[RecordingVM] 🔍 NLP Filler Count : 2
[RecordingVM] 🧩 Injected Fillers : 0
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 8
[RecordingVM] 🗂  Master Segments  : 8
[RecordingVM] 📜 Raw Transcript (44 chars):
─────────────────────────────────────────────────────
Saya rasa itu sudah cukup jelas Ya... Emm...
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (41 chars):
─────────────────────────────────────────────────────
saya rasa itu sudah cukup jelas ya... emm
═════════════════════════════════════════════════════
```
</details>

---

## Skenario Uji 5

### Input (spoken):
"Selamat pagi semuanya. Saya akan mempresentasikaaaan...
[diam 2 detik]
um... eeee... rencana kerja kita untuk, um, kuartal berikutnya. Jadi, ada tigaaa... poin utama yang ingin saya sampaikan."

### Expected output:
Selamat pagi semuanya Saya akan mempresentasikan... [pause] [filler] rencana kerja 
kita untuk [filler] kuartal berikutnya Jadi ada tiga... poin utama yang ingin saya sampaikan

### Logs

<details><summary><b>Log no 1</b></summary>

```
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.90 (RMS: 0.021068554)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.30 (RMS: 0.02516839)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 3.30
DEBUG AudioFillerDetector: Silence interrupted by sound at 3.40 (RMS: 0.016549902)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.00 (RMS: 0.06124773)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.60s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.60 (RMS: 0.04575678)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 11.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.00 (RMS: 0.031900864)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.40 (RMS: 0.02449805)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.00 (RMS: 0.020733334)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 15.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 15.90 (RMS: 0.07864181)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 17.40 (RMS: 0.025019594)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.60
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-F95299CB-DECA-41A5-9F62-71EE0237204F.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Hai selamat pagi semuanya ya saya akan mempersentasikan kan Hai Hai emm ee rentan anak kerja kita untuk umum korban berikutnya jadi ada tiga poin untuk sama yang ingin saya sampaikan Terima kasih.]
DEBUG WhisperRecognizer: Parsed 11 text segments and 33 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Hai' [0.04-0.06]s conf=0.31
DEBUG WhisperRecognizer: Word[1]: 'selamat' [0.06-2.20]s conf=0.76
DEBUG WhisperRecognizer: Word[2]: 'pagi' [2.20-2.64]s conf=0.98
DEBUG WhisperRecognizer: Word[3]: 'semuanya' [2.64-3.44]s conf=0.93
DEBUG WhisperRecognizer: Word[4]: 'ya' [3.44-3.62]s conf=0.37
DEBUG WhisperRecognizer: Word[5]: 'saya' [3.62-4.72]s conf=0.27
DEBUG WhisperRecognizer: Word[6]: 'akan' [4.72-5.08]s conf=0.79
DEBUG WhisperRecognizer: Word[7]: 'mempersentasikan' [5.08-7.14]s conf=0.66
DEBUG WhisperRecognizer: Word[8]: 'kan' [7.16-7.24]s conf=0.29
DEBUG WhisperRecognizer: Word[9]: 'Hai' [13.94-14.64]s conf=0.16
DEBUG WhisperRecognizer: Word[10]: 'Hai' [15.79-16.14]s conf=0.10
DEBUG WhisperRecognizer: Word[11]: 'emm' [16.14-16.20]s conf=0.20
DEBUG WhisperRecognizer: Word[12]: 'ee' [17.78-19.06]s conf=0.24
DEBUG WhisperRecognizer: Word[13]: 'rentan' [20.04-20.54]s conf=0.36
DEBUG WhisperRecognizer: Word[14]: 'anak' [20.54-20.86]s conf=0.45
DEBUG WhisperRecognizer: Word[15]: 'kerja' [20.86-21.28]s conf=0.69
DEBUG WhisperRecognizer: Word[16]: 'kita' [21.28-21.62]s conf=0.19
DEBUG WhisperRecognizer: Word[17]: 'untuk' [21.62-22.56]s conf=0.70
DEBUG WhisperRecognizer: Word[18]: 'umum' [22.56-23.64]s conf=0.56
DEBUG WhisperRecognizer: Word[19]: 'korban' [23.80-24.20]s conf=0.18
DEBUG WhisperRecognizer: Word[20]: 'berikutnya' [24.20-25.02]s conf=0.65
DEBUG WhisperRecognizer: Word[21]: 'jadi' [26.32-27.36]s conf=0.37
DEBUG WhisperRecognizer: Word[22]: 'ada' [27.36-28.40]s conf=0.41
DEBUG WhisperRecognizer: Word[23]: 'tiga' [28.40-29.24]s conf=0.51
DEBUG WhisperRecognizer: Word[24]: 'poin' [31.26-32.08]s conf=0.64
DEBUG WhisperRecognizer: Word[25]: 'untuk' [32.08-32.46]s conf=0.47
DEBUG WhisperRecognizer: Word[26]: 'sama' [32.46-32.66]s conf=0.11
DEBUG WhisperRecognizer: Word[27]: 'yang' [32.66-33.06]s conf=0.65
DEBUG WhisperRecognizer: Word[28]: 'ingin' [33.06-33.78]s conf=0.92
DEBUG WhisperRecognizer: Word[29]: 'saya' [33.78-33.98]s conf=0.70
DEBUG WhisperRecognizer: Word[30]: 'sampaikan' [33.98-35.14]s conf=0.77
DEBUG WhisperRecognizer: Word[31]: 'Terima' [64.24-64.24]s conf=0.84
DEBUG WhisperRecognizer: Word[32]: 'kasih.' [64.24-64.26]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG AcousticStretch: Ignored [ee] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 33 words, 33 whisper segments, 4 audio events.
DEBUG TranscriptAnnotationMerger: Pause at 5.4 ignored (duplicated by text filler)
DEBUG TranscriptAnnotationMerger: Sound portion [14.64-15.79]s = 1.15s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [14.64-15.79]s (post-pause start: 14.64s, separators: 0 → 1 filler(s))
DEBUG TranscriptAnnotationMerger: Sound portion [25.02-26.32]s = 1.30s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [25.02-26.32]s (post-pause start: 25.02s, separators: 0 → 1 filler(s))
DEBUG TranscriptAnnotationMerger: Sound portion [29.24-31.26]s = 2.02s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [29.24-31.26]s (post-pause start: 29.24s, separators: 0 → 1 filler(s))
DEBUG TranscriptAnnotationMerger: Sound portion [35.14-64.24]s = 29.10s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [35.14-64.24]s (post-pause start: 35.14s, separators: 0 → 1 filler(s))
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 18.6s
[RecordingVM] 📖 Word Segments    : 33
[RecordingVM] 🤫 Audio Fillers    : 4
[RecordingVM] 🔍 NLP Filler Count : 4
[RecordingVM] 🧩 Injected Fillers : 4
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 33
[RecordingVM] 🗂  Master Segments  : 37
[RecordingVM] 📜 Raw Transcript (196 chars):
─────────────────────────────────────────────────────
Hai selamat pagi semuanya ya saya akan mempersentasikan kan Hai Hai emm ee rentan anak kerja kita untuk umum korban berikutnya jadi ada tiga poin untuk sama yang ingin saya sampaikan Terima kasih.
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (231 chars):
─────────────────────────────────────────────────────
hai selamat pagi semuanya ya saya akan mempersentasikan kan hai [filler] hai emm ee rentan anak kerja kita untuk umum korban berikutnya [filler] jadi ada tiga [filler] poin untuk sama yang ingin saya sampaikan [filler] terima kasih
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
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.10 (RMS: 0.018451827)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.60 (RMS: 0.056478348)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.30 (RMS: 0.08203833)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.30s, Conf: 0.926
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 9.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 9.60 (RMS: 0.015011577)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.00 (RMS: 0.1519188)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.50 (RMS: 0.03374827)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 12.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.00 (RMS: 0.035640236)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.90 (RMS: 0.051397413)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.00s, Conf: 0.77
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 15.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 15.70 (RMS: 0.10018996)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 17.40 (RMS: 0.04457372)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 17.70 (RMS: 0.020741165)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 18.20
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 18.50 (RMS: 0.02507211)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
DEBUG AudioFillerDetector: Silence started at 18.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 18.70 (RMS: 0.015946163)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 18.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 19.00 (RMS: 0.024714699)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 19.10
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-CF60D86F-BF70-4ED9-BDC7-09B716EC2EC2.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [selamat pagi semuanya saya akan mempresentasikan rencana kerja kita untuk kuartal berikutnya jadi ada tiga poin utama yang ingin saya sampaikan]
DEBUG WhisperRecognizer: Parsed 1 text segments and 21 word segments.
DEBUG WhisperRecognizer: Word[0]: 'selamat' [0.02-1.34]s conf=0.70
DEBUG WhisperRecognizer: Word[1]: 'pagi' [1.34-1.58]s conf=1.00
DEBUG WhisperRecognizer: Word[2]: 'semuanya' [1.58-2.06]s conf=1.00
DEBUG WhisperRecognizer: Word[3]: 'saya' [2.06-2.68]s conf=0.97
DEBUG WhisperRecognizer: Word[4]: 'akan' [2.68-2.86]s conf=0.99
DEBUG WhisperRecognizer: Word[5]: 'mempresentasikan' [2.86-3.82]s conf=0.95
DEBUG WhisperRecognizer: Word[6]: 'rencana' [3.82-11.24]s conf=0.76
DEBUG WhisperRecognizer: Word[7]: 'kerja' [11.24-11.58]s conf=0.99
DEBUG WhisperRecognizer: Word[8]: 'kita' [11.58-11.84]s conf=0.98
DEBUG WhisperRecognizer: Word[9]: 'untuk' [11.84-12.24]s conf=0.97
DEBUG WhisperRecognizer: Word[10]: 'kuartal' [12.24-13.24]s conf=0.84
DEBUG WhisperRecognizer: Word[11]: 'berikutnya' [13.24-13.80]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'jadi' [13.80-15.02]s conf=0.90
DEBUG WhisperRecognizer: Word[13]: 'ada' [15.02-15.26]s conf=0.99
DEBUG WhisperRecognizer: Word[14]: 'tiga' [15.26-15.88]s conf=0.98
DEBUG WhisperRecognizer: Word[15]: 'poin' [15.88-17.58]s conf=0.84
DEBUG WhisperRecognizer: Word[16]: 'utama' [17.58-17.92]s conf=0.99
DEBUG WhisperRecognizer: Word[17]: 'yang' [17.92-18.08]s conf=0.99
DEBUG WhisperRecognizer: Word[18]: 'ingin' [18.08-18.42]s conf=1.00
DEBUG WhisperRecognizer: Word[19]: 'saya' [18.42-18.56]s conf=0.99
DEBUG WhisperRecognizer: Word[20]: 'sampaikan' [18.56-19.06]s conf=0.99
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 4 pause events.
DEBUG AcousticStretch: Ignored [selamat] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [saya] dur=0.62s, chars=4, ratio=0.155 (threshold=0.120) -> STRETCHED
DEBUG AcousticStretch: Ignored [rencana] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [kuartal] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Duration Redistribution: 'berikutnya' actual=0.56s + stolen=0.72s from 'jadi' → total=1.28s, ratio=0.128 (threshold=0.120) → Redistribution filler before 'jadi'
DEBUG AcousticStretch: Ignored [jadi] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [tiga] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [poin] dur=1.70s, chars=4, ratio=0.425 (threshold=0.120) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 21 words, 21 whisper segments, 4 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Injecting [filler] before [jadi] (Duration Redistribution target at index 12)
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 20.1s
[RecordingVM] 📖 Word Segments    : 21
[RecordingVM] 🤫 Audio Fillers    : 4
[RecordingVM] 🔍 NLP Filler Count : 2
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 2
[RecordingVM] 🔢 Total Words      : 21
[RecordingVM] 🗂  Master Segments  : 24
[RecordingVM] 📜 Raw Transcript (143 chars):
─────────────────────────────────────────────────────
selamat pagi semuanya saya akan mempresentasikan rencana kerja kita untuk kuartal berikutnya jadi ada tiga poin utama yang ingin saya sampaikan
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (174 chars):
─────────────────────────────────────────────────────
selamat pagi semuanya saya... akan mempresentasikan rencana [pause] kerja kita untuk kuartal berikutnya [filler] jadi [pause] ada tiga poin... utama yang ingin saya sampaikan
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
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.10 (RMS: 0.04876958)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.80 (RMS: 0.05988807)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 9.70 (RMS: 0.09400525)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 3.40s, Conf: 0.95
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.00 (RMS: 0.23235409)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.60 (RMS: 0.08693307)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 13.80
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.90 (RMS: 0.042213835)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.30 (RMS: 0.040600568)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 15.20
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.30 (RMS: 0.041723635)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 1.10s, Conf: 0.782
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 16.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.80 (RMS: 0.031858627)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 16.90
DEBUG AudioFillerDetector: Silence interrupted by sound at 17.00 (RMS: 0.06583871)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 18.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 18.40 (RMS: 0.033332843)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 19.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 19.30 (RMS: 0.018721124)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 20.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-66BD09A8-35E6-4E88-9C0C-E6EF5746E0C3.wav
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Selamat pagi semuanya saya akan mempresentasikan Rencana kerja kita untuk kuartal berikutnya Jadi ada tiga poin utama yang ingin saya sampaikan]
DEBUG WhisperRecognizer: Parsed 3 text segments and 21 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Selamat' [0.02-1.18]s conf=0.73
DEBUG WhisperRecognizer: Word[1]: 'pagi' [1.18-1.46]s conf=0.99
DEBUG WhisperRecognizer: Word[2]: 'semuanya' [1.46-1.88]s conf=0.99
DEBUG WhisperRecognizer: Word[3]: 'saya' [1.88-2.90]s conf=0.30
DEBUG WhisperRecognizer: Word[4]: 'akan' [2.90-3.04]s conf=0.78
DEBUG WhisperRecognizer: Word[5]: 'mempresentasikan' [3.04-4.52]s conf=0.98
DEBUG WhisperRecognizer: Word[6]: 'Rencana' [11.56-12.52]s conf=0.79
DEBUG WhisperRecognizer: Word[7]: 'kerja' [12.52-12.90]s conf=0.99
DEBUG WhisperRecognizer: Word[8]: 'kita' [12.90-13.14]s conf=0.99
DEBUG WhisperRecognizer: Word[9]: 'untuk' [13.14-13.62]s conf=1.00
DEBUG WhisperRecognizer: Word[10]: 'kuartal' [13.62-14.54]s conf=0.65
DEBUG WhisperRecognizer: Word[11]: 'berikutnya' [14.54-15.12]s conf=1.00
DEBUG WhisperRecognizer: Word[12]: 'Jadi' [16.10-16.42]s conf=0.99
DEBUG WhisperRecognizer: Word[13]: 'ada' [16.42-16.62]s conf=1.00
DEBUG WhisperRecognizer: Word[14]: 'tiga' [16.62-17.16]s conf=0.77
DEBUG WhisperRecognizer: Word[15]: 'poin' [17.16-18.62]s conf=0.95
DEBUG WhisperRecognizer: Word[16]: 'utama' [18.62-18.98]s conf=1.00
DEBUG WhisperRecognizer: Word[17]: 'yang' [18.98-19.16]s conf=1.00
DEBUG WhisperRecognizer: Word[18]: 'ingin' [19.16-19.54]s conf=1.00
DEBUG WhisperRecognizer: Word[19]: 'saya' [19.54-19.72]s conf=1.00
DEBUG WhisperRecognizer: Word[20]: 'sampaikan' [19.72-20.20]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG AcousticStretch: Ignored [selamat] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Duration Redistribution: 'semuanya' actual=0.42s + stolen=0.52s from 'saya' → total=0.94s, ratio=0.118 (threshold=0.128) → Redistribution filler before 'saya'
DEBUG AcousticStretch: Ignored [saya] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [rencana] dur=0.96s, chars=7, ratio=0.137 (threshold=0.128) -> STRETCHED
DEBUG AcousticStretch: Ignored [kuartal] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: [poin] dur=1.46s, chars=4, ratio=0.365 (threshold=0.128) -> STRETCHED
DEBUG TranscriptAnnotationMerger: Merging 21 words, 21 whisper segments, 5 audio events.
DEBUG TranscriptAnnotationMerger: Injecting [filler] before [saya] (Duration Redistribution target at index 3)
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [4.52-6.30]s = 1.78s (pre-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [4.52-11.56]s (post-pause start: 9.70s, separators: 0 → 1 filler(s))
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 21.4s
[RecordingVM] 📖 Word Segments    : 21
[RecordingVM] 🤫 Audio Fillers    : 5
[RecordingVM] 🔍 NLP Filler Count : 2
[RecordingVM] 🧩 Injected Fillers : 2
[RecordingVM] 🧩 Injected Pauses : 2
[RecordingVM] 🔢 Total Words      : 21
[RecordingVM] 🗂  Master Segments  : 25
[RecordingVM] 📜 Raw Transcript (143 chars):
─────────────────────────────────────────────────────
Selamat pagi semuanya saya akan mempresentasikan Rencana kerja kita untuk kuartal berikutnya Jadi ada tiga poin utama yang ingin saya sampaikan
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (183 chars):
─────────────────────────────────────────────────────
selamat pagi semuanya [filler] saya akan mempresentasikan [pause] [filler] rencana... kerja kita untuk kuartal berikutnya [pause] jadi ada tiga poin... utama yang ingin saya sampaikan
═════════════════════════════════════════════════════
```
</details>

---
