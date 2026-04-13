# Voice Terminal — Real-time Voice Assistant for Terminal/IDE

Stream Claude AI responses directly to your speakers in real-time.

**Pipeline:** Prompt → Claude streaming → Sentence buffer → VibeVoice TTS → Speaker

---

## Hardware Requirements

### Mức tối thiểu để chạy được (không realtime)

| Thành phần | Yêu cầu tối thiểu |
|---|---|
| CPU | Apple Silicon M1 / Intel i7 gen 8+ |
| RAM | 8 GB (model chiếm ~4–5 GB khi chạy) |
| GPU | Không bắt buộc — có thể chạy CPU-only |
| Disk | 5 GB trống (model download ~2 GB) |
| Python | 3.9+ |
| OS | macOS 12+ hoặc Linux (Ubuntu 20.04+) |

### Mức khuyến nghị để đạt realtime (~200ms latency)

| Thành phần | Khuyến nghị |
|---|---|
| GPU | **NVIDIA T4 / RTX 3060+** hoặc **Apple M4 Pro** |
| VRAM / Unified Memory | **8 GB+** (model dùng ~2.5 GB bfloat16 trên CUDA, ~5 GB float32 trên MPS) |
| RAM hệ thống | **16 GB+** |
| Disk | 10 GB trống |

### Bảng so sánh thực tế (đo trên câu 20 từ)

| Thiết bị | RTF | First chunk | Ghi chú |
|---|---|---|---|
| NVIDIA T4 | ~0.5x | ~200 ms | Realtime ✅ |
| Apple M4 Pro | ~0.8x | ~200 ms | Realtime ✅ |
| Apple M1 Pro (16GB) | ~5.9x | ~22 s | Không realtime ⚠️ |
| CPU-only | >10x | >60 s | Chỉ để test ❌ |

> RTF < 1.0 = realtime (generate nhanh hơn độ dài audio)

### Chú ý về Apple Silicon (Unified Memory)

Apple Silicon không tách biệt RAM và VRAM — cả hai dùng chung một pool gọi là **Unified Memory**.
Model chạy trên MPS dùng **float32** (thay vì bfloat16 trên CUDA) nên tốn gấp đôi bộ nhớ.
Máy 8 GB Unified Memory sẽ rất tight; khuyến nghị tối thiểu **16 GB**.

### Không có GPU phù hợp?

Dùng chế độ fallback với **pyttsx3** (offline, CPU-only, không cần GPU):
```bash
python3 main.py --fallback "Your question here"
```

---

## Other Requirements

- Python 3.9+
- Homebrew (macOS)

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
