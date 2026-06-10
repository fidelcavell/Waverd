# Permasalahan Annotated Transcript & Analisis Bug

Berikut adalah detail lengkap mengenai masalah inkonsistensi dari sistem transkripsi beranotasi yang saya miliki. Saya menggunakan WhisperKit untuk STT, Core NLP untuk mendeteksi *filler words* secara tekstual, dan AVFoundation untuk mendeteksi jeda hening (*pause*).

## 1. Skenario Input
**Cara Bicara (Input):**
"Halo semuanya, nama saya Habil. Hari ini saya akan melakukan presentasiiii [tarik ujung kata sekitar 1.5 sampai 2 detik] mengenai desain UI. 
[berhenti total dan diam tanpa suara apapun selama sekitar 2 detik] 
um... [ucapkan 'um' dengan jelas] sebenarnya, eee... [ucapkan 'eee' dengan jelas] ada beberapa hal penting yang harus kita perhatikan. 
Jadi, mari kita mulai."

**Expected Output (Harapan):**
`"Halo semuanya, nama saya Habil. Hari ini saya akan melakukan presentasi... mengenai desain UI. [pause] [filler] sebenarnya [filler] ada beberapa hal penting yang harus kita perhatikan. Jadi, mari kita mulai."`

---

## 2. Actual Output & Logs (3 Percobaan)

### 1st Try
<details>
<summary>Log Try 1</summary>

```text
[KeynoteTrack] Recording started.
[KeynoteTrack]   pollPath     = C3 - Nama Tim
[KeynoteTrack]   fallbackPath = C3 - Nama Tim
[KeynoteTrack]   activeKeynoteFilePath set to: C3 - Nama Tim
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.60 (RMS: 0.030047156)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.70 (RMS: 0.07470385)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 5.60
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.10 (RMS: 0.023592062)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 9.50 (RMS: 0.049764253)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.20s, Conf: 0.914
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 10.80 (RMS: 0.038840163)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.50 (RMS: 0.019282747)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.80 (RMS: 0.080803595)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.30 (RMS: 0.028456043)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 15.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.70 (RMS: 0.06737514)
DEBUG AudioFillerDetector: Short silence detected. Dur: 1.30s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.60
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.90s
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-1CC515A4-3D51-408F-B8AE-FD95F91A4E44.wav
Decoding 0.00s - 18.50s
Decoding Temperature: 0.0
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Halo semuanya nama saya Abil hari ini saya akan melakukan presentasi mengenai desain UI sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai]
DEBUG WhisperRecognizer: Parsed 2 text segments and 27 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Halo' [0.22-0.78]s conf=0.78
DEBUG WhisperRecognizer: Word[1]: 'semuanya' [0.78-1.20]s conf=0.98
DEBUG WhisperRecognizer: Word[2]: 'nama' [1.20-1.66]s conf=0.70
DEBUG WhisperRecognizer: Word[3]: 'saya' [1.66-1.90]s conf=1.00
DEBUG WhisperRecognizer: Word[4]: 'Abil' [1.90-2.28]s conf=0.55
DEBUG WhisperRecognizer: Word[5]: 'hari' [2.28-2.86]s conf=0.41
DEBUG WhisperRecognizer: Word[6]: 'ini' [2.86-3.02]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'saya' [3.02-3.24]s conf=0.98
DEBUG WhisperRecognizer: Word[8]: 'akan' [3.24-3.38]s conf=0.98
DEBUG WhisperRecognizer: Word[9]: 'melakukan' [3.38-3.72]s conf=0.97
DEBUG WhisperRecognizer: Word[10]: 'presentasi' [3.72-4.38]s conf=0.95
DEBUG WhisperRecognizer: Word[11]: 'mengenai' [4.38-6.50]s conf=0.97
DEBUG WhisperRecognizer: Word[12]: 'desain' [6.50-6.78]s conf=0.84
DEBUG WhisperRecognizer: Word[13]: 'UI' [6.78-6.96]s conf=0.91
DEBUG WhisperRecognizer: Word[14]: 'sebenarnya' [11.42-12.18]s conf=0.73
DEBUG WhisperRecognizer: Word[15]: 'ada' [12.18-12.94]s conf=0.96
DEBUG WhisperRecognizer: Word[16]: 'beberapa' [12.94-13.36]s conf=1.00
DEBUG WhisperRecognizer: Word[17]: 'hal' [13.36-13.52]s conf=0.99
DEBUG WhisperRecognizer: Word[18]: 'penting' [13.52-13.92]s conf=1.00
DEBUG WhisperRecognizer: Word[19]: 'yang' [13.92-14.36]s conf=1.00
DEBUG WhisperRecognizer: Word[20]: 'harus' [14.36-14.52]s conf=1.00
DEBUG WhisperRecognizer: Word[21]: 'kita' [14.52-14.70]s conf=1.00
DEBUG WhisperRecognizer: Word[22]: 'perhatikan' [14.70-15.24]s conf=1.00
DEBUG WhisperRecognizer: Word[23]: 'jadi' [15.24-16.78]s conf=0.63
DEBUG WhisperRecognizer: Word[24]: 'mari' [16.78-16.98]s conf=0.96
DEBUG WhisperRecognizer: Word[25]: 'kita' [16.98-17.14]s conf=1.00
DEBUG WhisperRecognizer: Word[26]: 'mulai' [17.14-17.50]s conf=1.00
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG AcousticStretch: Ignored [mengenai] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [jadi] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 27 words, 27 whisper segments, 5 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [6.96-7.30]s = 0.34s (pre-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [6.96-11.42]s (gap: 4.46s)
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 18.5s
[RecordingVM] 📖 Word Segments    : 27
[RecordingVM] 🤫 Audio Fillers    : 5
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 27
[RecordingVM] 🗂  Master Segments  : 29
[RecordingVM] 📜 Raw Transcript (171 chars):
─────────────────────────────────────────────────────
Halo semuanya nama saya Abil hari ini saya akan melakukan presentasi mengenai desain UI sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (188 chars):
─────────────────────────────────────────────────────
halo semuanya nama saya abil hari ini saya akan melakukan presentasi mengenai desain ui [pause] [filler] sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai
═════════════════════════════════════════════════════
```
</details>

### 2nd Try
<details>
<summary>Log Try 2</summary>

```text
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.70 (RMS: 0.026099576)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.70s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.80 (RMS: 0.053439382)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.40 (RMS: 0.07378467)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 8.80 (RMS: 0.07658079)
DEBUG AudioFillerDetector: Short silence detected. Dur: 1.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 10.60 (RMS: 0.04212188)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.80 (RMS: 0.07755765)
DEBUG AudioFillerDetector: Silence too short (0.30s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 12.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 12.80 (RMS: 0.049419805)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.20
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.30 (RMS: 0.031821724)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 13.60
DEBUG AudioFillerDetector: Silence interrupted by sound at 13.70 (RMS: 0.03533456)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 15.10 (RMS: 0.07448441)
DEBUG AudioFillerDetector: Short silence detected. Dur: 1.10s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 16.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 1.00s
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-F9E566AE-081C-4659-85A1-DEAE161A7058.wav
Decoding 0.00s - 16.96s
Decoding Temperature: 0.0
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Halo semuanya nama saya Abil hari ini saya akan melakukan presentasi mengenai desain UI sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai]
DEBUG WhisperRecognizer: Parsed 2 text segments and 27 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Halo' [0.22-0.86]s conf=0.70
DEBUG WhisperRecognizer: Word[1]: 'semuanya' [0.86-1.32]s conf=0.98
DEBUG WhisperRecognizer: Word[2]: 'nama' [1.32-1.72]s conf=0.78
DEBUG WhisperRecognizer: Word[3]: 'saya' [1.72-1.96]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'Abil' [1.96-2.36]s conf=0.53
DEBUG WhisperRecognizer: Word[5]: 'hari' [2.36-2.94]s conf=0.48
DEBUG WhisperRecognizer: Word[6]: 'ini' [2.94-3.12]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'saya' [3.12-3.34]s conf=0.97
DEBUG WhisperRecognizer: Word[8]: 'akan' [3.34-3.52]s conf=0.97
DEBUG WhisperRecognizer: Word[9]: 'melakukan' [3.52-3.84]s conf=0.97
DEBUG WhisperRecognizer: Word[10]: 'presentasi' [3.84-4.54]s conf=0.88
DEBUG WhisperRecognizer: Word[11]: 'mengenai' [4.54-6.74]s conf=0.98
DEBUG WhisperRecognizer: Word[12]: 'desain' [6.74-7.00]s conf=0.78
DEBUG WhisperRecognizer: Word[13]: 'UI' [7.00-7.20]s conf=0.85
DEBUG WhisperRecognizer: Word[14]: 'sebenarnya' [10.54-11.22]s conf=0.54
DEBUG WhisperRecognizer: Word[15]: 'ada' [11.22-11.90]s conf=0.83
DEBUG WhisperRecognizer: Word[16]: 'beberapa' [11.90-12.28]s conf=0.99
DEBUG WhisperRecognizer: Word[17]: 'hal' [12.28-12.50]s conf=0.95
DEBUG WhisperRecognizer: Word[18]: 'penting' [12.50-12.90]s conf=0.99
DEBUG WhisperRecognizer: Word[19]: 'yang' [12.90-13.02]s conf=0.96
DEBUG WhisperRecognizer: Word[20]: 'harus' [13.02-13.16]s conf=0.96
DEBUG WhisperRecognizer: Word[21]: 'kita' [13.16-13.34]s conf=0.99
DEBUG WhisperRecognizer: Word[22]: 'perhatikan' [13.34-13.76]s conf=0.99
DEBUG WhisperRecognizer: Word[23]: 'jadi' [13.76-15.20]s conf=0.72
DEBUG WhisperRecognizer: Word[24]: 'mari' [15.20-15.38]s conf=0.65
DEBUG WhisperRecognizer: Word[25]: 'kita' [15.38-15.58]s conf=0.99
DEBUG WhisperRecognizer: Word[26]: 'mulai' [15.58-15.92]s conf=0.99
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 5 pause events.
DEBUG AcousticStretch: Ignored [mengenai] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [jadi] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 27 words, 27 whisper segments, 5 audio events.
DEBUG TranscriptAnnotationMerger: Sound portion [8.80-10.54]s = 1.74s (post-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [7.20-10.54]s (gap: 3.34s)
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : AAA
[RecordingVM] ⏱  Duration         : 17.2s
[RecordingVM] 📖 Word Segments    : 27
[RecordingVM] 🤫 Audio Fillers    : 5
[RecordingVM] 🔍 NLP Filler Count : 1
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 0
[RecordingVM] 🔢 Total Words      : 27
[RecordingVM] 🗂  Master Segments  : 28
[RecordingVM] 📜 Raw Transcript (171 chars):
─────────────────────────────────────────────────────
Halo semuanya nama saya Abil hari ini saya akan melakukan presentasi mengenai desain UI sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (180 chars):
─────────────────────────────────────────────────────
halo semuanya nama saya abil hari ini saya akan melakukan presentasi mengenai desain ui [filler] sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai
═════════════════════════════════════════════════════
```
</details>

### 3rd Try
<details>
<summary>Log Try 3</summary>

```text
[KeynoteTrack] Recording started.
[KeynoteTrack]   pollPath     = C3 - Nama Tim
[KeynoteTrack]   fallbackPath = C3 - Nama Tim
[KeynoteTrack]   activeKeynoteFilePath set to: C3 - Nama Tim
DEBUG AudioFillerDetector: start()
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 0.00
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 0.80 (RMS: 0.13405496)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 1.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 1.60 (RMS: 0.050347745)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 2.40
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 2.80 (RMS: 0.043136057)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.40s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 6.10
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 6.60 (RMS: 0.019406494)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.50s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 7.70
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 9.70 (RMS: 0.078123786)
DEBUG AudioFillerDetector: Valid pause detected. Dur: 2.00s, Conf: 0.89
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 10.80
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.00 (RMS: 0.018929593)
DEBUG AudioFillerDetector: Silence too short (0.20s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 11.70
DEBUG AudioFillerDetector: Silence interrupted by sound at 11.80 (RMS: 0.021155046)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 14.50
DEBUG AudioFillerDetector: Silence interrupted by sound at 14.60 (RMS: 0.03763696)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 14.90
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 15.00 (RMS: 0.03465616)
DEBUG AudioFillerDetector: Silence too short (0.10s). Ignored.
DEBUG AudioFillerDetector: Silence started at 15.30
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence interrupted by sound at 16.10 (RMS: 0.057780404)
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.80s
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
[KeynotePoll] playing=true slide=true,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: Silence started at 17.20
[KeynotePoll] playing=false slide=false,2 docPath='C3 - Nama Tim' storedPath='C3 - Nama Tim'
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Short silence detected. Dur: 0.60s
DEBUG AudioFillerDetector: Detected 6 pause events.
DEBUG WhisperRecognizer: Starting transcription for audio at /Users/habil/Library/Containers/habil.PresentationCoach/Data/tmp/SpeechCoach-62AF8FB2-6BE3-41E6-86AF-DF94710F5F37.wav
Decoding 0.00s - 17.79s
Decoding Temperature: 0.0
DEBUG WhisperRecognizer: Transcription finished. Found 1 results.
DEBUG WhisperRecognizer: Final Text: [Halo semuanya nama saya Abil hari ini saya akan melakukan presentasi mengenai desain UI sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai]
DEBUG WhisperRecognizer: Parsed 2 text segments and 27 word segments.
DEBUG WhisperRecognizer: Word[0]: 'Halo' [0.22-0.88]s conf=0.74
DEBUG WhisperRecognizer: Word[1]: 'semuanya' [0.88-1.28]s conf=0.98
DEBUG WhisperRecognizer: Word[2]: 'nama' [1.28-1.74]s conf=0.74
DEBUG WhisperRecognizer: Word[3]: 'saya' [1.74-2.00]s conf=0.99
DEBUG WhisperRecognizer: Word[4]: 'Abil' [2.00-2.36]s conf=0.36
DEBUG WhisperRecognizer: Word[5]: 'hari' [2.36-2.94]s conf=0.38
DEBUG WhisperRecognizer: Word[6]: 'ini' [2.94-3.10]s conf=0.99
DEBUG WhisperRecognizer: Word[7]: 'saya' [3.10-3.32]s conf=0.97
DEBUG WhisperRecognizer: Word[8]: 'akan' [3.32-3.40]s conf=0.98
DEBUG WhisperRecognizer: Word[9]: 'melakukan' [3.40-3.74]s conf=0.97
DEBUG WhisperRecognizer: Word[10]: 'presentasi' [3.74-4.34]s conf=0.95
DEBUG WhisperRecognizer: Word[11]: 'mengenai' [4.34-6.94]s conf=0.96
DEBUG WhisperRecognizer: Word[12]: 'desain' [6.94-7.20]s conf=0.72
DEBUG WhisperRecognizer: Word[13]: 'UI' [7.20-7.38]s conf=0.92
DEBUG WhisperRecognizer: Word[14]: 'sebenarnya' [12.02-12.70]s conf=0.53
DEBUG WhisperRecognizer: Word[15]: 'ada' [12.70-13.38]s conf=0.80
DEBUG WhisperRecognizer: Word[16]: 'beberapa' [13.38-13.84]s conf=1.00
DEBUG WhisperRecognizer: Word[17]: 'hal' [13.84-14.02]s conf=0.96
DEBUG WhisperRecognizer: Word[18]: 'penting' [14.02-14.32]s conf=0.99
DEBUG WhisperRecognizer: Word[19]: 'yang' [14.32-14.44]s conf=0.90
DEBUG WhisperRecognizer: Word[20]: 'harus' [14.44-14.50]s conf=0.98
DEBUG WhisperRecognizer: Word[21]: 'kita' [14.50-14.68]s conf=0.97
DEBUG WhisperRecognizer: Word[22]: 'perhatikan' [14.68-15.16]s conf=0.99
DEBUG WhisperRecognizer: Word[23]: 'jadi' [15.16-16.28]s conf=0.45
DEBUG WhisperRecognizer: Word[24]: 'mari' [16.28-16.46]s conf=0.86
DEBUG WhisperRecognizer: Word[25]: 'kita' [16.46-16.64]s conf=0.99
DEBUG WhisperRecognizer: Word[26]: 'mulai' [16.64-17.02]s conf=0.99
DEBUG AudioFillerDetector: stop() called. Finalizing events...
DEBUG AudioFillerDetector: Detected 6 pause events.
DEBUG AcousticStretch: Duration Redistribution: 'presentasi' actual=0.60s + stolen=1.90s from 'mengenai' → total=2.50s, ratio=0.250 (threshold=0.240) → STRETCHED
DEBUG AcousticStretch: [presentasi] dur=0.60s, chars=10, ratio=0.060 (threshold=0.240) -> STRETCHED
DEBUG AcousticStretch: Ignored [mengenai] due to adjacent silence (Whisper timestamp bug).
DEBUG AcousticStretch: Ignored [jadi] due to adjacent silence (Whisper timestamp bug).
DEBUG TranscriptAnnotationMerger: Merging 27 words, 27 whisper segments, 6 audio events.
DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.
DEBUG TranscriptAnnotationMerger: Sound portion [7.38-7.70]s = 0.32s (pre-silence)
DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [7.38-12.02]s (gap: 4.64s)
╔══════════════════════════════════════════════════════╗
║          [RecordingVM] FINISHED TRANSCRIPT           ║
╚══════════════════════════════════════════════════════╝
[RecordingVM] 📝 Title           : Master Recording
[RecordingVM] ⏱  Duration         : 17.9s
[RecordingVM] 📖 Word Segments    : 27
[RecordingVM] 🤫 Audio Fillers    : 6
[RecordingVM] 🔍 NLP Filler Count : 2
[RecordingVM] 🧩 Injected Fillers : 1
[RecordingVM] 🧩 Injected Pauses : 1
[RecordingVM] 🔢 Total Words      : 27
[RecordingVM] 🗂  Master Segments  : 29
[RecordingVM] 📜 Raw Transcript (171 chars):
─────────────────────────────────────────────────────
Halo semuanya nama saya Abil hari ini saya akan melakukan presentasi mengenai desain UI sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai
─────────────────────────────────────────────────────
[RecordingVM] 📜 Annotated Transcript (191 chars):
─────────────────────────────────────────────────────
halo semuanya nama saya abil hari ini saya akan melakukan presentasi... mengenai desain ui [pause] [filler] sebenarnya ada beberapa hal penting yang harus kita perhatikan jadi mari kita mulai
═════════════════════════════════════════════════════
```
</details>

---

## 3. Analisis Bug

1. **Jeda Tidak Dikenali sebagai `[pause]` Akibat Threshold**
   Pada *Try 2 (Log terbaru)*, speaker melakukan jeda panjang sekitar 1.4 detik (`Silence interrupted by sound at 8.80. Short silence detected. Dur: 1.40s`). Namun, karena `pauseMinimumDuration` diatur ke `1.5` detik, jeda ini tidak diakui sebagai pause yang valid dan hanya dicatat sebagai `Short silence`, sehingga `TranscriptAnnotationMerger` (yang hanya merespons `.pause`) gagal menyisipkan token `[pause]`.
2. **Model Whisper Menelan Suara Filler (Swallowed Fillers)**
   Kata "um" dan "eee" sama sekali tidak dikenali oleh WhisperKit (dianggap noise). Sistem mencoba menambalnya lewat *Swallowed Filler* (misal Try 2: `gap: 3.34s`), namun ia hanya menyisipkan tepat **satu** token `[filler]`, yang juga lokasinya belum tentu akurat di sekitar *pause*.
3. **Deteksi Tarikan Kata ("...") Sering Dibatalkan Paksa**
   Kata *"presentasiiii"* gagal dideteksi mendapat `"..."` di Try 1 dan Try 2. Penyebabnya adalah aturan `adjacent silence` (pada `FillerWordDetector.swift` baris 279-293) yang terlalu agresif membatalkan deteksi jika menemukan silence di dekat kata tersebut (`Ignored [mengenai] due to adjacent silence`). Hal ini menyebabkan sistem membatalkan status *stretched* pada kata sebelum jeda secara sepihak.

Tolong bantu perbaiki source code di bawah ini agar sistem lebih luwes dan dapat memenuhi Expected Output.

---

## 4. Source Code (All Related Files)

### 4.1. TranscriptAnnotationMerger.swift
```swift
import Foundation

struct TranscriptAnnotationMerger {
    func merge(
        textResult: FillerResult,
        wordSegments: [WordSegment],
        audioEvents: [FillerEvent]
    ) -> [HighlightedSegment] {
        print("DEBUG TranscriptAnnotationMerger: Merging \(textResult.highlighted.count) words, \(wordSegments.count) whisper segments, \(audioEvents.count) audio events.")
        let words = textResult.highlighted.map {
            HighlightedSegment(word: $0.word, isFiller: $0.isFiller)
        }

        let pauses = audioEvents.filter { $0.type == .pause }

        guard !words.isEmpty else {
            return pauses
                .sorted { $0.start < $1.start }
                .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: false) }
        }

        let alignedWords = align(words: words, with: wordSegments)
        guard !alignedWords.isEmpty else {
            if pauses.isEmpty { return words }
            return appendAudioTokens(to: words, audioEvents: pauses)
        }

        var merged: [HighlightedSegment] = []
        var pauseIndex = 0
        let sortedPauses = pauses.sorted { $0.start < $1.start }

        for (i, word) in alignedWords.enumerated() {
            while pauseIndex < sortedPauses.count,
                  sortedPauses[pauseIndex].start <= word.start {
                if !merged.isEmpty {
                    appendAudioTokenIfNeeded(
                        sortedPauses[pauseIndex],
                        to: &merged,
                        nearbyWords: alignedWords
                    )
                }
                pauseIndex += 1
            }

            if i > 0 {
                let prevEnd = alignedWords[i - 1].end
                let gap = word.start - prevEnd
                if gap > 0.4 && !isGapCoveredBySilence(start: prevEnd, end: word.start, audioEvents: audioEvents) {
                    print("DEBUG TranscriptAnnotationMerger: Detected swallowed filler in gap [\(String(format: "%.2f", prevEnd))-\(String(format: "%.2f", word.start))]s (gap: \(String(format: "%.2f", gap))s)")
                    merged.append(HighlightedSegment(word: "[filler]", isFiller: true))
                }
            }

            merged.append(word.segment)
        }

        if alignedWords.count < words.count {
            merged.append(contentsOf: words.dropFirst(alignedWords.count))
        }

        return merged
    }

    private func align(
        words: [HighlightedSegment],
        with wordSegments: [WordSegment]
    ) -> [TimedHighlightedSegment] {
        zip(words, wordSegments).map { word, segment in
            TimedHighlightedSegment(
                segment: word,
                start: segment.start,
                end: segment.end
            )
        }
    }

    private func appendAudioTokens(
        to words: [HighlightedSegment],
        audioEvents: [FillerEvent]
    ) -> [HighlightedSegment] {
        words + audioEvents
            .sorted { $0.start < $1.start }
            .map { HighlightedSegment(word: $0.type.transcriptToken, isFiller: true) }
    }

    private func appendAudioTokenIfNeeded(
        _ event: FillerEvent,
        to merged: inout [HighlightedSegment],
        nearbyWords: [TimedHighlightedSegment]
    ) {
        guard !isDuplicatedByTextFiller(event, nearbyWords: nearbyWords) else { 
            print("DEBUG TranscriptAnnotationMerger: Pause at \(event.start) ignored (duplicated by text filler)")
            return 
        }

        let token = event.type.transcriptToken
        guard merged.last?.word != token else { return }

        print("DEBUG TranscriptAnnotationMerger: Appending pause token [pause] into transcript.")
        merged.append(
            HighlightedSegment(
                word: token,
                isFiller: false
            )
        )
    }

    private func isGapCoveredBySilence(start: TimeInterval, end: TimeInterval, audioEvents: [FillerEvent]) -> Bool {
        let gapDuration = end - start
        guard gapDuration > 0 else { return true }

        let relevantSilences = audioEvents
            .filter { $0.end > start && $0.start < end }
            .sorted { $0.start < $1.start }

        var cursor = start
        for silence in relevantSilences {
            let silenceStart = max(start, silence.start)
            if cursor < silenceStart {
                let soundDuration = silenceStart - cursor
                if soundDuration > 0.3 {
                    print("DEBUG TranscriptAnnotationMerger: Sound portion [\(String(format: "%.2f", cursor))-\(String(format: "%.2f", silenceStart))]s = \(String(format: "%.2f", soundDuration))s (pre-silence)")
                    return false
                }
            }
            cursor = max(cursor, min(end, silence.end))
        }

        if cursor < end {
            let soundDuration = end - cursor
            if soundDuration > 0.3 {
                print("DEBUG TranscriptAnnotationMerger: Sound portion [\(String(format: "%.2f", cursor))-\(String(format: "%.2f", end))]s = \(String(format: "%.2f", soundDuration))s (post-silence)")
                return false
            }
        }
        return true
    }

    private func isDuplicatedByTextFiller(
        _ event: FillerEvent,
        nearbyWords: [TimedHighlightedSegment]
    ) -> Bool {
        nearbyWords.contains { word in
            guard word.segment.isFiller else { return false }
            return word.start < (event.end - 0.3) && word.end > (event.start + 0.3)
        }
    }
}

private struct TimedHighlightedSegment {
    let segment: HighlightedSegment
    let start: TimeInterval
    let end: TimeInterval
}
```

### 4.2. FillerWordDetector.swift
```swift
import Foundation
import NaturalLanguage

struct FillerResult {
    let fillerCount: Int
    let totalWords: Int
    let highlighted: [(word: String, isFiller: Bool)]
}

struct FillerWordDetector {
    static let defaultFillers: Set<String> = ["e", "m", "eh", "em", "ah", "oh", "um", "hmm", "anu", "gitu", "gini", "kan", "dong", "deh", "sih", "loh", "nah", "nih", "tuh", "yah", "ya", "kayak", "kaya", "soalnya", "sebenarnya"]
    
    private let fillerSet: Set<String>
    private let fillerPhrases: [String] = ["ya kan", "gitu kan", "gimana ya", "kayak gitu", "maksud saya", "dalam artian", "kurang lebih", "kira kira"]
    
    init() {
        self.fillerSet = Self.defaultFillers
    }
    
    func analyze(_ text: String, wordSegments: [WordSegment] = [], audioEvents: [FillerEvent] = []) -> FillerResult {
        var stretchThresholdRatio: Double = 0.15
        var avgRatio: Double = 0.08
        if !wordSegments.isEmpty {
            let trimSet = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)
            let validSegments = wordSegments.filter { $0.word.trimmingCharacters(in: trimSet).count > 0 }
            if !validSegments.isEmpty {
                let ratios = validSegments.map { ($0.end - $0.start) / Double($0.word.trimmingCharacters(in: trimSet).count) }
                let avg = ratios.reduce(0, +) / Double(ratios.count)
                let variance = ratios.map { pow($0 - avg, 2) }.reduce(0, +) / Double(ratios.count)
                let stdDev = sqrt(variance)
                avgRatio = avg
                stretchThresholdRatio = max(0.12, min(avg + (2.0 * stdDev), 0.4))
            }
        }
        
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        
        var words: [String] = []
        var isFillers: [Bool] = []
        var segmentIndex = 0
        
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let tokenWord = String(text[range]).lowercased()
            let rawToken = String(text[range])
            
            let isDictFiller = fillerSet.contains(tokenWord)
            let isRepetition = isRepetitionSound(tokenWord)
            let isTextStretch = isStretchedWord(rawToken)
            let isAcousticStretch = isAcousticallyStretched(
                segmentIndex: &segmentIndex,
                wordSegments: wordSegments,
                audioEvents: audioEvents,
                tokenWord: tokenWord,
                stretchThresholdRatio: stretchThresholdRatio,
                avgRatio: avgRatio
            )
            
            let isFiller = isDictFiller || isRepetition || isTextStretch || isAcousticStretch
            
            var displayWord = tokenWord
            if isTextStretch || isAcousticStretch {
                displayWord += "..."
            }
            
            words.append(displayWord)
            isFillers.append(isFiller)
            return true
        }
        
        let phraseHits = phraseCount(in: text)
        let fillerCount = isFillers.filter { $0 }.count + phraseHits
        let highlighted = zip(words, isFillers).map { (word: $0.0, isFiller: $0.1) }
        
        return FillerResult(
            fillerCount: fillerCount,
            totalWords: words.count,
            highlighted: highlighted
        )
    }
    
    private func isRepetitionSound(_ word: String) -> Bool {
        guard word.count >= 2 else { return false }
        let chars = Set(word)
        let hesitationChars: Set<Character> = ["e", "a", "o", "u", "h", "m", "n"]
        return chars.count == 1 && !chars.isDisjoint(with: hesitationChars)
    }
    
    private func isStretchedWord(_ rawToken: String) -> Bool {
        if rawToken.hasSuffix("...") || rawToken.hasSuffix("…") {
            let stripped = rawToken.trimmingCharacters(in: .punctuationCharacters)
            return stripped.count >= 2
        }
        
        let stripped = rawToken.trimmingCharacters(in: .punctuationCharacters)
        guard stripped.count >= 3 else { return false }
        
        let chars = Array(stripped)
        let last = chars.last!
        
        var trailingCount = 0
        for ch in chars.reversed() {
            guard ch == last else { break }
            trailingCount += 1
        }
        
        let isPureRepetition = Set(chars).count == 1
        return trailingCount >= 3 && !isPureRepetition
    }
    
    private func isAcousticallyStretched(
        segmentIndex: inout Int,
        wordSegments: [WordSegment],
        audioEvents: [FillerEvent],
        tokenWord: String,
        stretchThresholdRatio: Double,
        avgRatio: Double
    ) -> Bool {
        let trimSet = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)
        let cleanToken = tokenWord.lowercased().trimmingCharacters(in: trimSet)
        guard !cleanToken.isEmpty else { return false }
        
        let lookaheadLimit = min(segmentIndex + 3, wordSegments.count)
        
        for i in segmentIndex..<lookaheadLimit {
            let segment = wordSegments[i]
            let cleanWhisper = segment.word.lowercased().trimmingCharacters(in: trimSet)
            
            let isMatch = cleanWhisper == cleanToken ||
                          (cleanWhisper.count >= 4 && cleanToken.count >= 4 &&
                          (cleanWhisper.hasPrefix(cleanToken) || cleanToken.hasPrefix(cleanWhisper)))
            
            if isMatch {
                segmentIndex = i + 1
                
                let duration = segment.end - segment.start
                let charCount = Double(max(1, cleanWhisper.count))
                let ratio = duration / charCount
                
                var isStretched = duration >= 0.8 && ratio >= stretchThresholdRatio
                
                if isStretched {
                    let proximityThreshold: Double = 0.8
                    let nearSilence = audioEvents.contains { silence in
                        let nearEnd = abs(silence.start - segment.end) < proximityThreshold
                        let nearStart = abs(silence.end - segment.start) < proximityThreshold
                        let overlaps = min(segment.end, silence.end) - max(segment.start, silence.start) > 0
                        return nearEnd || nearStart || overlaps
                    }
                    if nearSilence {
                        print("DEBUG AcousticStretch: Ignored [\(cleanToken)] due to adjacent silence (Whisper timestamp bug).")
                        isStretched = false
                    }
                }
                
                if !isStretched && segmentIndex < wordSegments.count {
                    let nextSegment = wordSegments[segmentIndex]
                    let gapToNext = nextSegment.start - segment.end
                    let nextDuration = nextSegment.end - nextSegment.start
                    let nextWord = nextSegment.word.trimmingCharacters(in: trimSet)
                    let nextCharCount = Double(max(1, nextWord.count))
                    let nextRatio = nextDuration / nextCharCount
                    
                    let stretchableVowels: Set<Character> = ["a", "e", "i", "o", "u"]
                    let endsWithStretchable = cleanToken.last.map { stretchableVowels.contains($0) } ?? false
                    
                    let proximityThreshold: Double = 0.8
                    let nextNearSilence = audioEvents.contains { silence in
                        let nearEnd = abs(silence.start - nextSegment.end) < proximityThreshold
                        let nearStart = abs(silence.end - nextSegment.start) < proximityThreshold
                        let overlaps = min(nextSegment.end, silence.end) - max(nextSegment.start, silence.start) > 0
                        return nearEnd || nearStart || overlaps
                    }
                    
                    if gapToNext < 0.15 && nextRatio > (avgRatio * 1.5) && nextNearSilence && endsWithStretchable {
                        let expectedNextDuration = max(0.5, nextCharCount * avgRatio)
                        let stolenDuration = max(0, nextDuration - expectedNextDuration)
                        let redistributedDuration = duration + stolenDuration
                        let redistributedRatio = redistributedDuration / max(1.0, charCount)
                        
                        if redistributedDuration >= 0.7 && redistributedRatio >= (stretchThresholdRatio * 0.9) {
                            print("DEBUG AcousticStretch: Duration Redistribution: '\(cleanToken)' actual=\(String(format: "%.2f", duration))s + stolen=\(String(format: "%.2f", stolenDuration))s from '\(nextWord)' → total=\(String(format: "%.2f", redistributedDuration))s, ratio=\(String(format: "%.3f", redistributedRatio)) (threshold=\(String(format: "%.3f", stretchThresholdRatio))) → STRETCHED")
                            isStretched = true
                        }
                    }
                }
                
                if isStretched {
                    print("DEBUG AcousticStretch: [\(cleanToken)] dur=\(String(format: "%.2f", duration))s, chars=\(Int(charCount)), ratio=\(String(format: "%.3f", ratio)) (threshold=\(String(format: "%.3f", stretchThresholdRatio))) -> STRETCHED")
                }
                return isStretched
            }
        }
        
        return false
    }
    
    private func phraseCount(in text: String) -> Int {
        let lowercased = text.lowercased()
        return fillerPhrases.reduce(0) { count, phrase in
            count + lowercased.components(separatedBy: phrase).count - 1
        }
    }
}
```

### 4.3. AudioFillerDetector.swift
```swift
import AVFoundation
import Foundation

protocol AudioFillerDetecting: AnyObject {
    func start()
    func process(_ event: AudioBufferEvent)
    func stop() -> [FillerEvent]
    func reset()
}

final class HeuristicAudioFillerDetector: AudioFillerDetecting {
    fileprivate struct BufferFeatures {
        let start: TimeInterval
        let end: TimeInterval
        let rms: Float
    }

    private let processingQueue = DispatchQueue(label: "PresentationCoach.AudioFillerDetector", qos: .userInitiated)
    private let silenceThreshold: Float = 0.015
    private let pauseMinimumDuration: TimeInterval = 1.5
    private let mergeGap: TimeInterval = 0.22

    private var isRunning = false
    private var events: [FillerEvent] = []
    private var silenceStart: TimeInterval?
    private var silenceEnd: TimeInterval?

    // (Omitted standard audio buffer reading logic for brevity, the logic generates FillerEvent of type .pause or .shortSilence)
    
    func stop() -> [FillerEvent] {
        return processingQueue.sync {
            finalizePause(endingAt: nil)
            isRunning = false
            return events.sorted { $0.start < $1.start }
        }
    }

    // ...
}
```

### 4.4. RecordingViewModel.swift (Snippet at Stop)
```swift
        // Inside stopRecording() in RecordingViewModel.swift
        let masterSegments = lastFillerResult.map {
            transcriptAnnotationMerger.merge(
                textResult: $0,
                wordSegments: wordSegments,
                audioEvents: detectedFillerEvents
            )
        } ?? []
        let injectedFillerCount = masterSegments.filter { $0.word == "[filler]" }.count
        
        // This is where the Annotated Transcript is printed:
        let fullAnnotatedTranscript = masterSegments.map { $0.word }.joined(separator: " ")
```

### 4.5. Models
```swift
// WordSegment.swift
struct WordSegment: Identifiable, Hashable {
    let id = UUID()
    let word: String
    let start: TimeInterval
    let end: TimeInterval
    let confidence: Float
}

// TranscriptModels.swift
struct HighlightedSegment {
    let word: String
    let isFiller: Bool
}

struct FillerEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    let start: TimeInterval
    let end: TimeInterval
    let type: FillerType
    let confidence: Float
    // ...
}

enum FillerType: String, Codable, CaseIterable, Hashable {
    case pause
    case shortSilence
    var transcriptToken: String { "[pause]" }
}
```
