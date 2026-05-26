# PresentationCoach — Collaboration Guide

> This document is for contributors. It covers how to set up the project, where code lives, how to add new features, and the conventions we follow.

---

## Table of Contents

1. [Getting Started](#getting-started)
2. [Project Structure](#project-structure)
3. [Architecture Rules](#architecture-rules)
4. [Adding a New Feature](#adding-a-new-feature)
5. [Branching & Git Workflow](#branching--git-workflow)
6. [Code Conventions](#code-conventions)
7. [Common Pitfalls](#common-pitfalls)

---

## Getting Started

**Requirements**
- Xcode 16+
- iOS 17+ deployment target
- Swift 5.10+

**Steps**
1. Clone the repo and open `PresentationCoach.xcodeproj` (or `.xcworkspace` if using SPM).
2. Select a real device or simulator running iOS 17+.
3. Build and run. The Whisper model (~632 MB) is bundled under `Resources/` — no download step needed.
4. On first launch the app shows `OnboardingView`. Tap **Get Started** to proceed to `HomeView`. This state is stored in `UserDefaults` under `hasCompletedOnboarding`. To reset it during development, delete the app or clear the key in the scheme's launch arguments.
5. Grant microphone permission when prompted during first recording.

---

## Project Structure

```
PresentationCoach/
├── App/                             # App entry & root navigation
│   ├── AppRouter.swift              # Decides Onboarding vs Home based on @AppStorage
│   └── PresentationCoachApp.swift   # @main, SwiftData modelContainer setup
│
├── Core/                            # Shared, feature-agnostic services
│   ├── Audio/
│   │   └── AudioEngine.swift        # Microphone capture
│   ├── NLP/
│   │   └── FillerWordDetector.swift # Filler word analysis
│   └── Whisper/
│       ├── WhisperRecognizer.swift  # On-device STT
│       └── WordSegment.swift        # Timestamped word model
│
├── Features/                        # One folder per screen/feature
│   ├── Home/
│   │   ├── Views/HomeView.swift
│   │   └── ViewModels/HomeViewModel.swift
│   ├── Onboarding/
│   │   └── Views/OnboardingView.swift   # Sets hasCompletedOnboarding = true
│   ├── Recording/
│   │   ├── Views/RecordingView.swift
│   │   └── ViewModels/RecordingViewModel.swift
│   └── Session/
│       ├── Views/SessionView.swift
│       └── ViewModels/SessionViewModel.swift
│
├── Helpers/                         # App-wide utilities & extensions
│   └── Extensions/
│       └── Color+Extension.swift    # Custom Color helpers/constants
│
├── Models/                          # SwiftData models & plain Codable structs
│   ├── SessionModel.swift           # SpeechSession (@Model) + HighlightedSegment
│   └── AnalysisResult.swift
│
└── Resources/
    ├── openai_whisper-large…turbo_632MB/   # Bundled CoreML model
    └── FillerWords.json             # Filler word list
```

---

## Architecture Rules

We follow **MVVM + Feature-Based** structure. Stick to these rules when contributing:

### 0. App entry & routing lives in `App/`
`PresentationCoachApp.swift` is the `@main` entry — do not move it. `AppRouter.swift` is the single root view responsible for switching between Onboarding and Home. It reads `@AppStorage("hasCompletedOnboarding")` and animates the transition. Do not add other routing logic here.

```swift
// AppRouter controls the root gate — keep it thin
if hasCompletedOnboarding {
    HomeView()
} else {
    OnboardingView()
}
```

To mark onboarding as done from `OnboardingView`, write the key directly:
```swift
UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
// AppRouter's @AppStorage picks this up automatically and transitions to HomeView
```

### 1. One ViewModel per screen
Each `Views/` file has exactly one matching `ViewModels/` file. The View owns a reference to the ViewModel via `@ObservedObject` (or `@StateObject` where the View creates it).

```swift
// ✅ Correct — View receives VM from outside (easier to test/preview)
struct RecordingView: View {
    @ObservedObject var vm: RecordingViewModel
}

// ❌ Wrong — View creates its own VM internally (hard to inject in tests)
struct RecordingView: View {
    @StateObject private var vm = RecordingViewModel()
}
```

### 2. ViewModels are `@MainActor`
All ViewModels must be marked `@MainActor` and `final`. Published state must only be mutated from the main thread.

```swift
@MainActor
final class RecordingViewModel: ObservableObject { ... }
```

### 3. Core services belong in `Core/`, not in Features
`AudioEngine`, `WhisperRecognizer`, and `FillerWordDetector` are shared infrastructure. Do **not** duplicate them inside a feature folder. Instantiate them inside the ViewModel that needs them.

### 4. Models stay in `Models/`
`@Model` classes (SwiftData) and plain `Codable` structs used across features go in `Models/`. Do not define shared data types inside a feature folder.

### 5. Views do no logic
Views call ViewModel methods. They do not call `Core/` services directly. Light helpers (like `stopwatchText(_:)`) are acceptable as private View methods.

---

## Adding a New Feature

Say you're adding a **Dashboard** screen. Follow these steps exactly:

> **Note:** `Onboarding` is a special feature — it has no ViewModel because it has no async logic. Simple one-shot screens like this are fine with just a View. Add a ViewModel only when you have `@Published` state or async work.

**1. Create the folder structure**
```
Features/
└── Dashboard/
    ├── Views/
    │   └── DashboardView.swift
    └── ViewModels/
        └── DashboardViewModel.swift
```

**2. Scaffold the ViewModel**
```swift
import Combine
import Foundation

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published var someState: String = ""
    // Add your logic here
}
```

**3. Scaffold the View**
```swift
import SwiftUI

struct DashboardView: View {
    @ObservedObject var vm: DashboardViewModel

    var body: some View {
        Text(vm.someState)
    }
}

#Preview {
    DashboardView(vm: DashboardViewModel())
}
```

**4. Wire it up in navigation**  
Add the route in `HomeView.swift` (or wherever navigation originates). Pass a fresh `DashboardViewModel()` at the call site.

**5. If you need a new shared model**  
Add it to `Models/`, not inside `Features/Dashboard/`.

---

## Branching & Git Workflow

```
main          — stable, always builds
develop       — integration branch, PRs merge here first
feature/xxx   — your work branch
fix/xxx       — bug fix branch
```

**Branch naming**
```
feature/session-export
feature/dashboard-screen
fix/recording-timer-reset
```

**Typical flow**
```bash
git checkout develop
git pull origin develop
git checkout -b feature/your-feature-name

# ... do your work ...

git push origin feature/your-feature-name
# Open a PR → develop
```

**PR rules**
- Target `develop`, never `main` directly.
- PRs require at least one reviewer before merge.
- Must build without warnings on a real device.
- Include a short description of what changed and why.

---

## Code Conventions

| Topic | Convention |
|---|---|
| Naming | Swift API Design Guidelines — clear at call site |
| Async work | `async/await` + `Task { @MainActor in … }` |
| Combine | Only for bridging non-async publishers (e.g. `whisperRecognizer.$latestError`) |
| Error handling | Surface errors via `@Published var errorMessage: String?` on the ViewModel |
| SwiftData | Insert/save only from the View layer (inside `modelContext`) |
| Previews | Every View must have a `#Preview` block |
| Comments | `// MARK: -` to section ViewModels (e.g. `Recording`, `Private`) |

**`@Published` mutation example**
```swift
// ✅ Always mutate on MainActor
Task { @MainActor in
    self.isRecording = true
}

// ❌ Never mutate from a background thread
DispatchQueue.global().async {
    self.isRecording = true // ← data race
}
```

**SwiftData insert pattern**  
Keep persistence calls in the View, not the ViewModel:
```swift
// In the View
for session in sessions {
    modelContext.insert(session)
}
try? modelContext.save()
```

### 6. Extensions & utilities go in `Helpers/`
Any Swift extension on a system type (e.g. `Color`, `String`, `Date`) or a small stateless utility used across features belongs in `Helpers/Extensions/`. Follow the `TypeName+Extension.swift` naming convention.

```
Helpers/
└── Extensions/
    ├── Color+Extension.swift      # ✅ correct
    └── String+Extension.swift     # ✅ correct
```

Do **not** define extensions on system types inside a feature folder — they won't be reusable and will cause duplication.

---

## Common Pitfalls

**Don't call `audioEngine.start()` more than once**  
`RecordingViewModel.startRecording()` already guards against double-starts with `guard !isRecording, !isStarting`. Do not bypass this.

**Don't add Whisper model files to git**  
The CoreML bundle under `Resources/openai_whisper-large…turbo_632MB/` is large and already tracked via Git LFS (or excluded). Do not re-add or duplicate it.

**`HighlightedSegment` is not a SwiftData `@Model`**  
It's a plain `Codable` struct stored as JSON inside `SpeechSession.highlightedSegmentsData`. Do not try to make it an `@Model` — it will break the schema.

**`stopRecording()` is async — always `await` it**  
It finalizes the Whisper transcription before returning sessions. Calling it without `await` returns an empty array.

```swift
// ✅
let sessions = await vm.stopRecording()

// ❌
let sessions = vm.stopRecording() // won't compile, but don't try workarounds
```

---

Questions? Reach out in the team channel or open a GitHub Discussion.
