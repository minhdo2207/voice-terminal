# MeetingNotes — Record, Transcribe & Summarize Meetings

Native macOS app (SwiftUI) ghi âm cuộc họp → chuyển thành text → tóm tắt thành structured note bằng Claude.

**Pipeline:** Mic → WAV → Transcription (Apple Speech HOẶC VibeVoice-ASR) → Claude API → Meeting Notes

---

## Tính năng

- 🎙 Ghi âm WAV 16kHz mono với waveform + timer realtime
- 📝 Transcribe 9+ ngôn ngữ (Việt, Anh, Nhật, Hàn, Trung, Pháp, Tây Ban Nha, Đức, …)
  - **Apple Speech Framework** — on-device, miễn phí, không cần server
  - **VibeVoice-ASR** — chất lượng cao hơn, hỗ trợ speaker diarization + 60 phút audio
- ✨ Summarize bằng Claude API — title, summary bullets, action items, decisions, follow-ups
- 💾 Local storage (JSON), list meetings, share markdown
- 🔑 Hỗ trợ **Claude Pro OAuth token** (không cần mua API credit riêng)

---

## Hardware Requirements

### Chạy tối thiểu (chỉ Apple Speech + Claude API)

| Thành phần | Yêu cầu |
|---|---|
| macOS | 14+ (Sonoma) |
| RAM | 4 GB |
| CPU | Apple Silicon hoặc Intel |
| Disk | 500 MB |
| GPU | Không cần |

→ Apple Speech chạy on-device (CPU/Neural Engine), Claude API chạy trên cloud.

### Chạy full pipeline với VibeVoice-ASR (local)

**Option A — Mac Apple Silicon (MPS):**

| Thành phần | Tối thiểu | Khuyến nghị |
|---|---|---|
| Chip | M1 Pro | **M4 Pro / M3 Max** |
| Unified Memory | 16 GB | **32 GB+** |
| Disk | 20 GB | 30 GB |
| OS | macOS 14+ | macOS 15+ |

⚠️ VibeVoice-ASR là model **7B parameters**. Trên M1 Pro 16GB sẽ **rất tight** (model ~14GB fp16). Khuyến nghị M4 Pro 32GB.

**Option B — NVIDIA Server (khuyến nghị cho production):**

| Thành phần | Yêu cầu |
|---|---|
| GPU | **NVIDIA T4 / RTX 3060+** (tối thiểu 12 GB VRAM) |
| GPU khuyến nghị | RTX 4090 / A100 / H100 |
| VRAM | 12+ GB (bfloat16) — flash-attention khuyến nghị |
| RAM | 16 GB+ |
| CUDA | 11.8+ |
| OS | Linux (Ubuntu 22.04+) hoặc Docker |

---

## Installation

### 1. Clone

```bash
git clone https://github.com/minhdo2207/voice-terminal.git
cd voice-terminal/MeetingNotes-Mac
```

### 2. Cài Claude API key

**Cách A — Dùng Claude Pro subscription (miễn phí nếu đã có Pro):**

```bash
# Trích token OAuth từ Claude Code CLI (cần login Claude Code trước)
TOKEN=$(security find-generic-password -s "Claude Code-credentials" -w \
  | python3 -c "import json,sys; print(json.loads(sys.stdin.read())['claudeAiOauth']['accessToken'])")
defaults write com.meetingnotes.app anthropic_api_key -string "$TOKEN"
```

App tự detect OAuth token (`sk-ant-oat-*`) và dùng Bearer auth + subscription quota của bạn.

**Cách B — Dùng API key trả phí:**

Lấy key tại [console.anthropic.com](https://console.anthropic.com) → paste vào Settings tab trong app.

### 3. Build & Run (Mac)

```bash
cd MeetingNotes-Mac
swift build

# Tạo .app bundle (để app có icon trong Dock, request mic permission đúng)
APP_DIR=./MeetingNotes.app
mkdir -p "$APP_DIR/Contents/MacOS"
cp .build/arm64-apple-macosx/debug/MeetingNotes "$APP_DIR/Contents/MacOS/"
cp Info.plist "$APP_DIR/Contents/Info.plist"  # nếu không có, xem PLAN.md mẫu
codesign --force --deep --sign - "$APP_DIR"
open "$APP_DIR"
```

Lần đầu chạy sẽ xin quyền **Microphone** và **Speech Recognition** — chọn Allow.

---

## Cài VibeVoice-ASR Server

### Option A — Mac Apple Silicon (MPS, không cần GPU NVIDIA)

```bash
# 1. Clone VibeVoice vào home
git clone https://github.com/microsoft/VibeVoice.git ~/VibeVoice

# 2. Cài Python deps (system Python 3.9 trên macOS)
PY=/Library/Developer/CommandLineTools/usr/bin/python3
$PY -m pip install --user torch transformers==4.51.3 accelerate
$PY -m pip install --user fastapi uvicorn python-multipart
$PY -m pip install --user soundfile librosa
$PY -m pip install --user -e ~/VibeVoice --no-deps
$PY -m pip install --user diffusers ml-collections lazy_loader llvmlite

# 3. Start server (lần đầu download model ~14GB)
cd MeetingNotes-Mac/..  # thư mục chứa vibevoice_asr_server.py
$PY vibevoice_asr_server.py --device mps --port 8000
```

Hoặc chạy background:
```bash
nohup $PY vibevoice_asr_server.py --device mps --port 8000 \
  > /tmp/vibevoice_asr.log 2>&1 &
```

Chờ thấy:
```
INFO: Uvicorn running on http://0.0.0.0:8000
```

Sau đó trong app → Settings → toggle **Use VibeVoice-ASR Server** → URL `http://localhost:8000`.

> ⚠️ **Mac M1 Pro 16GB:** VibeVoice-ASR-7B fp16 chiếm ~14GB Unified Memory, có thể crash hoặc swap nặng. Đo thử: RTF ~5x–10x trên M1 Pro (1 phút audio cần 5-10 phút inference). M4 Pro 32GB khả dụng hơn.

### Option B — NVIDIA GPU Server

```bash
# 1. Khởi động Docker container (có CUDA + flash-attention sẵn)
sudo docker run --privileged --net=host --ipc=host \
  --ulimit memlock=-1:-1 --ulimit stack=-1:-1 \
  --gpus all --rm -it \
  nvcr.io/nvidia/pytorch:25.12-py3

# 2. Trong container:
git clone https://github.com/microsoft/VibeVoice.git
cd VibeVoice
pip install -e .
pip install fastapi uvicorn python-multipart soundfile librosa

# 3. Copy wrapper server
# Tải vibevoice_asr_server.py từ repo này vào container, rồi:
python vibevoice_asr_server.py --device cuda --port 8000 --host 0.0.0.0
```

Hoặc dùng trực tiếp Gradio demo của Microsoft (port 7860):
```bash
python demo/vibevoice_asr_gradio_demo.py --model_path microsoft/VibeVoice-ASR
```

Expose server cho app client:
- Cùng LAN: app → Settings → URL `http://<server-ip>:8000`
- Remote: dùng `ngrok http 8000` → paste URL ngrok vào Settings
- Production: reverse proxy (Caddy/nginx) + HTTPS

### Benchmark (đo thực tế 1 phút audio)

| Thiết bị | Device | Dtype | RTF | Notes |
|---|---|---|---|---|
| NVIDIA H100 | cuda | bfloat16 | ~0.1x | Với flash-attention-2 ✅ |
| NVIDIA T4 | cuda | bfloat16 | ~0.3x | Realtime ✅ |
| Apple M4 Pro 48GB | mps | float16 | ~1.5x | Chạy được, không realtime ⚠️ |
| Apple M1 Pro 16GB | mps | float16 | ~6x+ | Tight memory, swap nhiều ❌ |

> RTF < 1.0 = realtime. RTF = 5x nghĩa là 1 phút audio cần 5 phút xử lý.

---

## Cấu trúc project

```
MeetingNotes-Mac/
├── Package.swift
├── README.md
└── Sources/MeetingNotes/
    ├── MeetingNotesApp.swift      # App entry
    ├── Models/
    │   └── Meeting.swift          # @Observable model + JSON store
    ├── Services/
    │   ├── AudioRecorder.swift    # AVAudioRecorder, WAV 16kHz
    │   ├── TranscriptionService.swift  # Apple Speech + VibeVoice-ASR
    │   └── ClaudeService.swift    # Claude API (API key + OAuth)
    └── Views/
        ├── ContentView.swift      # Tab navigation
        ├── RecordView.swift       # Record UI
        ├── MeetingListView.swift  # Sidebar list
        ├── MeetingDetailView.swift # Transcript + Summary
        └── SettingsView.swift     # Config

vibevoice_asr_server.py            # FastAPI wrapper for VibeVoice-ASR
```

---

## Troubleshooting

**App im lặng không ghi âm:**
→ System Settings → Privacy & Security → Microphone → enable MeetingNotes

**Transcript ra sai ngôn ngữ:**
→ Settings → Language → chọn đúng ngôn ngữ audio

**Claude API báo 401 Unauthorized:**
→ OAuth token hết hạn. Chạy lại lệnh `defaults write ...` ở phần Installation.

**VibeVoice-ASR OOM trên M1 Pro:**
→ Model 7B quá lớn cho 16GB Unified Memory. Dùng Apple Speech hoặc chuyển sang NVIDIA server.

**VibeVoice server download stuck:**
→ Kiểm tra `du -sh ~/.cache/huggingface/hub/` — progress không? Check network. Có thể retry.

---

## License

MIT (app code). VibeVoice-ASR model weights thuộc license riêng của Microsoft.
