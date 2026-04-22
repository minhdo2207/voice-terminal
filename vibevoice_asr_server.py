#!/usr/bin/env python3
"""
Simple FastAPI wrapper around VibeVoice-ASR for MeetingNotes app.

POST /transcribe
  multipart/form-data: file=<audio.wav>
  returns: {"text": "...", "segments": [...]}

Runs on Apple Silicon (MPS), CUDA, or CPU — auto-detects.
Based on demo/vibevoice_asr_inference_from_file.py
"""

import io
import os
import sys
import time
import tempfile
import logging
import argparse
import traceback

import json
import torch
import numpy as np
import soundfile as sf
import librosa

# Patch json.dumps to handle torch.dtype (needed because transformers' config.__repr__
# unconditionally json-dumps the config, which contains torch.dtype objects that
# Python's stdlib json can't serialize).
_original_json_dumps = json.dumps
def _safe_dumps(obj, *args, **kwargs):
    kwargs.setdefault("default", lambda o: str(o))
    return _original_json_dumps(obj, *args, **kwargs)
json.dumps = _safe_dumps

from fastapi import FastAPI, UploadFile, File, HTTPException
from fastapi.responses import JSONResponse
from fastapi.middleware.cors import CORSMiddleware
import uvicorn

from vibevoice.modular.modeling_vibevoice_asr import VibeVoiceASRForConditionalGeneration
from vibevoice.processor.vibevoice_asr_processor import VibeVoiceASRProcessor

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
# Transformers' INFO logger tries to json-dump the model config which contains torch.dtype
# objects (not JSON-serializable on older json module). Silence it.
logging.getLogger("transformers").setLevel(logging.WARNING)
import transformers
transformers.logging.set_verbosity_warning()
log = logging.getLogger("vibevoice-asr")


class ASRModel:
    def __init__(self, model_path: str, device: str = "auto"):
        if device == "auto":
            if torch.cuda.is_available():
                device = "cuda"
            elif torch.backends.mps.is_available():
                device = "mps"
            else:
                device = "cpu"

        log.info("Loading VibeVoice-ASR on %s from %s", device, model_path)

        if device == "cuda":
            dtype = torch.bfloat16
            attn_impl = "flash_attention_2"
        elif device == "mps":
            # Use float16 on MPS to fit a 7B model in ~14GB (vs ~28GB fp32).
            # Critical for 16GB M1 machines.
            dtype = torch.float16
            attn_impl = "sdpa"
        else:
            dtype = torch.float32
            attn_impl = "sdpa"

        self.processor = VibeVoiceASRProcessor.from_pretrained(
            model_path,
            language_model_pretrained_name="Qwen/Qwen2.5-7B",
        )
        self.model = VibeVoiceASRForConditionalGeneration.from_pretrained(
            model_path,
            dtype=dtype,
            attn_implementation=attn_impl,
            trust_remote_code=True,
        )
        self.model = self.model.to(device)
        self.model.eval()
        self.device = device
        self.dtype = dtype
        log.info("Model ready on %s (dtype=%s, attn=%s)", device, dtype, attn_impl)

    @torch.inference_mode()
    def transcribe(self, audio_path: str) -> dict:
        # Load audio as 16kHz mono
        audio, sr = sf.read(audio_path)
        if audio.ndim > 1:
            audio = audio.mean(axis=1)
        if sr != 16000:
            audio = librosa.resample(audio.astype(np.float32), orig_sr=sr, target_sr=16000)
        audio = audio.astype(np.float32)

        inputs = self.processor(
            audio=[(audio, 16000)],
            sampling_rate=None,
            return_tensors="pt",
            padding=True,
            add_generation_prompt=True,
        )
        inputs = {k: (v.to(self.device) if isinstance(v, torch.Tensor) else v) for k, v in inputs.items()}

        t0 = time.time()
        output_ids = self.model.generate(
            **inputs,
            max_new_tokens=2048,
            do_sample=False,
            num_beams=1,
            pad_token_id=self.processor.pad_id,
            eos_token_id=self.processor.tokenizer.eos_token_id,
        )
        duration = time.time() - t0
        audio_seconds = len(audio) / 16000.0
        rtf = duration / max(audio_seconds, 0.001)

        # Strip input prefix, slice at EOS
        input_length = inputs["input_ids"].shape[1]
        gen_ids = output_ids[0, input_length:]
        eos_pos = (gen_ids == self.processor.tokenizer.eos_token_id).nonzero(as_tuple=True)[0]
        if len(eos_pos) > 0:
            gen_ids = gen_ids[: eos_pos[0] + 1]

        raw_text = self.processor.decode(gen_ids, skip_special_tokens=True)

        try:
            segments = self.processor.post_process_transcription(raw_text)
        except Exception:
            segments = []

        # Compose a flat plain-text version from segments (Speaker: text)
        if segments:
            flat = "\n".join(f"{s.get('speaker', '?')}: {s.get('text', '')}".strip() for s in segments)
        else:
            flat = raw_text

        log.info("Transcribed %.1fs audio in %.1fs (RTF=%.2fx)", audio_seconds, duration, rtf)

        return {
            "text": flat,
            "raw_text": raw_text,
            "segments": segments,
            "duration": audio_seconds,
            "inference_time": duration,
            "rtf": rtf,
            "device": self.device,
        }


# --- FastAPI app ---
app = FastAPI(title="VibeVoice-ASR Server")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

_model: ASRModel = None


@app.get("/")
def root():
    return {"status": "ok", "model": "VibeVoice-ASR", "device": _model.device if _model else "not_loaded"}


@app.get("/health")
def health():
    return {"ok": True, "device": _model.device if _model else None}


@app.post("/transcribe")
async def transcribe(file: UploadFile = File(...)):
    if _model is None:
        raise HTTPException(503, "Model not loaded yet")

    try:
        data = await file.read()
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
            tmp.write(data)
            tmp_path = tmp.name
        try:
            result = _model.transcribe(tmp_path)
            return JSONResponse(result)
        finally:
            os.unlink(tmp_path)
    except Exception as e:
        log.error("Transcription failed: %s\n%s", e, traceback.format_exc())
        raise HTTPException(500, str(e))


def main():
    global _model
    parser = argparse.ArgumentParser()
    parser.add_argument("--model_path", default="microsoft/VibeVoice-ASR")
    parser.add_argument("--device", default="auto", choices=["auto", "cuda", "mps", "cpu"])
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8000)
    args = parser.parse_args()

    _model = ASRModel(args.model_path, args.device)
    log.info("Starting server on http://%s:%d", args.host, args.port)
    uvicorn.run(app, host=args.host, port=args.port, log_level="info")


if __name__ == "__main__":
    main()
