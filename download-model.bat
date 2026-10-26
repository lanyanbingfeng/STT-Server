@echo off
cd /d %~dp0
set MODEL_DIR=models\speech-recognition\sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09
if exist "%MODEL_DIR%\model.int8.onnx" (
    echo [STT] 模型已存在，无需下载。
    pause
    exit /b 0
)
echo [STT] 开始下载 SenseVoice int8 模型（约 237MB）...
echo [STT] 国内如速度慢，可将 BASE 换成 https://hf-mirror.com
set BASE=https://huggingface.co/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09/resolve/main

if not exist "%MODEL_DIR%" mkdir "%MODEL_DIR%"

echo [STT] 下载 tokens.txt ...
curl -L -o "%MODEL_DIR%\tokens.txt" "%BASE%/tokens.txt" || goto :err

echo [STT] 下载 model.int8.onnx (约 237MB，请耐心等待)...
curl -L -o "%MODEL_DIR%\model.int8.onnx" "%BASE%/model.int8.onnx" || goto :err

echo [STT] 模型下载完成：%MODEL_DIR%
pause
exit /b 0

:err
echo [STT] 下载失败，请检查网络，或手动从 %BASE% 下载 model.int8.onnx 和 tokens.txt 到 %MODEL_DIR%
pause
exit /b 1
