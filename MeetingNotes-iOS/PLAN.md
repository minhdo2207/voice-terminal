# MeetingNotes iOS App — Kế hoạch chi tiết

Ứng dụng iOS ghi âm cuộc họp, chuyển thành text bằng VibeVoice-ASR, sau đó tóm tắt thành note bằng Claude.

---

## Tổng quan kiến trúc

```
┌──────────────────────────────────────────────────────┐
│                   MeetingNotes App                    │
│                                                      │
│  ┌──────────┐   ┌───────────┐   ┌────────────────┐  │
│  │ Record   │──▶│ Transcribe│──▶│  Summarize     │  │
│  │ (AVAudio)│   │ (Whisper/ │   │  (Claude API)  │  │
│  │          │   │  ASR API) │   │                │  │
│  └──────────┘   └───────────┘   └────────────────┘  │
│       │                               │              │
│       ▼                               ▼              │
│  ┌──────────┐                  ┌────────────────┐   │
│  │ WAV File │                  │  Meeting Note  │   │
│  │ (local)  │                  │  (structured)  │   │
│  └──────────┘                  └────────────────┘   │
└──────────────────────────────────────────────────────┘
```

---

## Tech Stack

| Component | Technology | Lý do |
|-----------|-----------|-------|
| UI | SwiftUI | Native iOS, declarative, nhanh |
| Audio Recording | AVFoundation | Built-in iOS framework |
| Speech-to-Text | Apple Speech framework + VibeVoice-ASR API | Offline fallback + high-quality transcription |
| Summarization | Claude API (Anthropic) | Best-in-class summarization |
| Local Storage | SwiftData | Native persistence, iOS 17+ |
| Networking | URLSession | Built-in, no dependencies |

---

## Các bước triển khai

### Bước 1 — Tạo Xcode project

```
MeetingNotes/
├── MeetingNotesApp.swift        # App entry point
├── Models/
│   └── Meeting.swift            # SwiftData model
├── Views/
│   ├── ContentView.swift        # Tab navigation
│   ├── RecordView.swift         # Ghi âm UI
│   ├── MeetingListView.swift    # Danh sách meetings
│   └── MeetingDetailView.swift  # Chi tiết + summary
├── Services/
│   ├── AudioRecorder.swift      # AVAudioRecorder wrapper
│   ├── TranscriptionService.swift # Speech-to-Text
│   └── ClaudeService.swift      # Claude API summarization
├── Info.plist                   # Permissions
└── Assets.xcassets
```

### Bước 2 — Audio Recording

Dùng `AVAudioRecorder` để ghi âm:
- Format: WAV (Linear PCM), 16kHz mono — tối ưu cho ASR
- Lưu file vào app sandbox Documents directory
- UI: nút Record/Stop, hiển thị waveform + timer

Permissions cần thiết:
```
NSMicrophoneUsageDescription: "MeetingNotes cần microphone để ghi âm cuộc họp"
NSSpeechRecognitionUsageDescription: "MeetingNotes cần quyền nhận dạng giọng nói để chuyển âm thanh thành văn bản"
```

### Bước 3 — Speech-to-Text (Transcription)

**Option A — Apple Speech Framework (offline, miễn phí):**
- Dùng `SFSpeechRecognizer` để transcribe audio file
- Hỗ trợ nhiều ngôn ngữ, chạy on-device
- Chất lượng tốt cho cuộc họp tiếng Anh/Việt

**Option B — VibeVoice-ASR API (chất lượng cao hơn):**
- Gửi audio file đến VibeVoice-ASR server qua HTTP
- VibeVoice-ASR hỗ trợ 60 phút audio, có speaker diarization
- Output: Who (Speaker) + When (Timestamp) + What (Content)
- Cần server chạy VibeVoice-ASR (GPU required)

App sẽ hỗ trợ cả hai options — mặc định dùng Apple Speech, chuyển sang VibeVoice khi có server.

### Bước 4 — Summarization bằng Claude API

Gửi transcript đến Claude API để tạo structured meeting notes:

```
System: You are a meeting notes assistant. Given a transcript, create:
1. Title — short title for the meeting
2. Summary — 3-5 bullet points of key discussions
3. Action Items — list of tasks with assignees
4. Decisions — important decisions made
5. Follow-ups — things to follow up on

Keep it concise and actionable.
```

### Bước 5 — Local Storage với SwiftData

```swift
@Model
class Meeting {
    var id: UUID
    var title: String
    var date: Date
    var duration: TimeInterval
    var audioFilePath: String
    var transcript: String
    var summary: String
    var actionItems: String
    var isProcessing: Bool
}
```

### Bước 6 — UI Flow

1. **Home Tab:** Danh sách meetings đã ghi, sorted by date
2. **Record Tab:** Nút ghi âm lớn, timer, waveform animation
3. **Tap vào meeting:** Xem chi tiết — transcript + summary + action items
4. **Share:** Export meeting notes dạng text/markdown

---

## Yêu cầu phần cứng

| Thành phần | Yêu cầu |
|---|---|
| iPhone | iOS 17+ (SwiftData requirement) |
| Xcode | 15+ |
| macOS | 14+ (Sonoma) để build |
| Server (optional) | VibeVoice-ASR server cho transcription chất lượng cao |

---

## API Keys cần thiết

1. **ANTHROPIC_API_KEY** — cho Claude summarization
2. **VibeVoice-ASR server URL** (optional) — nếu dùng VibeVoice thay Apple Speech

---

## Limitations

- Apple Speech Framework: max ~1 phút per request (cần split audio dài)
- VibeVoice-ASR: cần GPU server, chưa có public API
- Claude API: cần internet, có chi phí per-token
- iOS Simulator: microphone không hoạt động — cần real device để test recording
