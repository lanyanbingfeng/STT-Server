@echo off
cd /d %~dp0
rem 通用 STT 服务（音频转文本），端口 9700，绑定 0.0.0.0 供局域网调用
netstat -ano | findstr ":9700 " | findstr "LISTENING" >nul && (echo [STT] 9700 端口已被占用，服务可能已在运行 & pause & exit /b 0)
if not exist .venv (
    echo [STT] 首次运行，创建 Python 虚拟环境并安装依赖...
    python -m venv .venv || (echo 未找到 Python 3.10+，请先安装并加入 PATH & pause & exit /b 1)
    .venv\Scripts\pip install -q -i https://pypi.tuna.tsinghua.edu.cn/simple sherpa-onnx fastapi "uvicorn[standard]" soundfile || (echo 依赖安装失败 & pause & exit /b 1)
)

rem 检查模型是否已存在（models\speech-recognition 下任意子目录，或 STT_MODEL_DIR 指定目录）
set MODEL_FOUND=
for /d %%D in (models\speech-recognition\*) do (
    if exist "%%D\model.int8.onnx" if exist "%%D\tokens.txt" set MODEL_FOUND=1
)
if not defined MODEL_FOUND if defined STT_MODEL_DIR if exist "%STT_MODEL_DIR%\model.int8.onnx" set MODEL_FOUND=1

if not defined MODEL_FOUND (
    echo [STT] 未检测到模型，开始自动下载...
    call download-model.bat nopause
    if errorlevel 1 (
        echo [STT] 模型下载失败，请检查网络后重新运行 start.bat
        pause
        exit /b 1
    )
)

echo [STT] 启动通用 STT 服务，端口 9700，加载模型约 10-30 秒...
.venv\Scripts\python.exe app.py
pause
