# 【WindowsOS】download.ps1

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、下载网页视频](#jobs-toc-heading-2)
- [二、网页识别与依赖](#jobs-toc-heading-3)
- [三、后端选择与失败处理](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

双击 [download.cmd](./download.cmd)，回车确认后粘贴网页地址。一次确认可以连续下载多个网页。也可以在此目录打开 [**PowerShell**](https://learn.microsoft.com/powershell/) 并用下面的命令下载。单条直接保存，多条放进同一文件夹，每条保留为独立文件。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、下载网页视频 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

以[课程前言](https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction)为例。想直接用已经登录的 [**Chrome**](https://www.google.com/chrome/) 标签页，可以按下面操作。

1. 在 Chrome 地址栏打开 `chrome://inspect/#remote-debugging`，启用远程调试。仅对本人发起的连接授权，用完可在原处关闭。
2. 保留一个目标课程标签页，在页面里播放视频，复制地址栏中的完整网址，包括查询参数。标签页的实际地址若已跳转，请用跳转后的网址。
3. 执行第一条命令，按回车继续。如果 Chrome 提示连接，核对后允许。`--current-tab` 找不到唯一匹配的已授权标签时停止，不再打开登录窗口。第二条命令进入默认自动模式，可直接粘贴网页或媒体直链。

```powershell
.\download.cmd --current-tab "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
.\download.cmd
.\download.cmd --help
```

每轮结束后，成功或普通失败都可以接着下载。看到下面的提示，直接粘贴下一个完整网址并按回车，无需先输入 `y`。每次只填一行 HTTP(S) 地址，不要在网址前面加命令或选项。

```text
是否继续下载？粘贴下一个 URL 后回车，按 Ctrl+C 退出：
```

- 首轮选项会保留，包括 `--current-tab`、`--backend`、`-P`、`-o` 等。只替换网址，去除首尾空白，保留签名原文。首次和后续网址提示处只按回车、输入纯空白或无效地址，都会提示地址无效并持续重问，不限制次数。使用固定文件名模板时请注意重名。
- 按 `Ctrl+C` 可退出，也可以关闭终端。收到 129、130、143 中断码立即停止，不再询问。若输入流实际断开，脚本会结束等待并保留最后一轮的结果。
- 仅在输入、输出和错误流都连接终端，并可识别唯一目标网址时追问。多网址、批处理、查询或模拟、携带独立身份参数、自定义请求头或执行命令等调用保持单轮。需要更换下载选项时，按 `Ctrl+C` 退出后重新启动。

- 保存位置默认为当前工作目录，`-P "目标目录"` 指定保存根目录。同一页面有多个视频时，默认使用带短标识的标题目录及编号文件名。显式传入 `-o` 或 `--output` 后自行管理路径和重名，输出模板可直接交给 [PowerShell 入口](./【WindowsOS】download.ps1)，避免批处理展开百分号。
- 回车确认后才开始准备工具和下载。仅在首次自述确认处，直接回车表示同意，输入字符再按回车表示取消。下载中按 `Ctrl+C`，已完成项目保留。程序正常退出时清理本轮临时浏览器资料和下载分片。直接关窗、结束进程、文件占用或断电可能留下临时文件。
- 支持 [**Windows**](https://www.microsoft.com/windows) PowerShell 5.1 和新版 PowerShell。复制时保留整个目录，目录内仅放一份顶层 `.ps1`。CMD 使用系统 Windows PowerShell，并为该子进程设置 `RemoteSigned`。若下载来源标记或组策略阻止运行，请使用经批准的本地副本或签名版本。入口不修改长期策略。

```powershell
.\download.cmd --current-tab -P ".\我的课程" "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
.\【WindowsOS】download.ps1 --yt-dlp --no-browser-scan -o "%(title)s [%(id)s].%(ext)s" "https://example.com/movie.mp4"
```

第二条演示如何指定单个文件的输出模板，使用时换成有权下载的实际直链。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、网页识别与依赖 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 场景 | 处理方式 |
| --- | --- |
| 网站专用解析器、直接媒体 | 沿用 [**yt-dlp**](https://github.com/yt-dlp/yt-dlp) 及调用方参数。 |
| 普通网页 | 组合网页媒体标签、播放器配置、嵌入内容与媒体请求，保留临时签名与来源，按视频去重。可解析时交给 yt-dlp 处理 HLS、DASH。 |
| HLS 视频 | `.m3u8` 只用作播放清单。默认将 MPEG-TS 分片合并并无损转封装为 MP4。缺少必要工具时在下载分片前报错。 |
| 同页微型短片 | 同页有可解析的 HLS 视频时，仅对额外发现的 MP4 做有限探测。文件不超过 8 KiB、时长不超过 2 秒、分辨率不超过 320×240 且只有一条视频轨时，跳过疑似测试片段。独立播放器、显式链接、已识别的签名地址和无法确认的项目保留。可用 `.\download.cmd --extractor-args "generic:keep_short=1" "网址"` 保留所有短片。 |
| 自动模式 | 普通网页优先查找标准配置下已授权的 Chrome、[**Edge**](https://www.microsoft.com/edge) 或 [**Chromium**](https://www.chromium.org/) 标签。精确匹配完整网址且结果唯一才复用，未命中时可用不显示窗口的独立临时浏览器扫描。自动模式不会弹出新的登录窗口。 |
| 只复用已有标签 | `--current-tab` 或兼容别名 `--browser-login` 强制使用通用解析器。只读检查已授权的目标标签，不改变播放状态，不导出 Cookie。没有发现媒体时，请在原页面手动播放后重试。 |
| 单独登录 | 只有明确传入 `--new-browser-login` 或设置 `JOBS_DOWNLOAD_SCAN=fresh` 才会打开独立的临时登录窗口。先核对网址，再登录并播放，最长等待 180 秒。可以用 `JOBS_DOWNLOAD_BROWSER` 指定可信的浏览器可执行文件绝对路径。 |
| 禁用浏览器扫描 | `--no-browser-scan` 仅使用无需浏览器扫描的解析方式。`JOBS_DOWNLOAD_SCAN` 可选 `auto`、`tab`、`fresh` 和 `off`，旧值 `login` 等同于 `tab`，命令行选项优先。 |
| 浏览器 Cookie | Windows 入口默认不主动导入日常浏览器的 Cookie。需要时显式指定 yt-dlp 的 `--cookies` 或 `--cookies-from-browser`。可用 `--no-cookies-from-browser` 禁止 yt-dlp 从浏览器读取。 |

浏览器扫描用于发现网页播放器中的媒体，不导出登录资料。若请求还需要登录态，单靠签名地址可能无法下载。仅对有权下载的内容使用本人授权的 yt-dlp 参数。未加载的视频可能漏检，工具不绕过付费、账户权限或 DRM。浏览器扫描依赖完整版 yt-dlp 中的 `websockets.sync`，自动模式在缺少此依赖时仍可使用已解析的静态地址。

先检查既有工具，使用支持 `--plugin-dirs` 和 `--use-postprocessor` 的 yt-dlp。只传地址时还检查 [**FFmpeg**](https://ffmpeg.org/) 和同目录的 ffprobe。缺失时经已确认的流程使用 [**WinGet**](https://learn.microsoft.com/windows/package-manager/winget/) 的 `winget` 源补装 `yt-dlp.yt-dlp` 或 `Gyan.FFmpeg` 并复检。传入其他 yt-dlp 参数时，沿用其 FFmpeg 配置，可自行指定 `--ffmpeg-location`。若 WinGet 不可用，请预先将需要的工具加入 PATH。独立版 yt-dlp 使用内置运行环境。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、后端选择与失败处理 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `--backend auto` 默认先调用 yt-dlp。普通失败且已经配置 [**cobalt**](https://github.com/imputnet/cobalt) API 时可向该 API 提交原网址。取消、页面提示需要登录、自动模式已连接已有标签、严格复用、独立登录和已分组的任务均不切换后端。多个 HTTP(S) 参数（含独立传入的来源页或代理网址）会禁用自动兜底，显式 cobalt 也只接受一个网址。来源可能含临时签名，只使用可信服务。
- `--yt-dlp` 和 `--cobalt` 对应 `--backend yt-dlp` 和 `--backend cobalt`。默认后端可用 `JOBS_DOWNLOAD_BACKEND` 设置。`--current-tab`、`--browser-login`、`--new-browser-login` 需要 yt-dlp，不能与 `--cobalt` 同用。
- cobalt 处理单个 `redirect`、`tunnel` 或 `picker` 列表。多项放进当前目录下独立的 `cobalt-短标识` 文件夹。每个文件先下载再发布，重名追加编号。传给 yt-dlp 的 `-P`、`-o` 等选项仅在 yt-dlp 路线生效。若服务要求 `local-processing`，请使用 `--yt-dlp`。
- 进度和诊断显示在当前终端，入口不单独记录登录数据。请勿公开含签名、Cookie 或凭据的命令、详细调试输出和下载记录。普通完成返回 0，取消通常返回 130，部分下载失败会保留已完成项并返回非零。可用[本地回归用例](./Tests/download.Tests.ps1/README.md)检查参数、分组和失败分支。

| cobalt 配置 | 选项或默认行为 |
| --- | --- |
| `JOBS_DOWNLOAD_COBALT_API` | `--cobalt-api` 指定 API。默认不使用公开服务。只有显式设置 `JOBS_DOWNLOAD_ALLOW_PUBLIC_COBALT=1` 且未配置地址时才使用公开地址。 |
| `JOBS_DOWNLOAD_COBALT_AUTHORIZATION` | 完整鉴权头值，优先于 `JOBS_DOWNLOAD_COBALT_KEY` 或 `--cobalt-key`。 |
| `JOBS_DOWNLOAD_COBALT_MODE` | 默认 `auto`，`--audio` 下载音频，`--mute` 下载静音视频。 |
| `JOBS_DOWNLOAD_COBALT_QUALITY` | `--cobalt-quality`，默认 `max`。 |
| `JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT` | `--cobalt-audio-format`，默认 `best`。 |
| `JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING` | `--cobalt-local-processing`，默认 `disabled`。 |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
