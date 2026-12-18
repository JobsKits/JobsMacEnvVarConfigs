# 【MacOS】list.command

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、功能](#jobs-toc-heading-2)
- [二、运行](#jobs-toc-heading-3)
- [三、菜单顺序](#jobs-toc-heading-4)
- [四、交互规则](#jobs-toc-heading-5)
- [五、结构约定](#jobs-toc-heading-6)
- [六、流程图](#jobs-toc-heading-7)
- [附：媒体转换入口](#jobs-toc-heading-8)
- [七、日志文件](#jobs-toc-heading-9)
- [搜索说明](#jobs-toc-heading-10)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

- 采用 Shell 脚本的原因：Shell 来自 [**macOS**](https://www.apple.com/macos/) 原生系统底层，虽然写法相对繁琐冗杂，但执行效率高，并且不需要额外介入 [**Ruby**](https://www.ruby-lang.org)、[**Python**](https://www.python.org) 等第三方运行环境，因此具备更好的移植性。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

打开 JobsMacEnv 功能菜单，集中展示并执行各个 `.command` 兄弟脚本。

该脚本适合 `.command` 双击运行，也可以在终端中执行。启动后的说明展示、依赖检查和核心流程都写在脚本内部。

菜单中的 `Flutter Demo · frun` 按回车后进入[源码独立运行](../【MacOS】frun.command/README.md)的备战状态，再输入 / 拖入一个含 main 的 `.dart` 并回车运行；源码包和运行副本都使用相邻完整脚本包。

进入具体功能的自述确认界面后，按 `←` 立即回到原来的 `list` 菜单，按回车继续，`Esc` 或 `Ctrl+C` 取消本轮。返回时不会执行该功能。紧随 `←` 的同批回车会被丢弃，回到菜单后请重新选择；格式转换别名和 Flutter 函数入口同样支持。常规首屏只接受空回车，输入文字或空格后重问。独立运行短命令不会额外打开菜单。

隔离交互验证见[菜单返回测试](./Tests/【MacOS】ListConfirmTests.zsh/README.md)，覆盖实际方向键和真实 [**fzf**](https://github.com/junegunn/fzf) 父层重画。依赖分派和自动补齐见[工具链隔离测试](./Tests/【MacOS】ListToolchainTests.zsh/README.md)。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
./【MacOS】list.command
```

如果已经自行加入 `PATH`，也可以执行：

```zsh
list
list [参数...]
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、菜单顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

当前菜单按显示顺序从上到下排列：

```text
文件校验：m5c
文件拆分：jsplit
分卷合并：jmerge
去乱码：flat
翻译：trs
本地朗读：tts（【MacOS】tts.command）
离线 OCR：orc（【MacOS】orc.command）
录制 / GIF：gif
窗口录屏：jrecord
网页整页截图：jshot
iOS 模拟器：simios
本地 Pod 自检：pods
终端清理：clean
App 打开修复：dq
目录共享：jdf
内网穿透：tunnel
颜色转换：cor
URL 解码：decode
时间戳：ts
格式转换：to
转 MP4：mp4
转 MOV：mov
转 WebM：webm
转 MKV：mkv
转 AVI：avi
转 M4V：m4v
转 MP3：mp3
转 M4A：m4a
转 AAC：aac
转 WAV：wav
转 FLAC：flac
转 OGG：ogg
转 OPUS：opus
转 GIF：to gif
媒体下载：download
VS Code：jcode
代码地图：codemap
环境安装：install
环境更新：update
Shell 切换：shell
跳转路径：zz
执行文件：x
重载配置：save
重启 Shell：rb
打开 bash 配置：a
打开 zsh 配置：b
打开模拟器：i
Flutter：【MacOS】flutter_project.command
修复 FVM：fixfvm
Flutter 检查：check1
Flutter Doctor：check
项目体检：c，准备 JDK 17、绑定当前 Flutter 项目并执行环境检查
打开项目：d
构建检查：buildCheck
构建 APK：apk
构建 IPA：ipa
项目配置：config
退出菜单：quit
```

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、交互规则 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

交互菜单先检查已有 fzf 能否实际筛选并支持子菜单用到的选项。确认进入 `list` 后，缺失或损坏的 fzf 会自动安装或修复，复检通过后，子功能也能使用同一个可执行文件。准备失败时显示文本清单和实际失败状态。`list --plain` 只列清单。

每个功能在用户确认后检查本次操作所需的工具。现有工具通过体检就直接复用；可自动安装或修复的缺项在原流程中补齐，复检通过后继续。目录浏览、查看状态和取消操作不触发无关安装。登录、许可、系统权限等需要本人操作时，由原功能在实际需要的步骤提示。

选择[窗口录屏](../【MacOS】jrecord.command/README.md)后，执行相邻的完整录屏包。真实入口先展示用途并体检所需依赖，再打开 fzf，从全部应用（含浏览器）中搜索并选择一个窗口。选窗层按 `←` 返回功能菜单。取消不开始录制，默认无声音，输出为不覆盖的独立 MP4。录制前再次验证窗口身份。系统录屏权限仍须由本人在系统设置中授予。

录屏配置中的 `←` 返回窗口选择；帧率／声音子菜单中的 `←` 返回配置，手动帧率输入中的 `←` 返回帧率菜单。窗口选择中的 `←` 直接回到当前 `list` 功能菜单，不取消整个菜单，也不额外要求按回车。Esc 保留取消本轮的含义。录制完成后的目录询问按 `←` 同样回到功能菜单，已经保存的文件保留且不重复录制。

选择「网页整页截图」，粘贴浏览器地址（如 `file:///tmp/AccessQR/index.html`）或拖入本地文件，再输入或拖入保存目录或新的 `.png` 路径。保存位置直接回车，整页 PNG 保存到系统桌面。保存后留在 `jshot` 等待下一页，按 `Ctrl+C` 结束。[jshot 使用说明](../【MacOS】jshot.command/README.md)

选择[文件拆分](../【MacOS】split.command/README.md)或[分卷合并](../【MacOS】merge.command/README.md)后，由对应脚本展示自述并等待确认，再要求手动输入或拖入目标。两个功能不接收路径参数，也不默认处理当前目录；空输入、无效路径或没有可处理文件时持续询问。拆分支持文件及第一层目录文件，合并要求至少一组完整的两卷以上分卷；最终执行菜单默认取消，可用 `←` 返回上一选择层。源文件和分卷默认保留，删除仅接受精确 `YES`。

选择[离线 OCR](../【MacOS】orc.command/README.md)后，转交 [**Indra OCR**](https://pypi.org/project/indra-ocr/) 包；首屏 `←` 返回本菜单，回车继续后可输入或拖入图片／PDF。脚本按需准备独立虚拟环境和首次识别所需模型；工具和完整模型就绪后可从终端用 `orc --offline` 离线运行。

选择[内网穿透](../【MacOS】tunnel.command/README.md)后，“开启共享”自动检查并准备 ngrok 与 jq，首次使用时可直接在终端绑定自己的 ngrok 账号。“查看共享”和“结束共享”可直接使用。启用共享后关闭终端，可选择“结束共享”或“保留后台”。已保留的共享可从同一菜单按编号结束，关机或重启后需手动重新开始。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、结构约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行时说明和核心流程已经写在 `【MacOS】list.command` 内部，不依赖同级 `README.md`。

本 README 只用于源码浏览、维护说明和当前流程说明。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A([启动 【MacOS】list.command])
    B[体检现有 fzf]
    A --> B
    C[由 Homebrew 安装或修复并复检]
    B -->|缺失或损坏| C
    D[构建 JobsMacEnv 功能菜单]
    B -->|可用| D
    C -->|复检通过| D
    C -->|失败| I[显示文本清单和失败状态]
    E[使用 fzf 选择功能]
    D --> E
    F[确认功能，按需补齐依赖后执行]
    E --> F
    G[回车返回菜单]
    F -->|普通完成| G
    F -->|录屏返回上一级| E
    H([退出菜单])
    G --> E
    E -->|退出| H
```

菜单依赖处理顺序：

```mermaid
flowchart TD
    A[现有 fzf] -->|可用| C[JobsMacEnv 功能菜单]
    A -->|缺失或损坏| B[按需准备 Homebrew 和 fzf]
    B -->|复检通过| C
    C --> D[执行选中功能]
```

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">附：媒体转换入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`list` 菜单已拆分展示媒体转换快捷入口：`to`、`mp4`、`mov`、`webm`、`mkv`、`avi`、`m4v`、`mp3`、`m4a`、`aac`、`wav`、`flac`、`ogg`、`opus`、`to gif`。

这些菜单项全部复用 `【MacOS】to.command`，没有复制业务逻辑。选择 `mp4` 时等价于执行：

```zsh
to mp4
```

进入后继续拖入或输入源文件路径，再按提示输入输出文件名。`gif` 仍保留为录制入口，GIF 转换在菜单中显示为 `to gif`。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">七、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行日志默认写入 `$TMPDIR`，文件名通常来自脚本名去掉扩展名：

```shell
$TMPDIR/list.log
```

[**Homebrew**](https://brew.sh/) 安装路径由用户选择：已有可运行安装时复用；确实需要安装时先强提示，只有精确输入大写 `YES` 才选择系统标准目录，其它输入或直接回车选择当前用户的 `.local/homebrew`。`YES` 只表示选择路径，权限与密码由官方安装器实际处理；有管理员权限也可以选用户目录。选定路径失败立即停止，不自动切换；`Ctrl+C` / 输入结束取消整个任务。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">搜索说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

搜索说明：`list` 菜单搜索会匹配功能名、短命令、说明和脚本目标，例如输入 `tts` 可匹配本地朗读，输入 `orc`、`OCR` 或“文字识别”可匹配离线 OCR，输入 `tunnel` 或“内网穿透”可匹配公网映射。
