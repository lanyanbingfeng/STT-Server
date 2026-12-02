@echo off
cd /d %~dp0
set MODEL_DIR=models\speech-recognition\sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09
if exist "%MODEL_DIR%\model.int8.onnx" if exist "%MODEL_DIR%\tokens.txt" (
    echo [STT] 模型已存在，无需下载。
    if /i not "%~1"=="nopause" pause
    exit /b 0
)
echo [STT] 开始下载 SenseVoice int8 模型（约 237MB）...
echo [STT] 使用国内镜像 hf-mirror.com
set BASE=https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09/resolve/main

if not exist "%MODEL_DIR%" mkdir "%MODEL_DIR%"

echo [STT] 下载 tokens.txt ...
curl -L --retry 3 --retry-delay 2 -o "%MODEL_DIR%\tokens.txt" "%BASE%/tokens.txt" || goto :err

echo [STT] 下载 model.int8.onnx (约 237MB，请耐心等待)...
curl -L --retry 3 --retry-delay 2 -o "%MODEL_DIR%\model.int8.onnx" "%BASE%/model.int8.onnx" || goto :err

rem 校验文件大小，防止镜像返回错误页被当成模型
set MDL_SIZE=0
set TOK_SIZE=0
for %%F in ("%MODEL_DIR%\model.int8.onnx") do set MDL_SIZE=%%~zF
for %%F in ("%MODEL_DIR%\tokens.txt") do set TOK_SIZE=%%~zF
if %MDL_SIZE% LSS 200000000 goto :err
if %TOK_SIZE% LSS 100000 goto :err

echo [STT] 模型下载完成：%MODEL_DIR%
if /i not "%~1"=="nopause" pause
exit /b 0

:err
echo [STT] 下载失败，请检查网络后重试，或手动从 %BASE% 下载 model.int8.onnx 和 tokens.txt 到 %MODEL_DIR%
del /f /q "%MODEL_DIR%\model.int8.onnx" 2>nul
del /f /q "%MODEL_DIR%\tokens.txt" 2>nul
if /i not "%~1"=="nopause" pause
exit /b 1
