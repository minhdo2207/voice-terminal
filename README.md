# Voice Terminal — Real-time Voice Assistant for Terminal/IDE

Stream Claude AI responses directly to your speakers in real-time.

**Pipeline:** Prompt → Claude streaming → Sentence buffer → VibeVoice TTS → Speaker

---

## Requirements

- macOS with Apple Silicon (M1/M2/M3/M4) or NVIDIA GPU
- Python 3.9+
- Homebrew

---

## Installation

### 1. Clone this repo

```bash
git clone <this-repo-url>
cd voice_terminal_project
```

### 2. Install system dependencies

```bash
brew install ffmpeg pkg-config
```

### 3. Install Python dependencies

```bash
pip3 install -r requirements.txt
```

### 4. Install VibeVoice

```bash
git clone https://github.com/microsoft/VibeVoice.git ~/VibeVoice
pip3 install "av>=14.0.0"
pip3 install -e ~/VibeVoice --no-deps
pip3 install transformers==4.51.3 accelerate uvicorn fastapi pydub librosa scipy numba aiortc --no-deps
pip3 install starlette python-multipart diffusers ml-collections lazy_loader llvmlite tokenizers psutil
pip3 install torch --index-url https://download.pytorch.org/whl/cpu
pip3 install "huggingface-hub>=0.30.0,<1.0"
```

### 5. Set Anthropic API key

```bash
export ANTHROPIC_API_KEY="sk-ant-..."
# Hoặc thêm vào ~/.zshrc để lưu vĩnh viễn
echo 'export ANTHROPIC_API_KEY="sk-ant-..."' >> ~/.zshrc
```

---

## Cách chạy

### Bước 1 — Khởi động VibeVoice server

Mở terminal riêng và chạy (chỉ cần làm một lần mỗi lần bật máy):

```bash
# Apple Silicon (M1/M2/M3/M4)
python3 ~/VibeVoice/demo/vibevoice_realtime_demo.py \
    --model_path microsoft/VibeVoice-Realtime-0.5B \
    --device mps \
    --port 3000
```

```bash
# NVIDIA GPU
python3 ~/VibeVoice/demo/vibevoice_realtime_demo.py \
    --model_path microsoft/VibeVoice-Realtime-0.5B \
    --device cuda \
    --port 3000
```

Lần đầu chạy sẽ download model ~2GB. Chờ đến khi thấy:
```
INFO: Application startup complete.
INFO: Uvicorn running on http://0.0.0.0:3000
```

Để chạy server ở background (không cần giữ terminal):
```bash
nohup python3 ~/VibeVoice/demo/vibevoice_realtime_demo.py \
    --model_path microsoft/VibeVoice-Realtime-0.5B \
    --device mps --port 3000 \
    > /tmp/vibevoice_server.log 2>&1 &
echo "Server PID: $!"
```

### Bước 2 — Chạy voice assistant

```bash
cd voice_terminal
python3 main.py "What is a neural network?"
```

---

## Các chế độ sử dụng

| Lệnh | Mô tả |
|------|-------|
| `python3 main.py "câu hỏi"` | Dùng VibeVoice (cần server đang chạy) |
| `python3 main.py --fallback "câu hỏi"` | Dùng pyttsx3 offline (không cần GPU) |
| `python3 main.py --no-tts "câu hỏi"` | Chỉ hiện text, không phát âm thanh |
| `echo "câu hỏi" \| python3 main.py` | Nhận input từ stdin |
| `python3 main.py --model claude-haiku-4-5 "câu hỏi"` | Dùng model nhẹ hơn, nhanh hơn |
| `python3 main.py --voice-server ws://localhost:3000 "..."` | Chỉ định URL server |

---

## Cấu trúc project

```
voice_terminal/
├── main.py          # CLI entry point
├── llm_stream.py    # Claude API streaming (AsyncAnthropic)
├── text_buffer.py   # Sentence boundary detection
├── tts_client.py    # VibeVoice WebSocket + pyttsx3 fallback
└── audio_player.py  # PCM audio playback qua sounddevice
requirements.txt     # Python dependencies
```

---

## Lưu ý

- **M1 Pro:** Không đạt realtime như M4 Pro nhưng vẫn hoạt động tốt
- **VibeVoice chỉ hỗ trợ tiếng Anh** — prompt bằng tiếng Anh để âm thanh chất lượng nhất
- Model không xử lý được code, công thức toán học, hay ký tự đặc biệt
- Input quá ngắn (< 3 từ) có thể bị lỗi — hệ thống đã buffer tối thiểu 6 từ trước khi gửi TTS
- Cần có `ANTHROPIC_API_KEY` — đăng ký tại [console.anthropic.com](https://console.anthropic.com)

---

## Troubleshooting

**Server không khởi động:**
```bash
tail -50 /tmp/vibevoice_server.log
```

**Không nghe thấy âm thanh:**
```bash
# Kiểm tra sounddevice
python3 -c "import sounddevice; print(sounddevice.query_devices())"
```

**Dùng fallback TTS khi không có GPU:**
```bash
python3 main.py --fallback "Hello world"
```

**Kiểm tra server đang chạy:**
```bash
curl http://localhost:3000/config
```
