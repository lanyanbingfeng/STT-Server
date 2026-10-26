# 通用本地 STT 服务（音频 -> 文本）
#   GET  /health      健康检查 -> {"status":"ok"}
#   POST /recognize   请求体直接放 WAV 二进制 -> {"text":"..."}
# 模型自包含在本目录 models/ 下，可用环境变量覆盖：
#   STT_PORT       端口，默认 9700
#   STT_MODEL_DIR  指定模型目录（需含 model.int8.onnx 与 tokens.txt），默认自动扫描 ./models/speech-recognition/*
#   STT_LANG       识别语言 zh/en/ja/ko/yue/auto，默认 auto（自动检测）
#   STT_THREADS    推理线程数，默认 4
import io
import os
import socket
import threading

import numpy as np
import soundfile as sf
import sherpa_onnx
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

BASE_DIR = os.path.dirname(os.path.abspath(__file__))


def _find_model_dir() -> str:
    env_dir = os.environ.get("STT_MODEL_DIR")
    if env_dir and os.path.exists(os.path.join(env_dir, "model.int8.onnx")):
        return env_dir
    models_root = os.path.join(BASE_DIR, "models", "speech-recognition")
    if os.path.isdir(models_root):
        for name in sorted(os.listdir(models_root)):
            cand = os.path.join(models_root, name)
            if os.path.exists(os.path.join(cand, "model.int8.onnx")):
                return cand
    raise SystemExit(
        f"[STT] model not found under {models_root}. "
        f"Please put the model there or set STT_MODEL_DIR."
    )


MODEL_DIR = _find_model_dir()
LANG = os.environ.get("STT_LANG", "auto")
print(f"[STT] loading SenseVoice model from {MODEL_DIR} (lang={LANG}) ...")
recognizer = sherpa_onnx.OfflineRecognizer.from_sense_voice(
    model=os.path.join(MODEL_DIR, "model.int8.onnx"),
    tokens=os.path.join(MODEL_DIR, "tokens.txt"),
    num_threads=int(os.environ.get("STT_THREADS", "4")),
    use_itn=True,
    language=LANG,
)
print("[STT] model loaded.")

STT_PORT = int(os.environ.get("STT_PORT", "9700"))

# 局域网自动发现：UDP 9701 收到 "AgentNpcSTT.Discover" 广播即回当前端口，
# Unity 端广播一次即可找到本服务，无需扫网段。
DISCOVERY_PORT = 9701
DISCOVERY_MAGIC = b"AgentNpcSTT.Discover"
DISCOVERY_REPLY = f"AgentNpcSTT.Here:{STT_PORT}".encode("ascii")


def _discovery_responder():
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind(("0.0.0.0", DISCOVERY_PORT))
    except OSError:
        print(f"[STT] discovery port {DISCOVERY_PORT} busy, LAN discovery disabled.")
        return
    print(f"[STT] LAN discovery listening on udp/{DISCOVERY_PORT}")
    while True:
        data, addr = sock.recvfrom(256)
        if data == DISCOVERY_MAGIC:
            sock.sendto(DISCOVERY_REPLY, addr)


threading.Thread(target=_discovery_responder, daemon=True).start()

app = FastAPI(title="Generic STT Server", version="1.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health():
    return {"status": "ok", "service": "stt", "port": STT_PORT}


@app.post("/recognize")
async def recognize(request: Request):
    body = await request.body()
    if not body:
        return JSONResponse({"error": "empty body"}, status_code=400)
    try:
        samples, sample_rate = sf.read(io.BytesIO(body), dtype="float32", always_2d=True)
        samples = samples[:, 0]
    except Exception as exc:
        return JSONResponse({"error": f"audio decode failed: {exc}"}, status_code=400)

    if sample_rate != 16000:
        duration = len(samples) / sample_rate
        new_len = int(duration * 16000)
        samples = np.interp(
            np.linspace(0, len(samples) - 1, new_len),
            np.arange(len(samples)),
        ).astype(np.float32)

    stream = recognizer.create_stream()
    stream.accept_waveform(16000, samples)
    recognizer.decode_stream(stream)
    return {"text": stream.result.text.strip()}


if __name__ == "__main__":
    import uvicorn
    print(f"[STT] http on http://0.0.0.0:{STT_PORT}  (health: /health, recognize: POST /recognize)")
    uvicorn.run(app, host="0.0.0.0", port=STT_PORT, log_level="info")
