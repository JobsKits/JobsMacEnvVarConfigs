# 网页视频下载 `download`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、功能](#jobs-toc-heading-2)
- [二、运行](#jobs-toc-heading-3)
- [三、cobalt API](#jobs-toc-heading-4)
- [四、流程图](#jobs-toc-heading-5)
- [五、依赖](#jobs-toc-heading-6)
- [六、风险边界](#jobs-toc-heading-7)
- [七、日志文件](#jobs-toc-heading-8)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

粘贴网页地址就能查找页面中的视频，无需先从播放器复制直链。**只找到一个时直接保存，多个时放进同一个文件夹，每个视频保留为独立文件。** 默认保存到运行命令的当前目录。

**连续下载只需输入一次命令。** 第一轮用 `download "网址"`，Windows 在功能目录用 `.\download.cmd "网址"`。每轮结束时直接粘贴下一个网址并回车，无需再输入命令或先选“是”。按 `Ctrl+C` 退出。

| 平台 | 入口 | 如何使用 |
| --- | --- | --- |
| [**macOS**](https://www.apple.com/macos/) | [【MacOS】download.command](./【MacOS】download.command) | 运行 `download` 或从 `list` 选择媒体下载，回车确认，再粘贴网页。 |
| [**Windows**](https://www.microsoft.com/windows) | [download.cmd](./【WindowsOS】download.ps1/download.cmd) | 保留整个 [Windows 功能目录](./【WindowsOS】download.ps1/README.md)，双击或在该目录执行 `.\download.cmd`。 |

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 网站专用解析器和直链沿用 [**yt-dlp**](https://github.com/yt-dlp/yt-dlp)。普通网页还会检查 `video`、`source`、媒体链接、懒加载属性、页面元数据、脚本和转义的 JSON 配置。
- 普通网页优先使用已授权且完整网址唯一匹配的现有标签页。只读检查播放器的 `currentSrc`、`source`、开放的 Shadow DOM、可访问的内嵌页面及媒体资源记录。保留原页的登录和播放状态，不刷新、不滚动、不关闭原页。
- 自动模式未匹配时，仍可检查源码并用后台临时浏览器加载动态内容、滚动和静音试播。播放器显示 `blob:` 时，尝试从底层媒体请求找回可下载源。自动模式不会弹出独立登录窗口。
- 识别到的 MP4、WebM、HLS（`.m3u8`）、DASH（`.mpd`）等交给 yt-dlp。保留实际请求所需的查询参数和来源，同源重复项去重。同一播放器的多个 `source` 供选清晰度，播放清单由下载器合并分片。
- **网页 HLS 视频默认保存为 MP4。** `.m3u8` 是播放清单。下载器合并分片后，若内容是 MPEG-TS，由 [**FFmpeg**](https://ffmpeg.org/) 直接复制音视频轨并转封装，保留原始画质和音质。
- 同页有可解析的 HLS 视频时，脚本会检查从配置或网络请求额外发现的单个 MP4 地址。仅当文件不超过 8 KiB、时长不超过 2 秒、分辨率不超过 320×240 且只有一条视频轨，才按疑似测试片段跳过。明确声明的播放器和链接、识别出临时签名的地址、探测失败的项目及单独下载的短片均保留。要保留所有短片，可用 `download --extractor-args "generic:keep_short=1" "网址"`。
- 多项默认使用「页面标题 [短标识]」目录及编号文件名。`-P` 指定目标根目录。显式自定义 `-o` 时按模板输出，多项请带上 `%(playlist_index)03d` 或 `%(id)s` 以免重名。两种选项只传给 yt-dlp。
- `auto` 默认先调用 yt-dlp。单一网址普通失败且已配置 [**cobalt**](https://github.com/imputnet/cobalt) API 时才尝试兜底。已连接原标签页、仅复用原页、已分组、取消、独立登录和检测到登录提示的任务都不会转交其他后端。
- `--backend yt-dlp`、`--backend cobalt`、`--cobalt` 可指定后端。cobalt 的 `redirect` 和 `tunnel` 保存单文件，`picker` 中的多个项目放进当前目录下一个独立文件夹。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

例如在终端连续下载两个页面。第二次只粘贴网址，完成后按 `Ctrl+C` 退出。

```text
download "https://example.com/lesson/1"
是否继续下载？粘贴下一个 URL 后回车，按 Ctrl+C 退出：https://example.com/lesson/2
是否继续下载？粘贴下一个 URL 后回车，按 Ctrl+C 退出：^C
```

- 启动时按回车确认脚本自述。首次和后续输入网址时，空回车、纯空白和无效地址都会提示并反复询问，直到输入完整的 HTTP(S) 地址。直接粘贴时不用加引号，保留网址中的 `?`、`&` 和签名参数。
- 后续沿用首次的下载选项，包括 `-P`、`--current-tab` 和后端。每个网页单独归档，普通下载失败后也可粘贴新网址。按 `Ctrl+C` 可停止整个任务，也可关闭终端。下载进行中建议使用 `Ctrl+C`，方便脚本清理本轮暂存。
- 继续提示仅用于交互终端中的单网址下载。一次传多个网址、批量文件、查询格式、模拟运行、携带自定义请求头或账号密码等情况只处理本次调用。

已经在浏览器中登录并打开[课程前言](https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction)时，直接用 `--current-tab`。原有 `--browser-login` 命令也会复用原页。

1. 保留要下载的课程标签页，点一下播放，复制地址栏里的完整网址。若网页跳转，使用跳转后的实际地址，包含查询参数和片段。
2. 如果还没授权，在 [**Google Chrome**](https://www.google.com/chrome/) 的另一个标签页打开 `chrome://inspect/#remote-debugging`，启用远程调试。无需关掉或重新登录原页面。
3. 按平台执行下方命令。浏览器询问是否允许连接时，只同意本人刚发起的请求。用完可在同一设置页关闭远程调试。[Chrome 授权说明](https://developer.chrome.com/blog/chrome-devtools-mcp-debug-your-browser-session)

```zsh
download --current-tab "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
```

```powershell
.\download.cmd --current-tab "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
```

若两个标签页的地址完全相同，只保留要下载的那个再重试。同路径下的不同课时可能只差查询参数，命令不会猜测。公开网页可直接传网址。尚未安装 Mac 终端命令时，在本目录运行脚本。

```zsh
./【MacOS】download.command
```

如果已经加入 `PATH`，可以直接执行：

```zsh
download "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
download --no-browser-scan --no-cookies-from-browser "https://example.com/video"
download -P "./课程" "https://example.com/video"
download "https://www.youtube.com/shorts/xxxx?feature=share"
download --backend auto "https://example.com/video"
download --backend yt-dlp "https://example.com/video" -o "%(title)s.%(ext)s"
download --backend cobalt "https://example.com/video"
download --cobalt "https://example.com/video"
```

其中 `example.com` 和 `xxxx` 是占位示例。普通页面选项如下。

| 选项 | 行为 |
| --- | --- |
| `--current-tab`、`--browser-login` | 仅复用已授权标签页。找不到则停止，未加载时可在原页播放。不会另开浏览器，也不会自动导入 Cookie。 |
| `--new-browser-login` | 明确选择独立临时登录窗口，最长等待 180 秒。此选项和仅复用原页模式均不能与 `--cobalt` 同用。 |
| `--no-browser-scan` | 关闭新增浏览器扫描，保留网页源码和 yt-dlp 原生解析。 |
| `--no-cookies-from-browser` | 禁止 yt-dlp 导入日常浏览器 Cookie。可与上一项组合使用。 |
| `JOBS_DOWNLOAD_SCAN` | 环境默认值为 `auto`，可设 `tab` 只使用原页、`fresh` 独立登录或 `off` 禁用扫描。旧值 `login` 等同 `tab`。命令行扫描选项优先。 |
| `JOBS_DOWNLOAD_BROWSER` | 供临时浏览器使用，可设置可信浏览器可执行文件的绝对路径。 |

运行以下命令查看帮助。

```zsh
download --help
```

确认前按 `Ctrl+C` 退出。下载进行中，在当前终端按住 `Control` 再按 `C`（`Ctrl+C`）停止。脚本会清除本次未完成的下载和分片，保留已完成的文件，包括同一播放列表或批次里较早完成的项目。`auto` 模式收到取消后结束流程。重新运行时，未完成的项目从头下载。`kill -9`、断电或系统崩溃可能留下 `.jobs-download.*` 暂存目录。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、cobalt API <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[**cobalt**](https://github.com/imputnet/cobalt) 官方定位是媒体下载 API / Web 服务，不是 `yt-dlp` 这种单机 CLI。`【MacOS】download.command` 默认不调用公开托管 API，避免把不稳定或带防机器人策略的公开实例硬塞进本机命令。

推荐配置自建 cobalt 实例：

```zsh
export JOBS_DOWNLOAD_COBALT_API="https://your-cobalt-api.example/"
```

如果实例启用了 API Key：

```zsh
export JOBS_DOWNLOAD_COBALT_KEY="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

如果需要完整自定义鉴权头：

```zsh
export JOBS_DOWNLOAD_COBALT_AUTHORIZATION="Api-Key xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

cobalt 下载参数：

```zsh
download --cobalt --audio "https://example.com/video"
download --cobalt --mute "https://example.com/video"
download --cobalt --cobalt-quality max "https://example.com/video"
download --cobalt --cobalt-audio-format best "https://example.com/video"
```

可用环境变量：

| 变量 | 用途 | 默认值 |
| ---- | ---- | ------ |
| `JOBS_DOWNLOAD_BACKEND` | 默认后端：`auto` / `yt-dlp` / `cobalt` | `auto` |
| `JOBS_DOWNLOAD_COBALT_API` | 自建 cobalt API 地址 | 空 |
| `JOBS_DOWNLOAD_COBALT_KEY` | cobalt `Api-Key` 鉴权值 | 空 |
| `JOBS_DOWNLOAD_COBALT_AUTHORIZATION` | 完整 `Authorization` 头 | 空 |
| `JOBS_DOWNLOAD_COBALT_MODE` | cobalt 下载模式：`auto` / `audio` / `mute` | `auto` |
| `JOBS_DOWNLOAD_COBALT_QUALITY` | cobalt 视频质量 | `max` |
| `JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT` | cobalt 音频格式 | `best` |

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A([回车确认脚本自述]) --> A1{首次网址有效}
    A1 -->|空白或无效| A1
    A1 -->|是| B{指定 cobalt}
    A1 -->|取消| Z
    B -->|是| H{配置 API 且网址唯一}
    B -->|否| C{yt-dlp 解析}
    C -->|已有标签页优先或仅原页| T{授权且完整地址唯一匹配}
    T -->|是| R[只读检查现有播放器和资源记录]
    R --> E[去重并按目标模板逐项下载]
    T -->|仅原页但未命中| X
    T -->|自动且未命中| D[解析源码和播放器配置]
    C -->|关闭浏览器扫描| D
    C -->|直链或站点专用| E
    C -->|显式独立登录| L[临时窗口登录并播放]
    L --> E
    D --> D1{需要并启用后台扫描}
    D1 -->|是| D2[临时浏览器检查动态请求]
    D2 --> E
    D1 -->|否| E
    E -->|成功| G[保留成品并清理暂存]
    E -->|失败| F{自动模式且允许兜底}
    F -->|是| H
    F -->|否| X[提示失败并保留成品]
    H -->|是| I[调用 API 并下载单项或分组列表]
    H -->|否| X
    I -->|成功| G
    I -->|失败| X
    E -->|取消| G
    I -->|取消| G
    X --> G
    G --> J{交互单网址下载且未取消}
    J -->|否| Z([退出])
    J -->|是| K{是否继续下载}
    K -->|粘贴新网址并回车| B
    K -->|空白或无效| K
    K -->|取消| Z
```

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、依赖 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

原标签页复用通过标准配置目录中的 `DevToolsActivePort` 连接本机已授权的 Google Chrome、[**Microsoft Edge**](https://www.microsoft.com/edge) 或 [**Chromium**](https://www.chromium.org/)。它使用 yt-dlp 运行环境的 `websockets.sync`，不另外启动 Python 或安装浏览器扩展。自动模式缺少浏览器或该依赖时会提示并继续使用已有发现。

Mac 执行 `download "网址"`、从 `list` 选择“媒体下载”或运行无参数脚本后输入网址，默认都会检查 yt-dlp 和同目录的 `ffmpeg`、`ffprobe`。已就绪的工具直接复用，缺失或损坏的由 [**Homebrew**](https://brew.sh/) 补齐并复检。另传 yt-dlp 参数时沿用其配置，可用 `--ffmpeg-location` 指定工具目录。默认 HLS 转封装缺少必要工具会在下载分片前报错。

cobalt 后端使用 [**macOS**](https://www.apple.com/macos/) 自带 `curl` 和 `plutil` 处理 API 请求与 JSON 响应，不额外要求 `jq`。

yt-dlp 后端使用支持 `--plugin-dirs` 和 `--use-postprocessor` 的版本，以便在指定绝对输出路径时继续隔离未完成的媒体。暂存优先使用同一文件系统内指定的 `-P temp` 路径，跨卷时使用目标目录。`-o -` 的数据会直接写到标准输出，Shell 重定向生成的文件由调用方管理。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、风险边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `download` 只负责下载公开或你有权访问的内容；请遵守目标网站条款和当地法律。
- Mac 默认向 yt-dlp 提供默认浏览器的 Cookie 来源，未识别时使用 Chrome。`--current-tab`、`--browser-login` 和独立登录模式不自动导入。Windows 默认不导入。页面扫描不导出登录资料。若媒体服务器要求额外鉴权，单靠签名链接可能无法下载，请使用本人已授权的 yt-dlp 参数。
- 只扫描给定页面及其播放器，不遍历其他课时。自动扫描通常等待数秒，最长约 16 秒。未加载的内容、无法还原的内存流、DRM 或需要额外权限的内容可能无法保存。页面广告和预览也可能被识别。链接过期时重新传入网页地址。
- 页面会运行自己的脚本。只打开可信网址。临时资料随正常退出清理。不要公开带签名的调试输出、下载记录或 Cookie。
- cobalt fallback 只有在配置 API 后才会自动触发；官方公开实例不作为默认后端。
- cobalt `local-processing` 响应暂不在本脚本内接管 [**FFmpeg**](https://ffmpeg.org) 合并，遇到时会提示改回 `yt-dlp` 或调整 cobalt 实例配置。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">七、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

Mac 入口的运行日志默认写入系统临时目录的 `download.log`，下载器的进度和错误显示在终端。Windows 入口使用当前控制台。开发验证见[双端本地媒体回归](./Tests/test_web_download.py/README.md)和 [Windows 入口测试](./【WindowsOS】download.ps1/Tests/download.Tests.ps1/README.md)。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
