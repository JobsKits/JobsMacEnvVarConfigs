# `【MacOS】tts.command`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、推荐策略](#jobs-toc-heading-2)
- [二、通过 list 菜单运行](#jobs-toc-heading-3)
- [三、通过终端短命令运行](#jobs-toc-heading-4)
- [四、MOSS-TTS-Nano 引擎](#jobs-toc-heading-5)
  - [4.1 默认路径](#jobs-toc-heading-6)
  - [4.2 MOSS 交互命令](#jobs-toc-heading-7)
  - [4.3 输出文件](#jobs-toc-heading-8)
- [五、VoxCPM2 引擎](#jobs-toc-heading-9)
  - [5.1 默认路径与参数](#jobs-toc-heading-10)
  - [5.2 VoxCPM2 交互命令](#jobs-toc-heading-11)
  - [5.3 VoxCPM2 输出文件](#jobs-toc-heading-12)
  - [5.4 使用建议](#jobs-toc-heading-13)
- [六、Supertonic 引擎](#jobs-toc-heading-14)
  - [6.1 Supertonic 交互命令](#jobs-toc-heading-15)
- [七、日志与排查](#jobs-toc-heading-16)
- [八、维护原则](#jobs-toc-heading-17)

</details>
<!-- jobs-toc:end -->

---

> 说明：终端启动时不会打印本 README 全文，只会打印脚本内部维护的简要自述。本 README 用于展开说明、后续维护和排查。

> **Python 环境预检**。选定引擎后复用其健康的虚拟环境。需要创建或修复时，先复用已安装的 [**Python**](https://www.python.org/) 3.10～3.12。缺少兼容解释器时，根据 [**Homebrew**](https://brew.sh/) 的稳定版本元数据选公式，安装后复检。首次安装 Homebrew 时，精确大写 `YES` 选择系统标准目录，其它输入或回车选择用户目录。
> 旧虚拟环境需修复时完整改名备份后重建，再补齐对应引擎依赖。

## <span id="前言">🔥 前言</span>

> 当前总行数：170（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

可从命令菜单或终端选择本地语音合成引擎。

---

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、推荐策略 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文本 / 场景 | 推荐引擎 | 原因 |
| --- | --- | --- |
| 中文短文本、中文长文本、中英混读、普通本地朗读 | MOSS-TTS-Nano | 小模型，CPU 友好，部署负担低 |
| 高质量中文、多语言、声音设计、参考音频克隆 | VoxCPM2 | 30 语言、48kHz、声音设计/克隆能力强 |
| 英文、日文、韩文、轻量快速朗读、保留原有逻辑 | Supertonic | 原脚本逻辑稳定，启动快，轻量 |
| 老机器、无 GPU、只是想能朗读 | MOSS-TTS-Nano 或 Supertonic | 不建议默认跑 VoxCPM2 |
| Apple Silicon 且追求更好效果 | VoxCPM2，`:device mps` | MPS 比 CPU 更现实 |

---

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、通过 `list` 菜单运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

这个脚本提供多个本地 TTS 引擎入口：

```text
list / tts
  ↓
fzf 选择 TTS 引擎
  ├─ MOSS-TTS-Nano：CPU 友好、中文/中英混读、长文本；音质/表现力弱于 VoxCPM2
  ├─ VoxCPM2：30 语言、48kHz、声音设计/克隆；2B 大模型，首次下载大，CPU 慢
  └─ Supertonic：轻量稳定、启动快、英文/日韩；无官方中文，中文走 macOS say
```

也就是说，在 `list` 菜单里选择 `tts`，或者终端里直接输入 `tts`，都会先弹出一个 `fzf` 菜单。菜单行里已经写明每个 TTS 的优势和劣势，方便按场景选择。

`fzf` 缺失或损坏时会自动安装或修复，复检成功后进入选择页。

交互选择引擎后，可在进入朗读前按 `←` 返回引擎选择。已通过参数指定引擎时直接进入该引擎。

安装 / 同步 `【MacOS】🌍JobsMacEnvVarConfigs` 后执行：

```shell
list
```

在菜单里输入或选择：

```text
tts
```

回车后会继续弹出 TTS 引擎选择菜单：

```text
MOSS-TTS-Nano    优势：CPU 友好、中文/中英混读、长文本；劣势：音质/表现力弱于 VoxCPM2
VoxCPM2          优势：30 语言、48kHz、声音设计/克隆；劣势：2B 大模型，首次下载大，CPU 慢
Supertonic       优势：轻量稳定、启动快、英文/日韩；劣势：无官方中文，中文走 macOS say
```

---

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、通过终端短命令运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

直接进入交互模式：

```shell
tts
```

带文本直接朗读：

```shell
tts "你好，这是本地 TTS 测试。"
```

每次都会先弹出引擎选择菜单。

如果要跳过菜单，可以显式指定：

```shell
tts --moss "你好，这是 MOSS-TTS-Nano 测试。"
tts --voxcpm "你好，这是 VoxCPM2 测试。"
tts --supertonic "Hello, this is a Supertonic test."
tts --engine moss "你好。"
tts --engine voxcpm "你好。"
tts --engine supertonic "Hello."
```

也可以用环境变量指定：

```shell
TTS_ENGINE=moss tts "你好。"
TTS_ENGINE=voxcpm tts "你好。"
TTS_ENGINE=supertonic tts "Hello."
```

---

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、MOSS-TTS-Nano 引擎 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">4.1 默认路径 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```shell
MOSS_TTS_NANO_HOME=~/Desktop/MOSS-TTS-Nano
MOSS_TTS_NANO_VENV_DIR=~/Desktop/moss-tts-nano-venv
MOSS_TTS_NANO_BACKEND=onnx
MOSS_TTS_NANO_EXECUTION_PROVIDER=cpu
MOSS_TTS_NANO_PROMPT_SPEECH=~/Desktop/MOSS-TTS-Nano/assets/audio/zh_1.wav
```

首次选择 MOSS-TTS-Nano 并确认后，环境缺失时自动执行：

```text
克隆 OpenMOSS/MOSS-TTS-Nano
创建 Python venv
pip install -r requirements.txt
pip install -e .
```

安装后验证命令。上游 `pynini` 等原生依赖需要提供与当前系统和架构兼容的构建。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">4.2 MOSS 交互命令 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 命令 | 作用 |
| --- | --- |
| `直接输入文本` | 立即朗读 |
| `:prompt /path/voice.wav` | 指定 voice clone 参考音频 |
| `:backend onnx` | 使用 ONNX 后端，默认推荐 |
| `:provider cpu` | 使用 CPU 推理，默认推荐 |
| `:provider cuda` | 使用 CUDA，需要自行安装 GPU 版 onnxruntime |
| `:config` | 查看当前 MOSS 配置 |
| `:quit` | 退出 |

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">4.3 输出文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

MOSS-TTS-Nano 官方 CLI 默认输出：

```text
~/Desktop/MOSS-TTS-Nano/generated_audio/moss_tts_nano_output.wav
```

脚本会复制一份带时间戳的文件到：

```text
scripts/【MacOS】tts.command/outputs/moss_tts_nano_YYYYMMDD_HHMMSS.wav
```

---

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">五、VoxCPM2 引擎 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">5.1 默认路径与参数 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```shell
VOXCPM_VENV_DIR=~/Desktop/voxcpm-venv
VOXCPM_OUTPUT_DIR=scripts/【MacOS】tts.command/outputs
VOXCPM_DEVICE=auto
VOXCPM_NO_OPTIMIZE=1
```

首次选择 VoxCPM2 并确认后，环境缺失时自动执行：

```text
创建 Python venv
pip install voxcpm
python -c "from voxcpm import VoxCPM; print('VoxCPM is ready')"
```

如果 Hugging Face 访问慢，可以在交互里执行：

```text
:hf-mirror on
```

等价于：

```shell
HF_ENDPOINT=https://hf-mirror.com
```

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">5.2 VoxCPM2 交互命令 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 命令 | 作用 |
| --- | --- |
| `直接输入文本` | 立即朗读 |
| `:device auto` | 自动选择 `cuda -> mps -> cpu` |
| `:device mps` | Apple Silicon 推荐 |
| `:device cpu` | 强制 CPU，能跑但可能慢 |
| `:control 年轻女声，温柔甜美` | 声音设计，不需要参考音频 |
| `:control off` | 清空声音设计提示词 |
| `:reference /path/voice.wav` | 使用参考音频进行声音克隆 |
| `:reference off` | 清空参考音频 |
| `:prompt /path/voice.wav` | Hi-Fi 克隆 prompt 音频 |
| `:prompt-text 参考音频逐字稿` | Hi-Fi 克隆 prompt 文本 |
| `:denoise on/off` | 克隆时是否对参考音频降噪 |
| `:optimize on/off` | CPU/MPS 不稳定时保持 off |
| `:hf-mirror on/off` | 设置 / 取消 Hugging Face 镜像 |
| `:config` | 查看当前 VoxCPM 配置 |
| `:quit` | 退出 |

### <span id="jobs-toc-heading-12" data-jobs-toc="v2">5.3 VoxCPM2 输出文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

脚本输出到：

```text
scripts/【MacOS】tts.command/outputs/voxcpm_YYYYMMDD_HHMMSS.wav
```

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">5.4 使用建议 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

VoxCPM2 不适合作为所有场景的默认引擎。它的优势是高质量、多语言、声音设计和声音克隆；代价是模型大、首次下载慢、CPU 推理慢。

普通中文朗读优先用 MOSS-TTS-Nano；英文/日韩轻量朗读优先用 Supertonic；需要更自然、更可控、更像真实人声时再选 VoxCPM2。

---

## <span id="jobs-toc-heading-14" data-jobs-toc="v2">六、Supertonic 引擎 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

Supertonic 保留原有逻辑。

默认路径：

```shell
SUPERTONIC_VENV_DIR=~/Desktop/supertonic-venv
SUPERTONIC_HOST=127.0.0.1
SUPERTONIC_PORT=7788
SUPERTONIC_VOICE=M1
SUPERTONIC_LANG=auto
```

脚本会调用：

```shell
supertonic serve --host 127.0.0.1 --port 7788
```

然后请求：

```text
POST http://127.0.0.1:7788/v1/tts
```

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">6.1 Supertonic 交互命令 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 命令 | 作用 |
| --- | --- |
| `直接输入文本` | 立即朗读 |
| `:lang en` | 切换语言 |
| `:lang auto` | 自动判断，默认模式 |
| `:voice F1` | 切换声音 |
| `:speed 1.2` | 切换语速 |
| `:steps 10` | 切换质量步数 |
| `:zh-engine say` | 中文走 macOS say，默认推荐 |
| `:zh-engine supertonic` | 中文也强制走 Supertonic，不推荐 |
| `:zh-voices` | 查看本机中文语音 |
| `:zh-voice Tingting` | 指定中文语音 |
| `:zh-rate 200` | 指定中文语速 |
| `:docs` | 打开接口文档 |
| `:config` | 查看当前配置 |
| `:stop` | 停止本脚本启动的后台服务 |
| `:quit` | 退出 |

---

## <span id="jobs-toc-heading-16" data-jobs-toc="v2">七、日志与排查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

主日志：

```text
$TMPDIR/tts.log
```

Supertonic 服务日志：

```text
$TMPDIR/tts.server.log
```

常见风险：

| 问题 | 处理 |
| --- | --- |
| `fzf` 不存在 | 自动补齐并实际筛选复检。安装失败时显示具体错误 |
| MOSS-TTS-Nano 安装失败 | 多数是 `pynini` / `WeTextProcessing`，优先看 `$TMPDIR/tts.log` |
| VoxCPM2 首次很慢 | 首次会下载模型；Hugging Face 慢时用 `:hf-mirror on` |
| VoxCPM2 CPU 很慢 | Apple Silicon 用 `:device mps`；NVIDIA 用 `:device cuda` |
| VoxCPM2 MPS/CPU 报 `torch.compile` 相关错误 | 保持 `:optimize off`，脚本默认就是 off |
| Supertonic 中文读得怪 | 这是预期风险，中文默认走 macOS `say` |
| `afplay` 不存在 | 脚本会改用 `open` 打开生成音频 |

---

## <span id="jobs-toc-heading-17" data-jobs-toc="v2">八、维护原则 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

这个脚本不要把所有引擎揉成一个“自动乱猜”的黑盒。正确方向是：

```text
用户进入 tts
  ↓
看清楚每个引擎的优势 / 劣势
  ↓
按本次文本和设备情况选择
```

默认推荐顺序：

```text
普通中文 / 中英混读：MOSS-TTS-Nano
高质量 / 声音克隆 / 声音设计：VoxCPM2
英文 / 日韩 / 快速稳定：Supertonic
```

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
