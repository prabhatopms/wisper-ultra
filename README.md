# WisperUltra

Voice-to-notes iOS app with world-class transcription, AI enhancement, and automatic Google Drive sync.

## What It Does

1. Say **"Hey Siri, record a note in WisperUltra"** → app opens in recording mode
2. Record anything — project ideas, code instructions, thoughts
3. Audio is sent to **Gemini 2.0 Flash** — transcription, enhancement, and triage happen in a single API call
4. **Gemini** produces three versions automatically:
   - `original.md` — clean transcript, punctuation fixed
   - `enhanced.md` — rambling removed, clear prose
   - `claude_prompt.md` — ready-to-paste prompt for Claude Code
5. Note is filed in **Google Drive** under the detected project:

```
WisperUltra/
  Work/
    DF in Studio Canvas/
      2026-05-16_14-30-22/
        original.md
        enhanced.md
        claude_prompt.md
        metadata.json
  Personal/
    General/
      ...
```

## Setup

### Prerequisites

- Xcode 15+ (download from App Store)
- An iPhone with iOS 17+
- Apple Developer account (free account works for personal device testing)

### API Keys You Need

| Service | Where to get it |
|---------|----------------|
| Gemini API key | aistudio.google.com → Get API key |
| Google Client ID | See Google Drive setup below |

### Google Drive Setup

1. Go to [console.cloud.google.com](https://console.cloud.google.com)
2. Create a new project (e.g. "WisperUltra")
3. Enable the **Google Drive API**
4. Go to **Credentials** → **Create Credentials** → **OAuth Client ID**
5. Application type: **iOS**
6. Bundle ID: `com.wisperultra.app`
7. Copy the **Client ID** (looks like `xxxx.apps.googleusercontent.com`)

### Build & Run

```bash
# Clone / open the project
open /Users/prabhatkumar/Code/wisperultra/WisperUltra.xcodeproj
```

In Xcode:
1. Select the `WisperUltra` scheme
2. Set your **Signing Team**: Xcode → WisperUltra target → Signing & Capabilities → Team
3. Connect your iPhone
4. Press **⌘R** to build and run

### First Launch

1. Open the app → tap **Settings** tab
2. Enter your **Gemini API key** → Save
3. Enter your **Google Client ID** → tap **Connect Google Drive** → authorize
4. Go back to the **Record** tab

### Siri Setup

The Siri shortcut is registered automatically. You can trigger it immediately:

> "Hey Siri, record a note in WisperUltra"

To customize the phrase: **Settings → Siri & Search → WisperUltra → Record a Voice Note**

## Usage Example

You say:
> "I was thinking about the project I'm working on called DF in Studio Canvas. Here are the changes I want Claude to do. The key column should be the first column and the join node shouldn't have the name defined on the join itself."

You get:

**original.md**
```
I was thinking about the project I'm working on called DF in Studio Canvas. Here are the changes I want Claude to do. The key column should be the first column and the join node shouldn't have the name defined on the join itself.
```

**enhanced.md**
```
For the DF in Studio Canvas project: the key column should be the first column, and the join node should not have its name defined on the join itself.
```

**claude_prompt.md**
```
In the DF in Studio Canvas project, make two changes: (1) move the key column to be the first column in the table, and (2) remove the name definition from the join node — it should not be defined directly on the join.
```

Saved automatically to: `WisperUltra/Work/DF in Studio Canvas/2026-05-16_14-30-22/`

## Project Structure

```
WisperUltra/
├── App/
│   ├── WisperUltraApp.swift      # App entry point
│   └── AppState.swift            # Global state, recording pipeline
├── Models/
│   ├── Note.swift
│   ├── Project.swift
│   └── ProcessingResult.swift
├── Services/
│   ├── AudioRecorderService.swift    # AVFoundation recording
│   ├── GeminiService.swift           # Gemini 2.0 Flash — audio → 3 versions + triage
│   └── GoogleDriveService.swift      # OAuth2 + Drive REST API
├── Intents/
│   └── RecordNoteIntent.swift        # Siri App Intent
├── Views/
│   ├── ContentView.swift             # Tab bar
│   ├── RecordingView.swift           # Main record screen
│   ├── NoteDetailView.swift          # View note (3 tabs + copy)
│   ├── ProjectsView.swift            # Browse by project
│   └── SettingsView.swift            # API keys, Drive auth
├── Utilities/
│   └── KeychainHelper.swift          # Secure key storage
└── Resources/
    ├── Info.plist
    └── WisperUltra.entitlements
```

## Regenerating the Xcode Project

If you add new files, regenerate with:

```bash
xcodegen generate
```

(Install xcodegen: `brew install xcodegen`)
