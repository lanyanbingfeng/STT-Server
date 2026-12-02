# 通用本地 STT 服务（音频转文本）

独立、离线、跨项目可用的语音识别 HTTP 服务。基于 FastAPI + sherpa-onnx SenseVoice，
支持中 / 英 / 日 / 韩 / 粤语自动识别。任何项目（Unity、Web、Python、PICO 头显、其他后端）
只需要调用两个 HTTP 接口，完全不关心模型和 Python 环境。

---

## 一、快速启动（本机已有模型的情况）

双击 `start.bat`，看到 `Application startup complete` 即就绪。

- 本机地址：`http://127.0.0.1:9700`
- 局域网地址：`http://<本机IP>:9700`（同网段的头显、手机、其他电脑都能用）

首次启动会自动创建 `.venv` 并装依赖（约 1-2 分钟）；若 `models/` 为空，还会自动从国内镜像下载模型（约 237MB），下载完成后自动启动服务。

---

## 二、全新机器部署（从 git 克隆后）

### 1. 前置条件

- Windows 10/11（Linux/macOS 同样可跑，见文末）
- Python 3.10+ 已安装并加入 PATH

### 2. 克隆后执行

```bat
start.bat
```

脚本会自动：建虚拟环境 → 装依赖 → 加载模型 → 起服务。

### 3. 模型下载（`start.bat` 会自动完成，无需手动操作）

`start.bat` 检测不到模型时会自动调用 `download-model.bat` 从 hf-mirror 镜像下载（约 237MB）；
也可以单独运行 `download-model.bat`，或手动从下面地址下载后解压：

- 模型仓库：<https://huggingface.co/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09>
- 解压后目录结构必须是：

```
models/
└── speech-recognition/
    └── sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09/
        ├── model.int8.onnx
        └── tokens.txt
```

> 也可以把已有机器上整个 `models/` 文件夹直接拷过来，效果一样。

---

## 三、接口文档

### `GET /health`

健康检查。返回：
```json
{"status": "ok", "service": "stt", "port": 9700}
```

### `POST /recognize`

把一段音频转成文字。

| 项 | 说明 |
|---|---|
| URL | `http://<host>:9700/recognize` |
| Method | POST |
| Body | **原始 WAV 文件二进制**（不要 form-data、不要 JSON 包一层） |
| 采样率 | 任意（服务内自动重采样到 16k），建议直接录 16kHz 单声道 |
| 返回 | `{"text": "识别出的文本"}` |
| 错误 | 400 `{"error": "..."}` |

#### curl 调用

```bash
curl -X POST --data-binary "@test.wav" http://127.0.0.1:9700/recognize
# {"text":"今天天气不错"}
```

#### Python 调用

```python
import requests
with open("test.wav", "rb") as f:
    r = requests.post("http://127.0.0.1:9700/recognize", data=f.read())
print(r.json()["text"])
```

#### Unity C# 调用（录音结束后上传 WAV 字节）

```csharp
IEnumerator Recognize(byte[] wavBytes)
{
    using var req = new UnityEngine.Networking.UnityWebRequest(
        "http://127.0.0.1:9700/recognize", "POST");
    req.uploadHandler = new UnityEngine.Networking.UploadHandlerRaw(wavBytes);
    req.downloadHandler = new UnityEngine.Networking.DownloadHandlerBuffer();
    req.SetRequestHeader("Content-Type", "audio/wav");
    yield return req.SendWebRequest();

    if (req.result == UnityEngine.Networking.UnityWebRequest.Result.Success)
    {
        // 解析 {"text":"..."}
        var json = JsonUtility.FromJson<SttResponse>(req.downloadHandler.text);
        Debug.Log(json.text);
    }
}

[System.Serializable]
public class SttResponse { public string text; }
```

> PICO 头显真机调试时，把 `127.0.0.1` 换成电脑的局域网 IP（如 `192.168.x.x`）。

#### Web / JS 调用

```js
const buf = await wavBlob.arrayBuffer();
const res = await fetch("http://192.168.1.10:9700/recognize", {
    method: "POST",
    body: buf,
});
const { text } = await res.json();
```

（服务已开 CORS，浏览器可直接跨域调用。）

---

## 四、配置（环境变量，可选）

| 变量 | 默认 | 说明 |
|---|---|---|
| `STT_PORT` | `9700` | HTTP 端口 |
| `STT_LANG` | `auto` | 识别语言：`auto` / `zh` / `en` / `ja` / `ko` / `yue` |
| `STT_MODEL_DIR` | 自动扫描 | 手动指定模型目录（需含 `model.int8.onnx` 和 `tokens.txt`） |
| `STT_THREADS` | `4` | 推理线程数 |

PowerShell 临时改端口示例：
```powershell
$env:STT_PORT="9701"; .\.venv\Scripts\python.exe app.py
```

---

## 五、局域网自动发现（兼容 Unity 端）

服务同时在 UDP 9701 监听 `AgentNpcSTT.Discover` 广播，收到后回 `AgentNpcSTT.Here:<port>`。
Unity 端只需广播一次即可自动找到本机服务，不用写死 IP。

---

## 六、部署到任意电脑 Checklist

- [ ] 装好 Python 3.10+
- [ ] `git clone` 本仓库
- [ ] 放好模型（`models/` 目录，或跑 `download-model.bat`）
- [ ] 双击 `start.bat`
- [ ] 首次 Windows 防火墙弹窗，允许 python.exe 通过
- [ ] 其他项目/设备把 STT 地址指向 `http://<这台电脑IP>:9700`

---

## 七、目录结构

```
stt-server/
├── app.py              # 服务主程序
├── start.bat           # Windows 一键启动
├── download-model.bat  # 首次下载模型
├── requirements.txt
├── README.md
├── .gitignore
├── .venv/              # 本地虚拟环境（不进 git）
└── models/             # 模型（不进 git，太大）
    └── speech-recognition/
        └── sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09/
            ├── model.int8.onnx
            └── tokens.txt
```

## 八、Linux / macOS 部署

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
# 放好模型后
python app.py
```
