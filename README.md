# 🌍 [**JobsMacEnvVarConfig**](https://github.com/JobsKits/JobsMacEnvVarConfig)

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Shell zsh](https://img.shields.io/badge/shell-zsh-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、适合解决什么问题](#jobs-toc-heading-2)
- [二、目录结构](#jobs-toc-heading-3)
- [三、安装方式](#jobs-toc-heading-4)
- [四、安装流程](#jobs-toc-heading-5)
- [五、配置入口](#jobs-toc-heading-6)
  - [1、声明式环境配置](#jobs-toc-heading-7)
  - [2、个人终端函数集合](#jobs-toc-heading-8)
- [六、已支持的环境](#jobs-toc-heading-9)
- [七、常用能力](#jobs-toc-heading-10)
  - [1、轻量 zsh 主入口](#jobs-toc-heading-11)
  - [2、macOS 路径拖入解析](#jobs-toc-heading-12)
  - [3、终端相关自定义函数重点说明](#jobs-toc-heading-13)
    - [3.0 list：功能菜单总入口](#jobs-toc-heading-14)
    - [3.1 m5c：MD5 文件一致性比较](#jobs-toc-heading-15)
    - [3.2 flat：URL 编码去乱码 / 解码](#jobs-toc-heading-16)
    - [3.3 clean：清除终端历史、用户缓存 + Command+K 式清屏](#jobs-toc-heading-17)
    - [3.4 clr：清空 Chrome 下载记录](#jobs-toc-heading-18)
    - [3.4.1 dq：修复新装 App 打不开 / 废纸篓提示](#jobs-toc-heading-19)
    - [3.5 zz \<路径\>：跳转到真实目录](#jobs-toc-heading-20)
    - [3.5 x \<脚本文件\>：给脚本加执行权限并立即执行](#jobs-toc-heading-21)
    - [3.6 cor：颜色格式转换器](#jobs-toc-heading-22)
    - [3.7 shell：用 fzf 选择并切换默认 Shell](#jobs-toc-heading-23)
    - [3.8 download \<url\>：媒体下载，yt-dlp 优先并可兜底 cobalt](#jobs-toc-heading-24)
    - [3.9 Ctrl + G：把命令行最后一个路径参数解析成真实路径](#jobs-toc-heading-25)
    - [3.10 【MacOS】shell\_behavior.zsh/【MacOS】shell\_behavior.zsh：交互式终端默认行为](#jobs-toc-heading-26)
    - [3.10.1 【MacOS】git\_behavior.zsh/【MacOS】git\_behavior.zsh：Git 路径显示修正与推送网络入口挂载](#jobs-toc-heading-27)
    - [3.11 trs：macOS 原生翻译入口](#jobs-toc-heading-28)
    - [3.12 gif：终端 / 全屏录制并转为高质量 GIF / MP4](#jobs-toc-heading-29)
    - [3.13 simios：Xcode iOS Simulator Runtime 下载 / 补齐](#jobs-toc-heading-30)
    - [3.14 【MacOS】local.zsh/【MacOS】local.zsh：Scripts 模块加载器](#jobs-toc-heading-31)
- [八、更新配置](#jobs-toc-heading-32)
- [九、注意事项](#jobs-toc-heading-33)
- [10、推荐维护方式](#jobs-toc-heading-34)
- [十一、当前源码目录结构](#repository-layout)
- [十二、本仓脚本流程](#repository-script-flows)
  - [【MacOS】install.command](#jobs-toc-heading-37)
  - [【MacOS】install.command](#jobs-toc-heading-38)
  - [【MacOS】update.command](#jobs-toc-heading-39)
  - [【MacOS】install\_jdk17.command](#jobs-toc-heading-40)
  - [【MacOS】list.command](#jobs-toc-heading-41)
  - [【MacOS】tunnel.command](#jobs-toc-heading-42)
  - [【MacOS】a.command](#jobs-toc-heading-43)
  - [【MacOS】b.command](#jobs-toc-heading-44)
  - [【MacOS】i.command](#jobs-toc-heading-45)
  - [【MacOS】rb.command](#jobs-toc-heading-46)
  - [【MacOS】save.command](#jobs-toc-heading-47)
  - [【MacOS】x.command](#jobs-toc-heading-48)
  - [【MacOS】zz.command](#jobs-toc-heading-49)
  - [【MacOS】shell.command](#jobs-toc-heading-50)
  - [【MacOS】d.command](#jobs-toc-heading-51)
  - [【MacOS】check1.command](#jobs-toc-heading-52)
  - [【MacOS】check.command](#jobs-toc-heading-53)
  - [【MacOS】c.command](#jobs-toc-heading-54)
  - [【MacOS】fixfvm.command](#jobs-toc-heading-55)
  - [【MacOS】buildCheck.command](#jobs-toc-heading-56)
  - [【MacOS】apk.command](#jobs-toc-heading-57)
  - [【MacOS】ipa.command](#jobs-toc-heading-58)
  - [【MacOS】config.command](#jobs-toc-heading-59)
  - [【MacOS】jcode.command](#jobs-toc-heading-60)
  - [【MacOS】codemap.command](#jobs-toc-heading-61)
  - [【MacOS】clean.command](#jobs-toc-heading-62)
  - [【MacOS】clr.command](#jobs-toc-heading-63)
  - [【MacOS】dq.command](#jobs-toc-heading-64)
  - [【MacOS】jdf.command](#jobs-toc-heading-65)
  - [【MacOS】download.command](#jobs-toc-heading-66)
  - [download.cmd](#jobs-toc-heading-67)
  - [【MacOS】to.command](#jobs-toc-heading-68)
  - [【MacOS】gif.command](#jobs-toc-heading-69)
  - [【MacOS】jrecord.command](#jobs-toc-heading-70)
  - [【MacOS】m5c.command](#jobs-toc-heading-71)
  - [【MacOS】split.command](#jobs-toc-heading-72)
  - [【MacOS】merge.command](#jobs-toc-heading-73)
  - [【MacOS】flat.command](#jobs-toc-heading-74)
  - [【MacOS】decode.command](#jobs-toc-heading-75)
  - [【MacOS】cor.command](#jobs-toc-heading-76)
  - [【MacOS】ts.command](#jobs-toc-heading-77)
  - [【MacOS】trs.command](#jobs-toc-heading-78)
  - [【MacOS】tts.command](#jobs-toc-heading-79)
  - [【MacOS】orc.command](#jobs-toc-heading-80)
  - [【MacOS】simios.command](#jobs-toc-heading-81)
  - [【MacOS】pods.command](#jobs-toc-heading-82)
  - [【MacOS】repair\_gem\_extensions.command](#jobs-toc-heading-83)
  - [【MacOS】cocoapods\_network\_tests.zsh/【MacOS】cocoapods\_network\_tests.zsh](#jobs-toc-heading-84)
  - [【MacOS】update\_integration\_test.zsh/【MacOS】update\_integration\_test.zsh](#jobs-toc-heading-85)
- [十三、启动提示与模块加载](#jobs-toc-heading-86)
- [十四、命令菜单与媒体转换](#jobs-toc-heading-87)
- [十五、clr：清空 Chrome 下载历史](#jobs-toc-heading-88)
- [十六、分项安装与卸载](#selective-environment-manager)
  - [【MacOS】环境管理后端.command](#jobs-toc-heading-90)
  - [【MacOS】卸载终端环境.command](#jobs-toc-heading-91)

</details>
<!-- jobs-toc:end -->

[当前源码目录结构](#repository-layout) · [本仓脚本流程](#repository-script-flows) · [分项安装与卸载](#selective-environment-manager)

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

- 这是一个面向 **MacOS** 的个人开发环境配置同步项目。
- 它把零散堆在 `~/.zshrc`、`~/.bash_profile` 里的环境变量、PATH、别名和个人命令拆分成模块，并通过 `【MacOS】install.command` 同步到用户目录 `~/.JobsMacEnv`。

| 功能类别 | 具体能力与入口 |
| --- | --- |
| 环境部署与工具维护 | [环境同步](./【MacOS】install.command/README.md)部署配置和短命令；[install](./scripts/【MacOS】install.command/README.md)多选安装依赖；[update](./scripts/【MacOS】update.command/README.md)无参数维护，与[桌面右键独立入口](../../OS@Extension/MacOS@Extension/【MacOS】更新开发环境（update）/README.md)共用 Dart Pub 缓存选择 |
| 分项安装与反安装 | [图形管理面板](./安装面板/README.md)勾选配置和命令；[原生后端](./安装面板/【MacOS】环境管理后端.command/README.md)按收据部署与恢复；[终端多选卸载](./安装面板/【MacOS】卸载终端环境.command/README.md)保留终端操作方式 |
| 配置与会话 | `a` / `b` / `config` 打开配置，`save` 重载，`rb` 重启 Shell，`shell` 选择登录 Shell，`list` 搜索并执行功能 |
| Flutter / iOS 工程 | [frun](./scripts/【MacOS】frun.command/README.md) 进入备战状态，输入或拖入 Dart main 独立运行；项目目录选择、FVM 路由与诊断、JDK 17、构建前检查、APK / iOS 构建、模拟器运行时、本地 Pod 自检、Gem 原生扩展检查与修复 |
| 文件与本机处理 | `zz` 解析替身与软链接，`x` 授权并执行文件，`m5c` 比较摘要，[jsplit](./scripts/【MacOS】split.command/README.md) 拆分文件，[jmerge](./scripts/【MacOS】merge.command/README.md) 校验分卷并还原，`dq` 处理所选目标隔离标记，`clean` 清理历史与约定的本机缓存 |
| 媒体 | [download](./scripts/【MacOS】download.command/README.md) 识别网页视频并按页归档，`to` 及格式短命令转换，`gif` 录制终端 / 屏幕并生成媒体，[jrecord](./scripts/【MacOS】jrecord.command/README.md) 单选应用窗口录制，[jshot](./scripts/【MacOS】jshot.command/README.md) 接收浏览器地址或本地文件并保存整页 PNG |
| 文本与语音 | `flat` / `decode` URL 解码，`cor` 颜色互转及色块，`ts` 时间戳与时区，`trs` 系统翻译，`tts` 本地语音引擎选择、合成与播放，[orc](./scripts/【MacOS】orc.command/README.md) 离线 OCR，命令不区分大小写 |
| 目录共享与浏览器 | `jdf` 使用 dufs + Caddy 临时共享目录。[内网穿透](./scripts/【MacOS】tunnel.command/README.md)将目录或本地 Web 服务暂时开放到公网。`clr` 通过本地 Chrome 扩展清空下载记录并保留下载文件 |
| 开发索引与文档 | `codemap` 构建代码地图；独立 Markdown 过滤器维护本地目录标签与远端折叠目录 |

每个命令的功能、输入输出和独立 README 均在 [scripts 功能目录](./scripts/README.md)逐项列出；本页的[脚本流程](#repository-script-flows)说明关键执行步骤。命令名相近不代表作用相同，例如 `clean` 清理 Shell 历史及约定对象，`clr` 只清浏览器下载记录。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、适合解决什么问题 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 新 Mac 初始化开发环境时，快速恢复常用 Shell 配置。
- 避免把所有配置都塞进一个巨大的 `~/.zshrc`。
- 统一管理 **Java**、**Android**、**Flutter**、**Node**、**Rust**、**Python**、**Ruby**、**Go** 等开发环境入口。
- 让系统级 `~/.zshrc` 保持轻量，只负责加载 `~/.JobsMacEnv`。
- 支持本机私有配置和公共配置分离。
- `frun` 在新终端等待输入或拖入含 `main` 的 `.dart` 文件，运行后继续等待。Jobs 双 SDK 工程按设备自动选择官方 stable 或鸿蒙专版。支持 `frun -d chrome 文件.dart`、`--dry-run` 和 Flutter 参数透传，详见[独立运行说明](./scripts/【MacOS】frun.command/README.md)。
- `codemap`：为当前目录或手工输入、拖入的一个或多个目录构建 [**CodeGraph**](https://github.com/colbymchenry/codegraph) 代码地图，详见 [使用说明](./scripts/【MacOS】codemap.command/README.md)。配置同步会注册此命令；引擎由独立安装器安装。
- `orc`：通过 [**Indra OCR**](https://pypi.org/project/indra-ocr/) 识别图片和 PDF；`ORC`、`Orc` 等全部大小写组合等效。首次实际使用按需安装独立 Python 环境及依赖，模型首次获取后可离线识别，详见 [OCR 使用说明](./scripts/【MacOS】orc.command/README.md)。
- [全局 Markdown 目录过滤器](./scripts/【MacOS】⚙️配置全局Markdown目录过滤器.command/README.md)：每台电脑一次，统一配置本地 `[toc]` 与暂存 / 远端折叠目录的双向转换。功能、入口、测试和转换副本均在本仓脚本包中；环境同步只复制脚本包，不自动写入 Git 配置。JobsGenesis 下载入口先完成递归拉取，再单独询问：回车才安装，输入任意字符后回车跳过；附加配置失败不影响拉取结果。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、目录结构 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
.
├── 安装面板/
│   ├── 【MacOS】🌍环境配置管理.app  # 分项安装与卸载图形面板
│   ├── 【MacOS】环境管理后端.command/  # 分项安装、收据与安全恢复
│   ├── 【MacOS】卸载终端环境.command/  # fzf 多选卸载入口
│   ├── 【MacOS】构建安装面板.command/
│   ├── Sources/                    # 面板源码
│   └── Resources/                  # 构建配置与翻译
├── 【MacOS】install.command/
│   ├── 【MacOS】install.command             # 主安装 / 同步脚本
│   └── README.md                   # 安装入口说明
├── sync_env.txt                    # 声明式环境配置
├── icon.png                        # 项目图标
├── Sys/
│   ├── .zshrc                      # 轻量 zsh 主入口模板
│   ├── .zprofile
│   ├── .zshenv
│   ├── .zlogin
│   ├── .zlogout
│   ├── .bashrc
│   └── .bash_profile
├── scripts/
│   ├── 【MacOS】install_jdk17.command/
│   │   ├── 【MacOS】install_jdk17.command   # JDK 17 安装脚本，保持原版脚本位置
│   │   └── README.md               # 对应自述与流程图
│   ├── 【MacOS】trs.command/
│   │   ├── 【MacOS】trs.command             # macOS 原生翻译入口脚本
│   │   └── README.md
│   ├── 【MacOS】tts.command/
│   │   ├── 【MacOS】tts.command # Supertonic 本地 TTS 朗读入口
│   │   └── README.md
│   ├── 【MacOS】orc.command/
│   │   ├── 【MacOS】orc.command             # Indra OCR 入口，命令不区分大小写
│   │   └── README.md
│   ├── 【MacOS】gif.command/
│   │   ├── 【MacOS】gif.command             # 终端 / 全屏录制并转 GIF 脚本
│   │   └── README.md
│   ├── 【MacOS】simios.command/
│   │   ├── 【MacOS】simios.command          # Xcode iOS Simulator Runtime 下载 / 补齐脚本
│   │   └── README.md
│   ├── 【MacOS】list.command/
│   │   ├── 【MacOS】list.command            # fzf 功能菜单总入口
│   ├── 【MacOS】jcode.command/
│   │   ├── 【MacOS】jcode.command           # VS Code 命令行入口包装脚本
│   ├── 【MacOS】codemap.command/
│   │   ├── 【MacOS】codemap.command         # 当前目录或指定目录的 .codegraph 构建入口
│   │   └── README.md
│   ├── 【MacOS】⚙️配置全局Markdown目录过滤器.command/
│   │   ├── 【MacOS】⚙️配置全局Markdown目录过滤器.command
│   │   ├── GlobalMarkdownToc.mjs   # 全局安装、状态、显式目标恢复与卸载
│   │   ├── MarkdownToc.mjs         # 独立转换副本，不依赖源仓库位置
│   │   ├── GlobalMarkdownToc.Tests.mjs
│   │   └── README.md
│   ├── 【MacOS】pods.command/
│   │   ├── 【MacOS】pods.command            # 本地 CocoaPods Pod 编译 / podspec lint 自检入口
│   │   └── README.md
│   ├── 【MacOS】m5c.command/
│   │   ├── 【MacOS】m5c.command             # MD5 文件一致性比较工具
│   │   └── README.md
│   ├── 【MacOS】split.command/
│   │   ├── 【MacOS】split.command  # jsplit 文件拆分入口
│   │   └── README.md
│   ├── 【MacOS】merge.command/
│   │   ├── 【MacOS】merge.command  # jmerge 分卷合并入口
│   │   └── README.md
│   ├── 【MacOS】jrecord.command/
│   │   ├── 【MacOS】jrecord.command  # jrecord：依赖体检、可返回的窗口选择及录制
│   │   ├── Core/                    # 随包提供的原生 Swift 录屏内核源码
│   │   └── README.md
│   ├── 【MacOS】jshot.command/
│   │   ├── 【MacOS】jshot.command  # jshot：网页整页截图
│   │   └── README.md
│   ├── 【MacOS】flat.command/
│   │   ├── 【MacOS】flat.command  # URL 编码去乱码 / 解码工具
│   │   └── README.md
│   ├── 【MacOS】dq.command/
│   │   ├── 【MacOS】dq.command              # 修复新装 App 打不开 / 废纸篓提示
│   │   └── README.md
│   ├── 【MacOS】jdf.command/
│   │   ├── 【MacOS】jdf.command            # dufs + Caddy 局域网目录共享入口
│   │   └── README.md
│   ├── 【MacOS】tunnel.command/
│   │   ├── 【MacOS】tunnel.command         # ngrok 内网穿透与映射管理
│   │   └── README.md
│   └── *.command/                  # 其余模块均按“脚本全名文件夹 + 脚本 + README”管理
└── zsh/
    ├── 【MacOS】bootstrap.zsh/【MacOS】bootstrap.zsh               # 启动层：交互式环境、Oh My Zsh、Homebrew
    ├── 【MacOS】env_methods.zsh/【MacOS】env_methods.zsh             # 环境变量 / PATH 工具方法
    ├── aliases.zsh                 # 自动生成的别名文件
    ├── 【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh             # 自定义模块挂载入口
    └── custom/
        ├── 【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh      # 交互式终端行为：默认 cd 桌面、clean 清屏清历史
        ├── 【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh        # Git 路径显示修正与推送网络入口挂载
        ├── 【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh  # macOS 拖入路径解析
        └── 【MacOS】local.zsh/【MacOS】local.zsh               # Scripts 模块加载器
```

安装后会同步到：

```text
~/.JobsMacEnv
├── .zshrc
├── 【MacOS】install.command
├── sync_env.txt
├── README.md
├── Scripts/
│   ├── 【MacOS】install_jdk17.command/【MacOS】install_jdk17.command
│   ├── 【MacOS】trs.command/【MacOS】trs.command
│   ├── 【MacOS】tts.command/【MacOS】tts.command
│   ├── 【MacOS】orc.command/【MacOS】orc.command
│   ├── 【MacOS】gif.command/【MacOS】gif.command
│   ├── 【MacOS】simios.command/【MacOS】simios.command
│   ├── 【MacOS】list.command/【MacOS】list.command
│   ├── 【MacOS】m5c.command/【MacOS】m5c.command
│   ├── 【MacOS】split.command/【MacOS】split.command
│   ├── 【MacOS】merge.command/【MacOS】merge.command
│   ├── 【MacOS】flat.command/【MacOS】flat.command
│   ├── 【MacOS】dq.command/【MacOS】dq.command
│   ├── 【MacOS】jdf.command/【MacOS】jdf.command
│   ├── 【MacOS】tunnel.command/【MacOS】tunnel.command
│   └── *.command/*.command
└── zsh/
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、安装方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

进入项目目录后执行：

```bash
chmod +x 【MacOS】install.command/【MacOS】install.command
./【MacOS】install.command/【MacOS】install.command
```

也可以在 **Finder** 中双击 `【MacOS】install.command` 执行。

安装过程中按终端提示决定是否继续、是否全局更新 Homebrew、是否安装缺失的 `JAVA_VERSION` 指定的 JDK，以及是否替换当前的 `~/.zshrc`。同步后，功能脚本可独立运行，也可用 `list` 打开 fzf 菜单查询后运行。

- `m5c` 可比较两个文件的 MD5，判断文件字节内容是否一致。
- `flat` 可对 URL 编码文本执行去乱码 / 解码，并自动复制结果到剪贴板。
- `trs` 首次使用时会对 `fzf` / `translate-cli` 这类必需依赖执行补齐流程。
- `tts` 会调用 `【MacOS】tts.command`，输入文本后通过本地 Supertonic 服务生成并播放语音。
- `gif` 首次使用时会检测 Homebrew / asciinema / agg / ffmpeg。启动时按回车默认录制当前终端，进入设置菜单可选择全屏录制。
- `simios` 会先检测完整 Xcode / xcode-select / xcodebuild / Xcode license / 首次启动组件，再执行 iOS Simulator Runtime 下载。

替换 `~/.zshrc` 的三种输入：

```text
直接回车              立即替换（不备份）
大写 YES + 回车        先备份再替换
其它任意字符 + 回车     跳过替换
```

选择备份时，旧文件会保存为：

```text
~/.zshrc.backup.YYYYMMDDHHMMSS
```

安装完成后，立即生效：

```bash
source ~/.zshrc
```

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、安装流程 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A([开始])
    B[运行安装脚本并阅读自述]
    P{回车确认}
    Q([取消])
    C[解析 sync_env.txt]
    HB[Homebrew健康体检]
    FZF[验证 fzf，按需补齐或修复]
    D{是否检测到配置的 JDK 主版本}
    E[询问是否自动安装配置的 JDK}
    F[同步 zsh 配置和环境文件到 ~/.JobsMacEnv/]
    T["同步 scripts/ 下的脚本包到 ~/.JobsMacEnv/Scripts/"]
    G[生成环境变量和别名]
    CMD[安装快捷命令到 ~/.local/bin/]
    H{是否替换 ~/.zshrc}
    I[替换 ~/.zshrc，输入 YES 时先备份]
    J[保留当前 ~/.zshrc]
    K[提示 source ~/.zshrc]
    L([完成])

    A --> B --> P
    P -- 继续 --> C --> HB --> FZF --> D
    P -- 取消 --> Q
    D -- 已存在 --> F
    D -- 不存在 --> E --> F
    F --> T --> G --> CMD --> H
    H -- 是 --> I --> K
    H -- 否 --> J --> K
    K --> L
```

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、配置入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">1、声明式环境配置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

主要修改：

```text
sync_env.txt
```

示例：

```ini
[JAVA]
JAVA_VERSION=17
# 省略时，按 JAVA_VERSION 生成 Temurin、Zulu、OpenJDK 候选。
# JAVA_CANDIDATES=temurin@17,zulu@17,openjdk@17

[ANDROID]
ANDROID_SDK_DEFAULT=$HOME/Library/Android/sdk

[FLUTTER]
# USE_FVM=true：PATH 兜底 + 交互式 shell 挂载按 .fvmrc 解析版本的 flutter()/jdart()
# FLUTTER_CANDIDATES：逗号分隔，按顺序取第一个真实存在的目录挂到 PATH
USE_FVM=true
FLUTTER_CANDIDATES=$HOME/fvm/default/bin,$HOME/development/flutter/bin

[NODE]
ENABLE_PNPM=true
ENABLE_COREPACK=true
NVM_DIR=$HOME/.nvm

[PATH]
$HOME/bin
$HOME/.local/bin
$HOME/.pub-cache/bin
$HOME/.cargo/bin
$HOME/go/bin

[ALIASES]
ll=ls -alF
gs=git status
ga=git add .
gc=git commit
gp=git push
gl=git pull
```

执行安装脚本后，会根据 `sync_env.txt` 生成：

```text
~/.JobsMacEnv/zsh/env.zsh
~/.JobsMacEnv/zsh/aliases.zsh
```

因此不要直接长期手改这两个生成文件。需要变更时，优先改 `sync_env.txt`。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">2、个人终端函数集合 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

个人终端函数和本机专属内容统一放这里：

```text
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

适合放：

- 个人项目路径
- 私有别名
- 常用 zsh 函数
- 终端快捷命令
- 临时开关

例如开启拖入路径自动解析：

```zsh
export JOBS_ALIAS_DRAG_AUTO_RESOLVE=true
```

个人命令按功能拆到 `Scripts/<脚本全名>/<脚本全名>`，每个脚本文件夹都带独立 `README.md` 和 Mermaid 流程图，`【MacOS】local.zsh/【MacOS】local.zsh` 只负责加载这些模块。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">六、已支持的环境 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 类型 | 说明 |
|---|---|
| Java | 自动解析 JDK 版本，默认 JDK 17 |
| Android | 配置 Android SDK、platform-tools、emulator 等路径 |
| Flutter | 支持 FVM 优先，也支持普通 Flutter SDK 路径 |
| Node | 支持 NVM、Corepack、PNPM |
| Rust | 支持 Cargo 路径 |
| Python | 支持 pyenv |
| Ruby | 支持 rbenv |
| Go | 支持 GOPATH 和 Go bin 路径 |
| Homebrew | 自动兼容 Apple Silicon 和 Intel 路径 |
| trs | macOS 原生翻译入口，中文固定为一端，fzf 选择对方语言 |
| orc / ORC | Indra OCR 图片／PDF 识别入口；工具及模型就绪后可离线，支持全部大小写组合 |
| gif | 终端 / 全屏录制入口，基于 asciinema + agg / screencapture + ffmpeg 生成高质量 GIF / MP4 |
| jrecord | 默认列出全部应用（含浏览器）的可录窗口，复核所选窗口身份，保存独立 MP4 |
| jshot | 粘贴浏览器地址（含 `file:///`）或拖入本地文件，保存浏览器内容的整页 PNG。输出位置可输入或拖入，回车默认使用系统桌面 |
| simios | 检测完整 Xcode 环境并下载 / 补齐 iOS Simulator Runtime |
| list | fzf 功能菜单总入口，展示可执行能力并分发到具体脚本 |
| tunnel | 临时公开本地目录或 Web 服务，支持数字子域、后台保留、查看和结束共享 |
| jcode | VS Code 命令行入口包装脚本，支持 `jcode .` 打开当前目录 |
| m5c | MD5 文件一致性比较工具，支持输入或拖入两个文件路径 |
| jsplit / jmerge | 交互输入或拖入明确目标，校验后拆分文件或还原完整分卷组，默认保留来源文件 |
| flat | URL 编码去乱码 / 解码工具，支持普通 URL Decode 和 `--plus` 表单编码模式 |
| clr | 清空 Google Chrome 下载记录，不删除真实下载文件 |
| dq | 解决新装 App 无法打开、被系统建议移到废纸篓的问题（清理 macOS quarantine 隔离标记） |

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">七、常用能力 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">1、轻量 zsh 主入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

系统 `~/.zshrc` 只负责加载：

```zsh
export JOBS_MAC_ENV_HOME="$HOME/.JobsMacEnv"

jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/【MacOS】bootstrap.zsh/【MacOS】bootstrap.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/【MacOS】env_methods.zsh/【MacOS】env_methods.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/env.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/aliases.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh"
```

核心配置都在 `~/.JobsMacEnv` 下维护。

### <span id="jobs-toc-heading-12" data-jobs-toc="v2">2、macOS 路径拖入解析 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh` 用来处理 Finder 拖入终端的路径。

默认快捷键：

```text
Ctrl + G
```

作用：把当前命令行最后一个路径参数解析成真实路径，支持：

- Finder 替身文件
- Unix 软链接
- 普通文件和目录
- 带空格、括号、转义字符的路径

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">3、终端相关自定义函数重点说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

这些命令不是系统自带命令，而是本项目挂载到 zsh 里的个人终端能力。加载顺序在：

```zsh
zsh/【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh
```

默认顺序是：

```zsh
【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh
【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh
【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh
【MacOS】local.zsh/【MacOS】local.zsh
```

也就是说，`【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh` 放终端默认行为，`【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh` 放 Git 中文路径 / emoji 路径显示修正和推送网络入口挂载，`【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh` 放路径拖入解析，`【MacOS】local.zsh/【MacOS】local.zsh` 只加载 `Scripts/<脚本全名>/<脚本全名>` 模块，并兼容旧版平铺结构 `Scripts/*.command`。

#### <span id="jobs-toc-heading-14" data-jobs-toc="v2">3.0 `list`：功能菜单总入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】list.command/【MacOS】list.command
```

用法：

```zsh
list
```

行为：

- 启动后先显示脚本自述文件并等待回车。
- 对 Homebrew 执行健康体检。
- 对 Homebrew 安装的 `fzf` 执行健康体检。
- 使用 `fzf` 展示当前可执行功能。
- 选择功能后分发到对应脚本，例如 `m5c`、`flat`。

注意：

- `list` 命令名非常通用，存在和 alias、函数或第三方工具冲突的风险。
- 安装脚本会检测命令名冲突并给出警告，但不会静默覆盖其他路径里的命令。
- 涉及 Homebrew / fzf 更新时，统一规则是：回车跳过，输入任意字符后回车才执行更新流程。

#### <span id="jobs-toc-heading-15" data-jobs-toc="v2">3.1 `m5c`：MD5 文件一致性比较 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】m5c.command/【MacOS】m5c.command
```

用法：

```zsh
m5c
```

行为：

- 启动后先显示脚本自述文件并等待回车。
- 让用户输入或拖入第一个文件路径。
- 再让用户输入或拖入第二个文件路径。
- 分别计算两个文件的 MD5。
- 输出两个文件的字节内容是否一致。

注意：

- `m5c` 表示 MD5 Compare，命令名短，不覆盖 macOS 系统自带 `md5`。
- MD5 适合日常文件校验和去重，不适合密码、安全签名或强安全校验。

#### <span id="jobs-toc-heading-16" data-jobs-toc="v2">3.2 `flat`：URL 编码去乱码 / 解码 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】flat.command/【MacOS】flat.command
```

用法：

```zsh
flat
flat "%E4%BD%A0%E5%A5%BD"
flat --plus "hello+world%21"
```

行为：

- 启动后先显示脚本自述文件并等待回车。
- 无参数时进入交互输入，可连续解码多段 URL 编码文本。
- 带参数时逐个解码参数。
- 解码结果会自动复制到系统剪贴板。

注意：

- 默认模式只做标准 URL Decode。
- `--plus` 会把 `+` 解析为空格，适合表单编码内容。
- `flat` 作为去乱码入口，短、好输入，并通过 `list` 菜单展示用途，降低记忆成本。

#### <span id="jobs-toc-heading-17" data-jobs-toc="v2">3.3 `clean`：清除终端历史、用户缓存 + Command+K 式清屏 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
scripts/【MacOS】clean.command/【MacOS】clean.command
```

用法：

```zsh
clean
```

结果与范围如下。

- 快速预览 Xcode 六组，可让 Xcode 与 iOS 模拟器保持打开。已关机设备及所选构建产物在复检后处理。
- `clean --scan-developer` 只读预览开发构建产物、可重建依赖及 npm 清理残留的路径和占用。交互运行时在对应阶段输入 `s` 后回车可进入选择。 含不可写的非空 `root` 目录时，核对路径后输入大写 `YES` 才使用 `sudo`。

- 经常规阶段确认后清空当前用户标准 `~/.zsh_history`。
- 顺带清空 macOS `~/.zsh_sessions/*.history`、`~/.zsh_sessions/*.historynew` 里残留的会话历史。
- 如果检测到 Homebrew，顺手执行 `brew cleanup` 清理旧版本包和缓存。
- 按选择和复检结果清理当前用户 `Library/Caches` 下的指定项目，保留根目录。
- 清空当前终端可视区域。
- 清空终端滚动缓冲区，也就是往上滚动时看到的旧输出。
- 清屏效果按 Command+K 的目标处理：不是普通 `clear`，而是连 scrollback 一起清掉。
- 当前 shell 的历史记录设置继续生效。

适合场景：

- 终端里刚输入过 token、密码、私有路径、临时命令，不希望留在历史里。
- 录屏、截图、演示前，希望终端画面和滚动缓冲都干净。
- 想要一次性清掉历史文件，而不是只执行普通 `clear`。

注意：

- `clean` 先展示清理范围，按回车继续，按 `Ctrl+C` 取消；非交互环境退出。
- 用户缓存直接删除，不经过废纸篓。缓存入口为符号链接时跳过；无权限删除的项目记录日志并继续，应用后续可能重新生成缓存。
- `brew cleanup` 只在检测到 `brew` 时执行；Homebrew 缺失时跳过。失败记录并继续其他步骤，最后返回失败状态。
- 旧历史一旦被清空，就不要指望通过方向键、`history`、`~/.zsh_history` 再找回来。
- `clear` 只清当前可视区域，不清滚动缓冲；`clean` 使用 ANSI scrollback 清理序列和 iTerm2 ClearScrollback 扩展，目标效果对齐 Command+K。
- 这里没有调用 `clear` 命令，因此不是普通 clear 的效果。

#### <span id="jobs-toc-heading-18" data-jobs-toc="v2">3.4 `clr`：清空 Chrome 下载记录 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】clr.command/【MacOS】clr.command
```

用法：

```zsh
clr
```

行为：

- 清空 Google Chrome 下载记录，效果对齐 `chrome://downloads/` 右上角「全部清除」。
- 不删除 `~/Downloads` 或其它目录里的真实文件。
- 不退出 Google Chrome。
- 不备份 Chrome `History` 数据库。
- 默认会打开 `chrome://downloads/`，然后通过自动化点击右上角「全部清除」。

可选参数：

```zsh
clr --open-only
clr --yes
clr --js-only
clr --ui-only
```

注意：

- 默认会停一下确认：直接按回车清理；输入任意字符后回车取消。
- `--open-only` 只打开 Chrome 下载记录页，不做清理。
- `--yes` 适合自动化调用，会跳过回车确认。
- `--js-only` 只尝试 Chrome JavaScript 点击。
- `--ui-only` 只尝试 macOS 辅助功能 UI 点击。

#### <span id="jobs-toc-heading-19" data-jobs-toc="v2">3.4.1 `dq`：修复新装 App 打不开 / 废纸篓提示 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】dq.command/【MacOS】dq.command
```

用法：

```zsh
dq
dq "~/Downloads/Otty (1).dmg"
dq ~/Downloads/Otty\ \(1\).dmg
dq --open $APPLICATIONS_DIR/Otty.app
dq --dry-run ~/Downloads/Otty.dmg
```

行为：

- 只对传入路径执行 `xattr -dr com.apple.quarantine`。
- 直接输入 `dq` 时，会循环询问文件路径；可以手动输入或从 Finder 拖入。
- 不执行 `spctl --master-disable`，不全局关闭 Gatekeeper。
- 支持拖入路径、带空格路径、DMG、zip、App 和目录。

#### <span id="jobs-toc-heading-20" data-jobs-toc="v2">3.5 `zz <路径>`：跳转到真实目录 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

用法：

```zsh
zz <路径>
```

行为：

- 支持直接把 Finder 里的文件或目录拖进终端。
- 自动处理路径里的转义空格，例如 `My\ Folder`。
- 支持 `~` 展开。
- 支持 macOS Finder 替身文件 alias。
- 支持 Unix 软链接 symlink。
- 如果目标是目录，进入该目录。
- 如果目标是文件，进入文件所在目录。
- 最后输出真实目录路径，方便确认当前位置。

示例：

```zsh
zz ~/Desktop
zz $APPLICATIONS_DIR/Xcode.app
zz ~/Downloads/demo.command
```

适合场景：拖文件、拖目录、点到 Finder 替身、遇到软链接时，不用手动 `cd`、`dirname`、`realpath`。

#### <span id="jobs-toc-heading-21" data-jobs-toc="v2">3.5 `x <脚本文件>`：给脚本加执行权限并立即执行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

用法：

```zsh
x <脚本文件>
```

行为：

- 支持把 `.command`、`.sh` 或其他脚本文件直接拖进终端。
- 自动处理 Finder 拖入路径里的转义空格。
- 自动执行 `chmod +x <脚本文件>`。
- 立即执行目标脚本。
- 如果目标不存在或是目录，会直接报错并停止。

示例：

```zsh
x ./【MacOS】install.command
x ~/Downloads/test.sh
```

适合场景：下载了 `.command` / `.sh`，不想每次手动写 `chmod +x` 再执行。

#### <span id="jobs-toc-heading-22" data-jobs-toc="v2">3.6 `cor`：颜色格式转换器 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

用法：

```zsh
cor
cor '#D2D4DE'
cor '#D2D4DE80'
cor 'rgb(210,212,222)'
cor 'rgba(210,212,222,0.5)'
cor '0x80D2D4DE'
```

行为：

- 无参数执行 `cor` 时进入交互模式，可以连续输入颜色值，输入 `q` / `quit` / `exit` 退出。
- 支持 `#RRGGBB`、`#RRGGBBAA`、`rgb()`、`rgba()`、`0xAARRGGBB`。
- 输出不透明 HEX、带透明 HEX、RGB、RGBA、Flutter / Dart 常用的 `0xAARRGGBB`。
- 在支持 TrueColor 的终端里显示原色色块；不支持时自动退化到 xterm-256 色。
- 纯 Shell 实现，依赖系统自带的 `bash`、`awk`、`sed`、`printf`。

注意：

- 命令行参数里 `#`、括号、逗号容易被 shell 解释，建议直接用交互模式，或者给颜色值加引号。
- `0xAARRGGBB` 的透明度在最前面，例如 `0x80D2D4DE`。

#### <span id="jobs-toc-heading-23" data-jobs-toc="v2">3.7 `shell`：用 fzf 选择并切换默认 Shell <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

用法：

```zsh
shell
```

行为：

- 运行时扫描当前电脑已有的可用 shell，不写死固定列表。
- 优先读取 `$SYSTEM_CONFIG_DIR/shells`，这是 macOS `chsh` 官方认可的 shell 来源。
- 继续扫描 `PATH`、`$(brew --prefix)/bin`、`$(brew --prefix)/bin`、`$MACPORTS_PREFIX/bin`、`$SYSTEM_BIN_DIR`、`$SYSTEM_USR_DIR/bin`，补充 `zsh`、`bash`、`fish`、`nu`、`pwsh`、`tcsh`、`csh`、`ksh`、`dash`、`elvish`、`xonsh` 等可执行文件。
- 如果检测到 `~/.oh-my-zsh` 或当前 `ZSH` 变量，会额外列出 `ohmyzsh / zsh + Oh My Zsh`。
- fzf 列表标题是 `目前可用的终端 / Shell：↑↓ 选择，Enter 切换，Esc 取消`。
- 选中后执行 `chsh -s <shell路径>`，修改当前 macOS 用户的默认登录 shell。
- 如果目标 shell 不在 `$SYSTEM_CONFIG_DIR/shells`，会提示是否用 `sudo` 追加。不同意就取消，不会强行切换。

依赖：

```zsh
brew install fzf
```

重要说明：

- `ohmyzsh` 不是一个独立登录 shell，它是 zsh 的配置框架。选择 `ohmyzsh / zsh + Oh My Zsh` 时，实际切换的仍然是 `zsh` 路径。
- `nu` / Nushell 如果是 Homebrew 安装，常见路径是 `$(brew --prefix)/bin/nu` 或 `$(brew --prefix)/bin/nu`。只要扫描到可执行文件，就会进列表；但作为默认登录 shell 前，macOS 仍要求它在 `$SYSTEM_CONFIG_DIR/shells` 里。
- 切换完成后，需要重新打开终端窗口才会完整生效。

#### <span id="jobs-toc-heading-24" data-jobs-toc="v2">3.8 `download <url>`：媒体下载，yt-dlp 优先并可兜底 cobalt <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
scripts/【MacOS】download.command/【MacOS】download.command
```

用法：

```zsh
download --current-tab "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
download "https://www.youtube.com/shorts/xxxx?feature=share"
download --backend auto "https://example.com/video"
download --backend yt-dlp "https://example.com/video" -o "%(title)s.%(ext)s"
download --backend cobalt "https://example.com/video"
download --cobalt "https://example.com/video"
```

行为：

- 默认后端为 `auto`，先检查并调用 `yt-dlp`。
- 单网址交互下载只需输入一次 `download "网址"`。每轮结束可直接粘贴下一条网址并回车，沿用首次选项。首次和后续的空白或无效网址都会触发重新询问。按 `Ctrl+C` 退出。
- [Mac 与 Windows 用法](./scripts/【MacOS】download.command/README.md)支持网页和媒体直链。普通网页优先复用已获授权的同网址标签页，未匹配时可检查源码及后台浏览器的媒体请求，单个直接保存，多个按页面归入同一文件夹。可用 `-P` 指定保存目录，自定义 `-o` 时按模板输出。
- 网页 HLS 视频默认无损转封装为 MP4。同页发现疑似测试用的微型无声片段时自动跳过，追加 `--extractor-args "generic:keep_short=1"` 可保留。
- `--current-tab` 与旧参数 `--browser-login` 只读复用已打开的同网址标签页。可在 Chrome 打开 `chrome://inspect/#remote-debugging` 启用调试并允许本次连接。只有 `--new-browser-login` 或 `JOBS_DOWNLOAD_SCAN=fresh` 才打开独立登录窗口，`--no-browser-scan` 关闭扫描。动态扫描复用 Chrome、Edge 或 Chromium 和 yt-dlp 内的 `websockets.sync`。
- 自动检测 macOS 默认浏览器。显式 Cookie 选项优先，仅用原页或独立登录时不自动导入。
- 支持识别 Chrome、Chrome Canary、Edge、Firefox、Safari。
- 调用 `yt-dlp --cookies-from-browser <browser> <url>` 下载。
- 默认浏览器识别失败时，回退使用 `chrome`。
- 单一网址普通失败且已配置 `JOBS_DOWNLOAD_COBALT_API` 时自动切换到 [**cobalt**](https://github.com/imputnet/cobalt) API 兜底。取消、已连接原页、仅使用原页、已分组和需要登录的任务均不切换。
- `--backend cobalt` / `--cobalt` 可强制只使用 cobalt 后端。
- cobalt `picker` 多图、多视频场景默认全部保存，减少交互卡壳。
- 下载中按 `Ctrl+C` 停止。脚本删除本轮未完成的下载和分片，保留已完成的文件。

依赖：

```zsh
brew install yt-dlp ffmpeg
```

cobalt API 配置：

```zsh
export JOBS_DOWNLOAD_COBALT_API="https://your-cobalt-api.example/"
export JOBS_DOWNLOAD_COBALT_KEY="可选 Api-Key"
```

适合场景：需要登录态 cookies 的媒体优先走 `yt-dlp`；遇到 `yt-dlp` 当前站点适配失败时，用自建 cobalt API 增加兜底覆盖面。

#### <span id="jobs-toc-heading-25" data-jobs-toc="v2">3.9 `Ctrl + G`：把命令行最后一个路径参数解析成真实路径 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh
```

默认快捷键：

```text
Ctrl + G
```

行为：

- 读取当前命令行最后一个参数。
- 自动反转义 Finder 拖入路径里的空格、括号、引号等字符。
- 如果最后一个参数是有效路径，就解析成真实路径并回填到命令行。
- 支持 Finder 替身文件、Unix 软链接、普通文件、普通目录。
- 回填时使用 shell 安全转义，避免路径里的空格或特殊字符破坏命令。

示例流程：

```zsh
cd ~/Desktop/My\ Link
# 按 Ctrl + G
cd ~/RealProject
```

相关开关：

```zsh
export JOBS_ALIAS_DRAG_BINDKEY='^G'
export JOBS_ALIAS_DRAG_AUTO_RESOLVE=true
```

说明：

- `JOBS_ALIAS_DRAG_BINDKEY` 用来修改快捷键。
- `JOBS_ALIAS_DRAG_AUTO_RESOLVE=true` 后，粘贴 / 拖入单个有效路径时会尝试自动转成真实路径。
- 不想自动解析时，不设置 `JOBS_ALIAS_DRAG_AUTO_RESOLVE`，只保留 `Ctrl + G` 手动触发即可。

#### <span id="jobs-toc-heading-26" data-jobs-toc="v2">3.10 `【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh`：交互式终端默认行为 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh
```

当前默认行为：

- 只有交互式 zsh 才执行这里面的逻辑。
- 打开新终端时，如果存在 `~/Desktop`，默认进入桌面。
- `clean` 由 `scripts/【MacOS】entrypoints.command/【MacOS】entrypoints.command` 注册，真实实现位于 `scripts/【MacOS】clean.command/【MacOS】clean.command`，负责清历史、清用户缓存、执行 `brew cleanup` 和 Command+K 式清屏。

如果你不想打开终端默认进入桌面，直接注释这一段即可：

```zsh
if [[ -o interactive ]] && [[ -d "$HOME/Desktop" ]]; then
  cd "$HOME/Desktop"
fi
```

#### <span id="jobs-toc-heading-27" data-jobs-toc="v2">3.10.1 `【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh`：Git 路径显示修正与推送网络入口挂载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh
```

当前默认行为：

- 路径显示修正只在交互式 zsh 生效，不写入全局 Git 配置，也不修改仓库 `.git/config`。
- `git` 由 PATH 直接解析。`jgit` 会临时追加 `-c core.quotepath=false`，让 `jgit status`、`jgit diff --name-only` 和 `jgit ls-files` 等命令正常显示中文路径和 emoji 路径。
- 字符集优先保持用户当前语言；只有 `LC_CTYPE` 缺少 UTF-8 语义时，才补成 `UTF-8`。

临时关闭路径显示修正：

```zsh
export JOBS_GIT_QUOTEPATH_FIX=false
source ~/.zshrc
```

终端使用 `jgit clone`、`jgit fetch`、`jgit pull`、`jgit ls-remote` 或 `jgit push` 显式启用 HTTP／HTTPS 动态选路。终端 `jgit` 与 [**Sourcetree**](https://www.sourcetreeapp.com/) 共用 [Git 选路模块](./scripts/_lib/jobs_git_network_strategy/README.md)。Sourcetree 继续通过明确指定该模块的 `bin/git` 使用选路。

网络操作前动态读取当前 macOS HTTPS / HTTP / SOCKS 代理，默认优先验证并使用可达的系统代理；VPN 关闭或代理候选不可用时，再短时探测直连。两路均不可用时，单目标 HTTP(S) 推送默认等待网络恢复，重新探测后自动继续。可以取消任务，终端也可用 `JOBS_GIT_PUSH_WAIT_FOR_NETWORK=0` 在首次无线路时返回失败。选路后，原始 Git 业务命令只执行一次；代理只注入该次子进程，不保存全局 `http.proxy`，也不依赖 VPN 品牌或固定端口。TUN 接管由正常网络路径承接；可用 `JOBS_GIT_ROUTE_PRIORITY=direct` 改为直连优先。显式代理、空代理、旁路、认证 / 权限 / 证书错误及未支持的调用形式保持原行为；详细覆盖边界和验证入口见模块说明。

#### <span id="jobs-toc-heading-28" data-jobs-toc="v2">3.11 `trs`：macOS 原生翻译入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】trs.command/【MacOS】trs.command
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

安装后入口：

```text
~/.JobsMacEnv/Scripts/【MacOS】trs.command/【MacOS】trs.command
~/.local/bin/trs
```

用法：

```zsh
trs
```

行为：

- 中文固定为一端。
- 启动后直接进入 `原文 >` 输入，不再先弹出语言选择菜单。
- 默认对方语言是：英语（美国）/ en-US。
- 默认方向是：对方语言 → 中文。
- 对方语言和方向会保存到 `~/.local/share/jobs-translator/config.zsh`，下次执行 `trs` 自动沿用。
- 进入 `原文 >` 输入前，先检测当前语言对的系统翻译资源是否就绪。
- 真正输入原文并回车后，立即翻译；不会在原文输入之后才弹出环境配置菜单或下一步菜单。
- 设置菜单只通过 `空格 + 回车` 调用，可用于切换方向、切换对方语言、打开系统 Translation Languages 设置、查看帮助或退出翻译。
- `原文 >` 输入区不再支持冒号命令；除单个空格以外，任何非空输入都会按原文翻译。
- 不接 Google，不配置云 API Key，不需要实名。
- 主翻译能力来自 macOS 原生 Translation Service。

支持输入方式：

```text
直接输入原文 + 回车      立即翻译
空格 + 回车              打开设置菜单
Ctrl + C                 退出 trs
```

注意：`:help`、`:swap`、`:setup` 这类字符串现在也会被当作普通原文翻译；退出翻译、切换方向、切换语言等操作统一从设置菜单进入。

依赖：

```text
fzf
translate-cli
```

`fzf` 只在打开设置菜单或切换对方语言时使用；正常输入原文翻译不依赖 `fzf` 菜单。

`translate-cli` 是开源 Swift 命令行工具，本身调用 macOS 内置 Translation Service。当前脚本在缺失 `translate` 命令时，会提示补齐 `scriptingosx/translate-cli`；按回车跳过，输入任意字符后回车才执行安装流程。

重要前提：

- 当前 `scriptingosx/translate-cli` 要求 macOS 26.0 或更高版本。
- 使用前需要在系统设置里下载对应语言资源：`系统设置 → 通用 → 语言与地区 → Translation Languages…`。
- 英语已经拆成 `英语（美国）/ en-US` 和 `英语（英国）/ en-GB`，和系统设置里的下载项保持一致。
- 如果未下载对应语言资源，可能出现 `Unable to Translate` 或 `You have to download the Translation resources`。
- `trs` 会在进入原文输入前执行一次语言对检测；检测不通过时，先提示打开 Translation Languages 设置，下载完成并重新检测通过后，才进入 `原文 >` 输入。
- 支持哪些语言、翻译质量和是否可离线，最终以 Apple 系统翻译能力为准。

首次使用建议：

```text
1. 执行 trs。
2. 默认进入 英语（美国）→ 中文 的原文输入。
3. trs 会先检测 en-US → zh-Hans 是否可用。
4. 如果提示翻译资源未准备好，按回车打开 Translation Languages 设置。
5. 在系统设置里下载 英语（美国） 和 中文（普通话，简体）对应资源。
6. 下载完成后回到终端，按回车重新检测。
7. 检测通过后出现 原文 [英语（美国） → 中文] >，此时输入 I 并回车会立即翻译。
8. 需要切换语言、方向或退出翻译时，只输入一个空格再回车，打开设置菜单。
```

#### <span id="jobs-toc-heading-29" data-jobs-toc="v2">3.12 `gif`：终端 / 全屏录制并转为高质量 GIF / MP4 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
Scripts/【MacOS】gif.command/【MacOS】gif.command
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

安装后入口：

```text
~/.JobsMacEnv/Scripts/【MacOS】gif.command/【MacOS】gif.command
~/.local/bin/gif
```

用法：

```zsh
gif
gif --repair <输出目录、session.cast 或 session.mov>
```

核心行为：

- 启动后先出现一个极简入口：按回车直接跳过设置并开始录制；输入任意字符后回车才进入设置菜单。
- **默认永远是当前终端录制**：直接回车不会沿用上次的全屏模式，避免误录整个屏幕。
- 设置菜单最前面可以选择录制模式：`当前终端录制` 或 `全屏录制`。
- 已舍弃 App / 窗口录制：不做“录制具体某个 Mac App / 窗口”的分支。
- 当前终端录制基于 `asciinema + agg`；一个终端执行一次 `gif` 就生成一个录制结果，多终端分别执行即可录制多个。
- 全屏录制基于 macOS 自带 `screencapture` 和 `ffmpeg`；录制整个屏幕，然后转成 `session.mp4` 和 `session.gif`。
- 设置菜单内可以配置输出路径、GIF 品质和 MP4 输出。
- 路径支持手动输入和 Finder 拖入。
- 输入路径必须是已存在、可写的目录；无效路径会阻止继续，避免后续生成失败。
- 输出路径页面直接回车，会生成到系统桌面。
- 默认文件夹命名格式：`Gif@YYYY.MM.DD HH:MM:SS`。
- 品质配置页面直接回车，会沿用当前/历史品质配置。
- 所有路径选择、模式选择、品质配置、`gif` 的打印文字都发生在正式录制之前。
- 正式开始录制前会清屏，尽量避免把 `gif` 程序自己的内容录进去。
- 录制过程中按 `Ctrl-C` 结束录制，脚本会立即执行转码。
- 不再依赖关闭窗口、`Ctrl-D`、`Ctrl-G` 或后台收尾进程，流程更直接。
- 默认结束后再次清屏，只通过系统通知提示生成完成，避免终端残留内容影响下一段录制。

当前终端录制输出目录示例：

```text
~/Desktop/Gif@2026.05.12 07:37:23
├── session.cast
├── session.gif
├── session.mp4
└── README.md
```

全屏录制输出目录示例：

```text
~/Desktop/Gif@2026.05.12 07:37:23
├── session.mov
├── session.mp4
├── session.gif
└── README.md
```

依赖：

```text
当前终端录制：Homebrew / asciinema / agg / ffmpeg
全屏录制：macOS screencapture / Homebrew / ffmpeg
```

结束录制建议：

录制过程中直接按：

```text
Ctrl-C
```

终端模式下，`Ctrl-C` 会停止 asciinema 录制，随后执行 `session.cast` → `session.gif` → `session.mp4`。

全屏模式下，`Ctrl-C` 会停止 screencapture 录制，随后执行 `session.mov` → `session.mp4` → `session.gif`。

不建议输入 `exit`。你手动输入的字符本来就是录屏内容，必然有机会进入 GIF。

不再使用 `Ctrl-G` 作为结束键：你的终端环境已经把 `Ctrl-G` 分配给 Finder 拖入路径解析，继续复用会触发“最后一个参数不是有效路径”。

#### <span id="jobs-toc-heading-30" data-jobs-toc="v2">3.13 `simios`：Xcode iOS Simulator Runtime 下载 / 补齐 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

脚本位置：

```bash
Scripts/【MacOS】simios.command/【MacOS】simios.command
```

安装后入口：

```bash
~/.JobsMacEnv/Scripts/【MacOS】simios.command/【MacOS】simios.command
~/.local/bin/simios
```

终端使用：

```bash
simios
```

用途：Xcode 升级后，先确认完整 Xcode 存在，再检查 `xcode-select`、`DEVELOPER_DIR`、`xcodebuild` 能力、首次启动组件、license、磁盘空间、网络连通和已有 iOS Runtime，最后由你决定是否执行：

```bash
xcodebuild -downloadPlatform iOS -verbose
```

交互规则：普通更新 / 升级动作默认回车跳过，输入任意字符后回车才执行；会影响 `xcodebuild` 的必要支援项会单独提示原因。

#### <span id="jobs-toc-heading-31" data-jobs-toc="v2">3.14 `【MacOS】local.zsh/【MacOS】local.zsh`：Scripts 模块加载器 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

来源文件：

```text
zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh
```

这个文件不再堆业务函数，只负责按顺序加载 `Scripts/<脚本全名>/<脚本全名>`。真正的个人终端函数、项目命令和本机路径配置已经按功能拆到 `Scripts` 目录，每个脚本目录内都有对应 `README.md`。

重点命令包括：

| 命令 | 作用 |
|---|---|
| `save` | 重新 source 常见 shell 配置文件，例如 `.bash_profile`、`.bashrc`、`.zshrc`、`.profile` |
| `flutter` | 重载 Flutter 命令，优先使用当前项目的 FVM Flutter SDK |
| `fixfvm` | 重新安装全局 fvm，修复 Dart SDK 内核版本不匹配问题 |
| `check1` | 输出 Dart / FVM / Flutter 的路径和版本信息 |
| `rb` | 重新登录当前 shell，相当于刷新终端会话 |
| `a` | 打开 `~/.bash_profile` |
| `b` | 打开 `~/.zshrc` |
| `i` | 打开 iOS Simulator |
| `d` | 按显式路径、环境配置或当前工程上下文定位 Flutter 项目并进入 |
| `check` | 进入项目后检查 Java / FVM / Flutter doctor |
| `c` | 在项目里通过 jenv 锁定 JDK 17，并执行检查 |
| `apk` | 构建 Flutter Android APK |
| `ipa` | 构建 Flutter iOS IPA |
| `config` | 打开配置文件目录，优先使用 Xcode |
| `jcode` | 查找 VS Code 并打开指定目标 |
| `jdart` | 按当前项目的 FVM 配置选择并运行 Dart |
| `jgit` | 显式使用 Jobs 的 Git 中文路径显示与 HTTP／HTTPS 动态选路 |
| `jdf` | 在局域网临时共享指定目录 |
| `update` | 自动维护 Homebrew、FVM / Flutter、Node、Python、Ruby、CocoaPods 等模块，Dart Pub 缓存默认保留，前台可选修复 |
| `install` | 新系统环境配置入口 |
| `cor` | 颜色格式转换器，支持 HEX / RGB / RGBA / 0xAARRGGBB，带色块预览 |
| `shell` | fzf 选择当前电脑扫描到的 shell，并切换默认登录 shell |
| `decode` | URL Decode 交互式解码，并自动复制结果到剪贴板 |
| `ts` | 交互式时间戳转换；空回车会继续提示，Esc/Ctrl-C/Ctrl-D 退出；输出年、月、日、时、分、秒、周几、时区；可用 fzf 选择其他时区 |
| `trs` | macOS 原生翻译入口，默认其他语言 → 中文，可切换中文 → 对方语言 |
| `orc` / `ORC` | 图片／PDF 的本地 OCR；无参数可输入或拖入路径，支持全部大小写组合，依赖和模型首次按需准备 |
| `gif` | 终端 / 全屏录制并转为高质量 GIF / MP4，按回车默认录制当前终端，进入设置菜单可选择全屏录制 |
| `jrecord` | 依赖体检及条件式自愈，用 fzf 搜索并选择一个应用窗口录制，保存独立 MP4；默认无声音，不覆盖已有输出 |
| `jshot` | 交互输入浏览器地址或本地文件路径，空输入或格式无效时继续询问。可输入或拖入保存目录或新的 PNG 路径。保存后继续等待下一页，按 `Ctrl+C` 结束 |
| `simios` | Xcode 升级后检测并下载 / 补齐 iOS Simulator Runtime |
| `list` | 打开 fzf 功能菜单，集中展示可执行能力 |
| `tunnel` | 启动、查看或停止 [ngrok 内网穿透](./scripts/【MacOS】tunnel.command/README.md) |
| `m5c` | 输入或拖入两个文件路径，比较 MD5 并判断字节内容是否一致 |
| `jsplit` / `jmerge` | 手动输入或拖入目标，按上限拆分 / 按卷号合并；空输入、无效目标或没有可处理文件时持续重问 |
| `flat` | URL 编码去乱码 / 解码，并自动复制结果到剪贴板 |

`d`、`check`、`c` 的项目目录按“显式路径参数 → 已有 `JOBS_FLUTTER_PROJECT_DIR` 配置 → 从当前目录向上找到的最近 `pubspec.yaml`”解析。均未命中时显示检查位置并停止；不再预设某台电脑的项目。相对路径基于调用时的当前目录，也支持 `~` / `~/`；目录规范化后使用，路径文本不会再次作为 Shell 代码执行。

需要固定个人默认值时，在加载 Flutter 模块前设置；不设置项目变量即可使用当前工程发现：

```zsh
# 可选：按自己的目录设置，不需要修改库源码。
export JOBS_FLUTTER_PROJECT_DIR="$HOME/开发项目/我的Flutter工程"
# 未配置时已按当前用户主目录生成此默认值。
export JOBS_DART_CLI_COMPLETION_FILE="$HOME/.dart-cli-completion/zsh-config.zsh"
```

显式参数或环境配置的目录失效时直接报错，不回退到其它项目。`apk`、`ipa` 保留当前工程检查和交互选择目录的流程，路径按字面值解析；`q` 或输入结束取消，不执行路径中的命令表达式。

## <span id="jobs-toc-heading-32" data-jobs-toc="v2">八、更新配置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

修改项目里的配置后，重新执行：

```bash
./【MacOS】install.command/【MacOS】install.command
```

脚本会把配置同步到：

```text
~/.JobsMacEnv
```

如果文件内容没有变化，会自动跳过重复写入。

## <span id="jobs-toc-heading-33" data-jobs-toc="v2">九、注意事项 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 本项目主要面向 MacOS + zsh。
- 按 `JAVA_VERSION` 自动安装 JDK 依赖 [**Homebrew**](https://brew.sh/)。
- 替换 `~/.zshrc` 前会自动备份，但仍建议先确认当前配置没有重要未迁移内容。
- `env.zsh` 和 `aliases.zsh` 是生成文件，不建议直接长期手改。
- `zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh` 是 Scripts 模块加载器；项目目录由显式参数、环境配置或当前工程发现，不需要修改 `Scripts/_lib/【MacOS】jobs_flutter_lib.zsh/【MacOS】jobs_flutter_lib.zsh` 中的机器路径；`flutter` 函数由 `Scripts/【MacOS】flutter_project.command/【MacOS】flutter_project.command` 加载。
- `USE_FVM=true` 时，`env.zsh` 在交互式 Shell 中加载 `flutter` 和 `jdart`，按当前项目 `.fvmrc` 解析 SDK。项目外使用 PATH 中健康的对应 SDK，`FLUTTER_CANDIDATES` 提供候选路径。直接输入 `dart` 使用 PATH 中的原生 Dart。
- `trs` 依赖 macOS 原生翻译能力；系统版本、语言资源和语言对支持情况会直接影响可用性。
- 如果安装后没有立即生效，执行 `source ~/.zshrc`，或者重新打开终端。

## <span id="jobs-toc-heading-34" data-jobs-toc="v2">10、推荐维护方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
公共、可复用配置     -> sync_env.txt / zsh/*.zsh
个人函数加载器       -> zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh -> Scripts/<脚本全名>/<脚本全名>
list 功能菜单入口      -> Scripts/【MacOS】list.command/【MacOS】list.command / ~/.local/bin/list
pods 本地 Pod 自检入口 -> Scripts/【MacOS】pods.command/【MacOS】pods.command / ~/.local/bin/pods
trs 终端翻译入口      -> Scripts/【MacOS】trs.command/【MacOS】trs.command / ~/.local/bin/trs
gif 终端 / 全屏录制入口 -> Scripts/【MacOS】gif.command/【MacOS】gif.command / ~/.local/bin/gif
jrecord 窗口录屏入口 -> Scripts/【MacOS】jrecord.command/【MacOS】jrecord.command / ~/.local/bin/jrecord（完整包转发）
jshot 网页整页截图入口 -> Scripts/【MacOS】jshot.command/【MacOS】jshot.command / ~/.local/bin/jshot
simios iOS 模拟器补齐入口 -> Scripts/【MacOS】simios.command/【MacOS】simios.command / ~/.local/bin/simios
m5c MD5 文件比较入口 -> Scripts/【MacOS】m5c.command/【MacOS】m5c.command / ~/.local/bin/m5c
jsplit 文件拆分入口 -> Scripts/【MacOS】split.command/【MacOS】split.command / ~/.local/bin/jsplit
jmerge 分卷合并入口 -> Scripts/【MacOS】merge.command/【MacOS】merge.command / ~/.local/bin/jmerge
flat URL 编码去乱码入口 -> Scripts/【MacOS】flat.command/【MacOS】flat.command / ~/.local/bin/flat
dq App 打开修复入口 -> Scripts/【MacOS】dq.command/【MacOS】dq.command / ~/.local/bin/dq
jdf 局域网目录共享入口 -> Scripts/【MacOS】jdf.command/【MacOS】jdf.command / ~/.local/bin/jdf
tunnel 内网穿透入口   -> Scripts/【MacOS】tunnel.command/【MacOS】tunnel.command / ~/.local/bin/tunnel
clr Chrome 下载记录清理入口 -> Scripts/【MacOS】clr.command/【MacOS】clr.command / ~/.local/bin/clr
终端默认行为         -> zsh/custom/【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh
Git 路径显示修正     -> zsh/custom/【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh
路径拖入解析         -> zsh/custom/【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh
系统入口             -> ~/.zshrc 只保留加载入口
实际运行目录         -> ~/.JobsMacEnv
```

**核心原则：**

```text
系统入口要轻，环境逻辑要拆；个人终端函数统一放一处，生成文件不要手改。
```

## 十一、<span id="repository-layout">当前源码目录结构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
【MacOS】🌍JobsMacEnvVarConfigs/
├── README.md / icon.png / assets/
├── sync_env.txt                            # 环境变量与挂载声明
├── Sys/                                    # bash / zsh 启动文件模板
├── 【MacOS】install.command/
│   ├── 【MacOS】install.command                     # 把本仓配置部署到用户环境
│   └── README.md
├── scripts/                                # 源码中的功能脚本包
│   ├── <功能名>.command/                    # 同名脚本与独立 README
│   ├── 【MacOS】entrypoints.command/                # source：注册短命令与分派
│   ├── 【MacOS】flutter_project.command/            # source：Flutter / FVM 路由
│   ├── 【MacOS】runtime_init.command/               # source：运行时初始化
│   ├── _lib/                               # session / path / Flutter 函数库与 Git 网络策略
│   │   └── jobs_git_network_strategy/      # Git 动态网络入口、隔离回归和使用说明
│   ├── 【MacOS】update.command/Tests/               # CocoaPods 网络选择隔离回归
│   └── 【MacOS】repair_gem_extensions.command/Tests/ # Gem 修复集成隔离回归
└── zsh/                                    # source 配置，不作为独立程序执行
    ├── 【MacOS】bootstrap.zsh/【MacOS】bootstrap.zsh / aliases.zsh / 【MacOS】env_methods.zsh/【MacOS】env_methods.zsh / 【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh
    └── custom/                             # 本地设置、Git、拖入路径与 Shell 行为
```

这里展示当前检出源码：目录名为小写 `scripts/`；前文安装树中的大写 `Scripts/` 是用户环境中的部署目录。功能包和逐项入口见 [scripts/README.md](./scripts/README.md)，启动文件模板见 [Sys/README.md](./Sys/README.md)，配置加载顺序见 [zsh/README.md](./zsh/README.md)，私有函数边界见 [_lib/README.md](./scripts/_lib/README.md)。这些配置及 source 模块由安装和启动流程载入。下章概述本仓实际入口与隔离回归脚本。

## 十二、<span id="repository-script-flows">本仓脚本流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### <span id="jobs-toc-heading-37" data-jobs-toc="v2">[【MacOS】install.command](./【MacOS】install.command/【MacOS】install.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 通过纯 Shell 原生脚本，把仓库 `scripts/` 下的脚本包、终端配置和环境声明部署到当前用户。

* 阅读自述的「一、同步位置」和「二、流程」并确认，定位配置源目录，校验 `sync_env.txt` 和 `Sys/.zshrc`。
* 解析环境声明后进行「Homebrew健康体检」，再实际验证 [**fzf**](https://formulae.brew.sh/formula/fzf) 的筛选能力。直接回车跳过 Homebrew 全局更新时，复用健康的 fzf。仅在 fzf 缺失或无法使用时安装或修复，复检通过后继续。
* 检查 `JAVA_VERSION` 指定的 JDK 主版本，默认 17。缺失时可跳过，选择安装后须复检通过。依赖准备完成后再同步 `~/.JobsMacEnv` 与 `~/.local/bin`。
* 同步环境核心及 zsh 配置，将完整脚本包部署到 `~/.JobsMacEnv/Scripts/`，将快捷命令安装到 `~/.local/bin/`，清理约定的旧运行目录。功能脚本可直接运行，也可通过 `list` 查询后运行。
* 按提示决定是否替换用户启动配置，并输出重载方式。
  * 输入大写 `YES` 先备份再替换，直接回车立即替换，输入其它内容跳过。已有终端可手动重新加载配置。

### <span id="jobs-toc-heading-38" data-jobs-toc="v2">[【MacOS】install.command](./scripts/【MacOS】install.command/【MacOS】install.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 通过菜单安装所选开发工具和 Jobs 工作环境依赖。

* 阅读说明，检查 Homebrew 和菜单所需依赖，展示可选择的安装项目。
* 选择基础工具、软件、语言工具链、Jobs 仓库或下载页面，确认本次处理清单。
* 逐项检查并执行所选安装任务。
  * 缺失项安装；已有项是否升级按统一确认结果处理；未选择的项目不执行。
* 汇总成功、跳过和失败项目，并给出日志位置。

### <span id="jobs-toc-heading-39" data-jobs-toc="v2">[【MacOS】update.command](./scripts/【MacOS】update.command/【MacOS】update.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 按需更新已使用的开发工具链，并汇总每项维护结果。

**桌面入口：** 在 [Finder 扩展管理面板](../../OS@Extension/MacOS@Extension/README.md) 勾选“更新开发环境（update）”安装／更新后，系统桌面空白右键可打开独立 Terminal，无参数执行同源随包脚本。与终端直接输入 `update` 一样默认低打扰，不再使用 `-t`，绿色自述后按回车开始，非空输入重问，缺少交互标准输入时停止，逐项和收尾不另行等待；不依赖本仓或终端 alias。这里的终端环境管理面板只部署短命令，右键入口由独立 `JobsEnvironmentUpdater` 工程管理，源码、依赖变更须另同步菜单包并更新安装。

* 显示说明并检查可用工具，按顺序自动维护系统工具、Homebrew、语言环境和依赖，必要依赖自动准备。
  * 终端启动时复用或集中获取一次管理员授权并在本轮保活，后续使用 `sudo -n`；后台须已有授权，受限命令明确报告未完成。参数仅保留帮助，`-t` / `--trust` / `--unattended` 不再接受。
* 执行维护并记录结果，已知确认点自动回答，普通子命令以输入结束运行，不自动打开手动下载页面。
  * CocoaPods 源按实际连通性选用并刷新对应缓存；发现 Ruby 原生扩展缺失时调用修复入口并保留备份。
  * Flutter 仅升级已配置的独立全局 SDK，沿用当前频道获取最新版本；没有则跳过且不安装，项目 FVM SDK 与绑定保持不变。
  * 已有 Android SDK 通过 Google 稳定频道查找并安装最高正式平台和 Build Tools。安装后复检，保留已有版本和项目绑定。
  * FVM／Flutter 更新前，直接回车保留 Dart Pub 缓存并继续，输入任意字符后回车先修复缓存再更新。后台沿用缓存。修复可能重新下载包，每 20 秒报告已用时间。
* 继续后续独立项目，最后直接汇总成功、跳过、失败与日志，不等待收尾重试输入；未完成时返回非零，处理阻塞后重新执行 `update`。

### <span id="jobs-toc-heading-40" data-jobs-toc="v2">[【MacOS】install_jdk17.command](./scripts/【MacOS】install_jdk17.command/【MacOS】install_jdk17.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 准备可被系统识别的 JDK 17。

* 阅读说明并确认，检查或准备 Homebrew。
* 检测已有 JDK 17。
  * 已有健康版本直接复用；否则按候选方案安装并逐次复检。
* 补齐系统识别所需的注册，再输出 Java 路径和版本。
  * 使用需要注册的 OpenJDK 方案时，会提示通过管理员权限建立系统 Java 目录链接。

### <span id="jobs-toc-heading-41" data-jobs-toc="v2">[【MacOS】list.command](./scripts/【MacOS】list.command/【MacOS】list.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 把 JobsMacEnv 短命令集中为可搜索、可执行的功能菜单。

* 阅读自述并确认，定位本仓脚本或用户运行目录。
* 优先使用能实际筛选的 fzf；缺失或损坏时检查 Homebrew，并按提示决定是否修复菜单依赖。
  * `--plain` / `-p` 直接显示文字清单；依赖不可用或跳过安装时也回退为清单。
* 在菜单中搜索并选择功能，转交对应脚本、格式转换或函数执行。
* 功能结束后回车返回菜单；按 Esc 或选择退出结束，并显示日志路径。

### <span id="jobs-toc-heading-42" data-jobs-toc="v2">[【MacOS】tunnel.command](./scripts/【MacOS】tunnel.command/【MacOS】tunnel.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 把指定本地目录、HTTP(S) 地址或端口映射到临时公网 HTTPS 地址。

- 从 `list` 选“内网穿透”，或运行 `tunnel` 后选择开始共享、查看状态或结束指定编号。
- 开始时指定目标和编号。已在 [**ngrok**](https://ngrok.com/docs/gateway/domains) 配置可用域名时，输入域名后缀即可组合出 `1.example.com` 一类数字短址。留空使用账户分配的域名。
- 关闭终端时选择结束共享或保留后台。保留后可重新打开 `tunnel` 停止共享，关机或重启后需要手动开启。

### <span id="jobs-toc-heading-43" data-jobs-toc="v2">[【MacOS】a.command](./scripts/【MacOS】a.command/【MacOS】a.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 打开当前用户的 bash_profile 配置文件。

* 阅读自述并确认，载入公共会话函数。
* 定位 `~/.bash_profile`，交给系统默认关联应用打开。
* 查看终端返回结果；文件内容由用户在编辑器中修改。

### <span id="jobs-toc-heading-44" data-jobs-toc="v2">[【MacOS】b.command](./scripts/【MacOS】b.command/【MacOS】b.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 打开当前用户的 zshrc 配置文件。

* 阅读自述并确认，载入公共会话函数。
* 定位 `~/.zshrc`，交给系统默认关联应用打开。
* 查看终端返回结果；保存后可通过 `save` 重载配置。

### <span id="jobs-toc-heading-45" data-jobs-toc="v2">[【MacOS】i.command](./scripts/【MacOS】i.command/【MacOS】i.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 打开已安装 Xcode 对应的 iOS Simulator 应用。

* 阅读自述并确认，载入公共会话函数。
* 按 `DEVELOPER_DIR`、当前 `xcode-select` 和常见安装目录定位应用；Xcode 27 打开 Device Hub，旧版打开 Simulator。
* 按完整应用路径启动并记录错误；显式开发目录无效时停止，需要下载运行时则使用 `simios` 入口。

### <span id="jobs-toc-heading-46" data-jobs-toc="v2">[【MacOS】rb.command](./scripts/【MacOS】rb.command/【MacOS】rb.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 重新启动登录 Shell，重新载入启动配置。

* 阅读自述并确认，载入公共会话函数。
* 取得当前 `SHELL`，以登录模式替换当前执行进程。
* 通过已注册的终端函数调用时作用于当前终端；独立运行文件时作用于脚本进程。

### <span id="jobs-toc-heading-47" data-jobs-toc="v2">[【MacOS】save.command](./scripts/【MacOS】save.command/【MacOS】save.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 重新载入常见 bash 和 zsh 用户配置。

* 阅读自述并确认，载入公共会话函数。
* 依次 source `.bash_profile`、`.bashrc`、`.zshrc` 和 `.profile`。
  * 不存在的文件给出提示并跳过。
* 通过已注册的终端函数调用时更新当前会话；独立运行文件只更新脚本进程。

### <span id="jobs-toc-heading-48" data-jobs-toc="v2">[【MacOS】x.command](./scripts/【MacOS】x.command/【MacOS】x.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 给指定文件增加执行权限并立即运行。

* 阅读自述并确认，接收输入或拖入的路径，处理 `~` 和转义空格。
* 核验目标为可执行处理的文件。
  * 路径不存在或为目录时停止，不继续执行。
* 对目标执行 `chmod +x`，随后立即调用该文件并返回执行结果。

### <span id="jobs-toc-heading-49" data-jobs-toc="v2">[【MacOS】zz.command](./scripts/【MacOS】zz.command/【MacOS】zz.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 解析拖入路径并切换到真实目录。

* 阅读自述并确认，接收路径并处理 `~`、转义空格。
* 解析 Finder 替身和符号链接，校验真实目标。
* 切换目录并输出当前位置。
  * 目标为文件时进入其父目录；通过已注册函数调用才会改变当前终端目录。

### <span id="jobs-toc-heading-50" data-jobs-toc="v2">[【MacOS】shell.command](./scripts/【MacOS】shell.command/【MacOS】shell.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 从本机可用 Shell 中选择并设置默认登录 Shell。

* 阅读自述并确认，扫描可用 Shell。
* 通过菜单选择目标并校验其可用性。
  * 取消选择则结束；菜单依赖不可用时使用文本选择。
* 调用 `chsh` 修改当前用户的默认登录 Shell，按系统要求完成验证并查看结果。

### <span id="jobs-toc-heading-51" data-jobs-toc="v2">[【MacOS】d.command](./scripts/【MacOS】d.command/【MacOS】d.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 进入选择的 Flutter 项目目录。

* 阅读自述并确认，载入 Flutter 项目路径函数。
* 识别当前或提示选择有效 Flutter 项目，确认目标目录。
* 切换并输出路径；通过已注册函数调用时改变当前终端目录。

### <span id="jobs-toc-heading-52" data-jobs-toc="v2">[【MacOS】check1.command](./scripts/【MacOS】check1.command/【MacOS】check1.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 显示 Dart、FVM 和 Flutter 的命令路径与版本。

* 阅读自述并确认，载入 Flutter 环境函数。
* 逐项查询 Dart、FVM 与 Flutter 的可用路径和版本。
* 区分 Flutter 函数入口和外部命令，打印诊断结果供排查。

### <span id="jobs-toc-heading-53" data-jobs-toc="v2">[【MacOS】check.command](./scripts/【MacOS】check.command/【MacOS】check.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 将所选项目切到指定 FVM 版本，并运行 Flutter Doctor。

* 阅读自述并确认，定位有效 Flutter 项目。
* 打印 Java、`JAVA_HOME` 等环境信息。
* 执行 `fvm use 3.24.5 --force`，会修改项目的 Flutter 版本配置。
* 运行 Flutter Doctor 详细检查并输出结果。

### <span id="jobs-toc-heading-54" data-jobs-toc="v2">[【MacOS】c.command](./scripts/【MacOS】c.command/【MacOS】c.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 为所选 Flutter 项目修复 jenv / JDK 17 选择，再执行环境检查。

* 阅读自述并确认，定位 Flutter 项目并检查 jenv。
* 处理失效 shim，初始化 jenv export 插件，查找并登记可用 JDK 17。
* 为项目及当前执行会话选择 JDK 17，打印 Java 信息。
* 继续调用 `check` 流程，会把项目 FVM 版本切为 `3.24.5` 并运行 Doctor。

### <span id="jobs-toc-heading-55" data-jobs-toc="v2">[【MacOS】fixfvm.command](./scripts/【MacOS】fixfvm.command/【MacOS】fixfvm.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 清理损坏的 Dart 全局 FVM 安装并重新激活。

* 阅读自述并确认，检查当前 Dart / FVM 环境。
* 尝试停用全局 FVM，清除对应可执行入口和全局包缓存。
* 通过当前 Dart 重新激活 FVM，刷新命令缓存并输出结果。

### <span id="jobs-toc-heading-56" data-jobs-toc="v2">[【MacOS】buildCheck.command](./scripts/【MacOS】buildCheck.command/【MacOS】buildCheck.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 按选择执行 Flutter 构建前的清理、依赖获取和 Doctor 检查。

* 阅读自述并确认，定位当前或选定的 Flutter 项目，选择 FVM 或系统 Flutter。
* 决定本次是否执行 clean、pub get 和 doctor。
  * 交互提示直接回车执行、输入内容跳过；`-y` 自动执行，`--no-clean` / `--no-get` / `--no-doctor` 可关闭对应项。
* 依次处理所选检查并报告状态。
  * 锁文件比 `pubspec.yaml` 新时可跳过依赖获取；显式强制选项会重新获取。

### <span id="jobs-toc-heading-57" data-jobs-toc="v2">[【MacOS】apk.command](./scripts/【MacOS】apk.command/【MacOS】apk.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 完成构建前检查后生成 Flutter Android release APK。

* 阅读自述并确认，定位 Flutter 项目并执行 `buildCheck -y`。
* 检查 FVM / Flutter 版本与 JDK 17，准备 Android 构建环境。
* 处理项目内可选插件依赖。
  * 存在 `plugins/htprotect` 时在该目录获取依赖，否则跳过。
* 执行 release APK 构建，成功后打开 `build/app/outputs` 查看产物。

### <span id="jobs-toc-heading-58" data-jobs-toc="v2">[【MacOS】ipa.command](./scripts/【MacOS】ipa.command/【MacOS】ipa.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 完成构建前检查后生成 Flutter iOS release IPA。

* 阅读自述并确认，先执行 `buildCheck -y`。
* 确认后续使用的 Flutter 项目路径并进入项目。
* 执行 release IPA 构建，成功后打开 `build/ios/ipa` 查看产物。

### <span id="jobs-toc-heading-59" data-jobs-toc="v2">[【MacOS】config.command](./scripts/【MacOS】config.command/【MacOS】config.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 使用编辑器打开指定用户配置文件。

* 阅读自述并确认，读取配置名或路径参数。
* 解析目标文件并检查是否存在。
  * 无参数使用 `~/.zshrc`；相对路径放在用户目录下，绝对路径保持原值。
* 优先使用已安装 Xcode 打开，未安装则使用 TextEdit；修改由用户保存。

### <span id="jobs-toc-heading-60" data-jobs-toc="v2">[【MacOS】jcode.command](./scripts/【MacOS】jcode.command/【MacOS】jcode.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 发现本机 Visual Studio Code 命令并转交参数。

* 阅读自述并确认，接收目录、文件及命令选项。
* 从标准应用位置、Insiders、符号链接和 Spotlight 结果中查找可用 CLI。
* 把原参数交给找到的命令执行。
  * 找不到可用命令时返回 `127` 并提示，不自动安装编辑器。

### <span id="jobs-toc-heading-61" data-jobs-toc="v2">[【MacOS】codemap.command](./scripts/【MacOS】codemap.command/【MacOS】codemap.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 为当前目录或指定多个目录建立并校验 CodeGraph 代码地图。

* 阅读自述并确认，接收当前目录或多个输入 / 拖入路径。
* 核对目录边界及 `.codegraph` 状态，拒绝系统根目录、用户根目录和不安全链接目标。
* 寻找已有健康 CodeGraph 命令，为每个目录创建或更新索引。
  * 未安装时停止并提示，不隐式安装；单个目录失败会记录后继续其它目标。
* 校验索引状态并汇总每个目录结果；存在失败时返回失败状态。

### <span id="jobs-toc-heading-62" data-jobs-toc="v2">[【MacOS】clean.command](./scripts/【MacOS】clean.command/【MacOS】clean.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 按需清理开发资料、模拟器缓存和日志，再独立确认清理终端历史、会话缓存与用户缓存。

* 阅读自述并确认本次清理范围。
* 清除终端历史和会话数据，处理失效开发 App 的启动登记及对应失效产物。
* 检查当前用户 iOS 模拟器的目录和定义，残留数据备份校验后按 UUID 注销失效登记；保留正常设备、真机与共享 Runtime。
* 按需选择已关机 Android 模拟器的默认 AVD 缓存镜像，或已关机鸿蒙模拟器的 DevEco 日志，核对具体路径后确认执行。
* 清理用户 `Library/Caches`，并处理 Homebrew 清理。
  * 缓存路径按脚本边界检查；没有 Homebrew 时跳过 `brew cleanup`。
* 恢复历史记录设置，清空终端可见内容和滚动区，输出清理结果。

### <span id="jobs-toc-heading-63" data-jobs-toc="v2">[【MacOS】clr.command](./scripts/【MacOS】clr.command/【MacOS】clr.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 清空 Chrome 下载记录，保留真实下载文件。

* 阅读说明并解析模式，检查本地通信所需运行环境。
* 准备 Chrome 下载历史扩展。
  * 首次使用可运行 `--install-extension` 生成扩展并打开加载页面；`--reveal-extension` 查看扩展目录。
* 确认后通过扩展清理记录。
  * `--open-only` 只打开页面；`--legacy-ui` 使用界面回退；扩展 ID 可自动发现或通过 `--extension-id` 指定。
* 显示清理结果，实际下载文件保留。

### <span id="jobs-toc-heading-64" data-jobs-toc="v2">[【MacOS】dq.command](./scripts/【MacOS】dq.command/【MacOS】dq.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 清理所选文件或 App 的 macOS quarantine 隔离标记。

* 阅读说明，接收参数或循环拖入路径并校验目标。
* 检查目标的 `com.apple.quarantine` 属性。
* 仅对所选目标递归移除隔离属性。
  * `--dry-run` 只预览；`--open` 在处理后尝试打开目标。
* 汇总处理结果，不修改系统全局 Gatekeeper 设置。

### <span id="jobs-toc-heading-65" data-jobs-toc="v2">[【MacOS】jdf.command](./scripts/【MacOS】jdf.command/【MacOS】jdf.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 用 dufs 与 Caddy 临时共享所选本地目录。

* 阅读说明，选择共享目录、端口和访问方式，检查服务依赖。
* 生成本次共享配置。
  * 默认只读；`--rw` 开启写入，认证参数控制访问；短域名和 hosts 配置按选择处理。
* 启动文件服务与反向代理，显示局域网访问地址。
* 结束共享并清理本次受管进程和临时配置。
  * 指定保留配置选项时按该模式保留。

### <span id="jobs-toc-heading-66" data-jobs-toc="v2">[【MacOS】download.command](./scripts/【MacOS】download.command/【MacOS】download.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 从网页或媒体直链下载，单个直接保存，多个按页归档。

* 阅读说明，取得网页或媒体 URL、输出参数和后端选择。普通页面会检查播放器和动态请求。
* 检查所需工具，默认使用 yt-dlp，可按参数读取浏览器 Cookies。
* 执行下载并记录结果。
  * 单一网址普通失败时可按配置回退 cobalt。手动登录、提示登录、已分组或取消时不自动回退。
* 输出保存位置或失败原因。单网址交互下载可直接粘贴下一条网址，空白或无效时重新询问，按 `Ctrl+C` 退出。

### <span id="jobs-toc-heading-67" data-jobs-toc="v2">[download.cmd](./scripts/【MacOS】download.command/【WindowsOS】download.ps1/download.cmd)</span><!-- jobs-toc:heading-end -->

> **目的：** 通过 [Windows PowerShell 脚本](./scripts/【MacOS】download.command/【WindowsOS】download.ps1/【WindowsOS】download.ps1)在 Windows 下载网页视频。

* 双击或传入网址，回车确认后检查本机 yt-dlp，缺少必要工具时用 WinGet 补齐。
* 默认不读取日常浏览器 Cookie，`--current-tab` 和 `--browser-login` 均复用原标签页。扫描和归档规则见 [Windows 说明](./scripts/【MacOS】download.command/【WindowsOS】download.ps1/README.md)。
* 下载结束后清理本轮暂存。单网址交互下载可继续粘贴下一条网址，空白或无效时重新询问。`Ctrl+C` 停止并保留已完成项目。

### <span id="jobs-toc-heading-68" data-jobs-toc="v2">[【MacOS】to.command](./scripts/【MacOS】to.command/【MacOS】to.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 用 FFmpeg 将所选媒体转换为指定格式。

* 阅读说明，从命令参数、格式别名或交互输入确定目标格式和来源文件。
* 检查转换依赖与输入文件，同格式项目按规则跳过。
* 逐项选择输出名并在源目录转换。
  * 回车保留原文件名；目标重名时增加后缀，避免覆盖已有文件。
* 输出每项转换结果与产物路径。

### <span id="jobs-toc-heading-69" data-jobs-toc="v2">[【MacOS】gif.command](./scripts/【MacOS】gif.command/【MacOS】gif.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 录制终端或全屏，并导出 GIF / MP4。

* 阅读说明，检查 asciinema、agg、FFmpeg 等所选模式需要的依赖。
* 选择录制方式和输出设置。
  * 默认回车进入终端录制，非空输入进入设置；`--repair` 对已有录制重新生成产物。
* 开始终端或屏幕录制，按提示用 `Ctrl+C` 结束。
* 转换并保存 GIF / MP4，输出录制文件和产物位置。

### <span id="jobs-toc-heading-70" data-jobs-toc="v2">[【MacOS】jrecord.command](./scripts/【MacOS】jrecord.command/【MacOS】jrecord.command)</span><!-- jobs-toc:heading-end -->

> 运行 `jrecord`，从终端选择一个正在打开的应用窗口录制。

- 阅读内置自述，检查 [**MacOS**](https://www.apple.com/macos/)、[**Swift**](https://www.swift.org/)、系统 SDK、原生内核及所需的 [**fzf**](https://formulae.brew.sh/formula/fzf)；仅修复当前执行路径实际缺失或损坏的依赖，复检通过才继续。
- 默认用 fzf 列出全部应用（含浏览器）的可录窗口，可按应用名或窗口标题搜索。`--browsers` 可仅列出浏览器。窗口、配置和执行确认均支持返回或取消。开始前复核窗口 ID、进程及应用身份，目标失效即停止。
- 保存地址确认后显示可鼠标穿透、不抢焦点的 5 秒倒计时；提示层移除后才开始采集，倒计时不进入最终视频。
- 默认无声音，按需选择系统音频；保存独立 MP4，已有输出不覆盖。按 Ctrl+C 停止并封装当前录制，失败如实保留诊断。
- `--doctor` 只体检，`--prepare` 只准备环境；`--list`、`--window-id` 及录制参数见[功能说明](./scripts/【MacOS】jrecord.command/README.md)。环境同步只复制完整包和注册转发入口，不执行依赖安装、编译或录屏。

### <span id="jobs-toc-heading-71" data-jobs-toc="v2">[【MacOS】m5c.command](./scripts/【MacOS】m5c.command/【MacOS】m5c.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 比较两个文件的 MD5 摘要，辅助检查内容是否相同。

* 阅读说明，依次输入或拖入两个文件。
* 处理路径并确认两个目标都可读，选择本机可用 MD5 工具。
* 计算并展示摘要，报告相同或不同；不改写原文件。

### <span id="jobs-toc-heading-72" data-jobs-toc="v2">[【MacOS】split.command](./scripts/【MacOS】split.command/【MacOS】split.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 通过 `jsplit` 把文件拆成可由 `jmerge` 还原的分卷。

- 阅读自述并确认，每次手动输入或拖入文件 / 目录；目录只处理第一层，空输入、无效路径或没有可拆文件时持续询问。
- 选择 50 MiB、100 MiB、1900 MiB 或自定义上限，并明确勾选文件；最终执行菜单默认取消，`←` 返回上一选择层。
- 在独占临时目录均摊生成 `原文件名@序号of总数`，核对大小与 SHA-256 后发布；已有分卷目录不覆盖。
- 默认保留源文件，仅精确输入 `YES` 后删除；失败或中断保留源文件与待排查结果。

### <span id="jobs-toc-heading-73" data-jobs-toc="v2">[【MacOS】merge.command](./scripts/【MacOS】merge.command/【MacOS】merge.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 通过 `jmerge` 校验完整分卷组并按数字卷号还原文件。

- 阅读自述并确认，每次手动输入或拖入目录；扫描本层及一级子目录，没有至少一组完整的两卷以上分卷时持续询问。
- 检查卷号、声明总数、重复与缺卷，明确勾选待合并组；最终执行菜单默认取消，可用 `←` 返回重新选择。
- 按数字卷号写入候选文件，核对大小、SHA-256 及分卷状态后发布；已有完整文件不覆盖。
- 默认保留分卷，仅精确输入 `YES` 才删除本组合并过的分卷；不递归删除目录。

### <span id="jobs-toc-heading-74" data-jobs-toc="v2">[【MacOS】flat.command](./scripts/【MacOS】flat.command/【MacOS】flat.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 解码 URL 百分号编码，并复制解码结果。

* 阅读说明并检查 Python，接收参数或交互输入。
* 对文本执行 URL 解码。
  * 使用 `--plus` 时额外把加号当作空格。
* 显示结果并复制到剪贴板；交互模式可继续输入或退出。

### <span id="jobs-toc-heading-75" data-jobs-toc="v2">[【MacOS】decode.command](./scripts/【MacOS】decode.command/【MacOS】decode.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 交互式解码 URL 编码文本并复制结果。

* 阅读说明并检查 Python，进入文本输入循环。
* 对本次输入执行 URL Decode 并显示结果。
* 处理剪贴板和下一次输入。
  * 解码结果非空时自动复制；输入 `q` 结束。

### <span id="jobs-toc-heading-76" data-jobs-toc="v2">[【MacOS】cor.command](./scripts/【MacOS】cor.command/【MacOS】cor.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 把输入颜色转换为常用 HEX、RGB 和 RGBA 表达。

* 阅读说明，从参数或交互输入取得颜色。
* 校验简写 / 完整 HEX、RGB、RGBA 或 `0xAARRGGBB` 格式并解析通道。
* 输出各格式结果和终端色块。
  * 终端按能力使用真彩色或 256 色；非法输入给出提示，交互模式可继续或退出。

### <span id="jobs-toc-heading-77" data-jobs-toc="v2">[【MacOS】ts.command](./scripts/【MacOS】ts.command/【MacOS】ts.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 把不同精度的 Unix 时间戳转换为可读日期时间。

* 阅读说明并检查 Python，输入秒、毫秒、微秒或纳秒时间戳。
* 选择显示时区。
  * 默认使用系统时区，也可通过可用的菜单选择其它时区。
* 输出完整时间、星期和时区偏移；按 Esc 结束。

### <span id="jobs-toc-heading-78" data-jobs-toc="v2">[【MacOS】trs.command](./scripts/【MacOS】trs.command/【MacOS】trs.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 通过 macOS 原生翻译能力交互翻译文本。

* 阅读说明，检查系统版本及 translate-cli、fzf 等所需依赖。
* 输入待译文本，或进入设置选择语言和方向。
  * 单个空格进入设置；中文保持为固定的一侧。
* 调用系统翻译并展示结果，可继续输入或退出。

### <span id="jobs-toc-heading-79" data-jobs-toc="v2">[【MacOS】tts.command](./scripts/【MacOS】tts.command/【MacOS】tts.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 选择本地语音引擎，将输入文本生成为可播放语音。

* 阅读说明，通过菜单或文本选择 MOSS-TTS-Nano、VoxCPM2 或 Supertonic。
* 准备所选引擎的 Python 环境、模型和本地服务。
  * 首次使用可能下载依赖与模型，按该引擎的设置选择声音或参考音频。
* 接收参数或交互文本，合成并播放语音。
  * Supertonic 的中文输入按脚本策略使用 macOS `say` 回退。
* 显示生成和播放结果，可继续输入或结束。

### <span id="jobs-toc-heading-80" data-jobs-toc="v2">[【MacOS】orc.command](./scripts/【MacOS】orc.command/【MacOS】orc.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 在终端使用 Indra OCR 识别图片／PDF，工具和模型就绪后支持离线处理。

- 执行 `orc`、`ORC` 或其它大小写组合，阅读内置说明并确认；无参数时输入或拖入待识别路径。
- 首次识别按需准备独立虚拟环境并安装 `indra-ocr`；`--install` 只准备工具，不预下载模型。
  - 首次识别会获取缺失模型；预先完成依赖与模型准备后，可用 `--offline` 禁止联网获取。
- 将文件及原生 CLI 选项传给 Indra OCR，识别内容写到标准输出，提示与日志写到标准错误。
- 保留第三方 CLI 的实际退出码；安装条件、输出格式、模型目录与离线限制见 [完整说明](./scripts/【MacOS】orc.command/README.md)。

### <span id="jobs-toc-heading-81" data-jobs-toc="v2">[【MacOS】simios.command](./scripts/【MacOS】simios.command/【MacOS】simios.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 检查 Xcode 环境并下载或补齐 iOS Simulator Runtime。

* 阅读说明，选择完整 Xcode，检查开发者目录、许可和首次启动状态。
* 根据检查结果选择修复前置条件。
  * 需要系统授权或首次启动处理时按提示确认。
* 列出现有运行时，再按选择使用 `xcodebuild` 下载 iOS 运行时。
* 复查并汇总结果；此入口处理运行时准备，不构建业务 App。

### <span id="jobs-toc-heading-82" data-jobs-toc="v2">[【MacOS】pods.command](./scripts/【MacOS】pods.command/【MacOS】pods.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 逐项检查本地 Pod 的 podspec 校验及编译结果。

* 阅读说明，选择或读取已记住的本地 Pod 根目录。
* 选择 podspec、平台和检查选项，校验当前 SDK 与工具。
* 在独立检查环境执行 lint / 编译，保存编译输出并显示结论。
* 根据结果选择重试、下一个 Pod、更换根目录或退出。

### <span id="jobs-toc-heading-83" data-jobs-toc="v2">[【MacOS】repair_gem_extensions.command](./scripts/【MacOS】repair_gem_extensions.command/【MacOS】repair_gem_extensions.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 检查或修复当前 CocoaPods Ruby 环境中缺失的原生 Gem 扩展。

* 阅读说明，确认当前 CocoaPods 所用 Ruby 与 Gem 路径，筛出缺失扩展。
* 选择检查或实际修复。
  * 默认 `--check` 只检查；`--repair` 进入修复，交互确认或 `-t` 无人值守模式控制执行。
* 修复前备份目标，按现有 Ruby / Gem 版本重新构建并验证加载。
* 汇总每个目标的修复结果。
  * 构建或加载失败时恢复对应备份，不通过整体升级版本规避错误。

### <span id="jobs-toc-heading-84" data-jobs-toc="v2">[【MacOS】cocoapods_network_tests.zsh/【MacOS】cocoapods_network_tests.zsh](./scripts/【MacOS】update.command/Tests/【MacOS】cocoapods_network_tests.zsh/【MacOS】cocoapods_network_tests.zsh)</span><!-- jobs-toc:heading-end -->

> **目的：** 在隔离环境回归验证更新脚本的 CocoaPods 网络源选择。

* 建立临时目录及 curl、Git、pod、Homebrew、Gem 等替身命令。
* 抽取更新脚本相关函数，验证源选择、对应缓存刷新、目录归属及失败处理。
* 汇总断言，失败时返回非零状态，结束时清理本次临时文件和进程。

### <span id="jobs-toc-heading-85" data-jobs-toc="v2">[【MacOS】update_integration_test.zsh/【MacOS】update_integration_test.zsh](./scripts/【MacOS】repair_gem_extensions.command/Tests/【MacOS】update_integration_test.zsh/【MacOS】update_integration_test.zsh)</span><!-- jobs-toc:heading-end -->

> **目的：** 在隔离环境回归验证 Gem 修复与更新脚本的集成行为。

* 建立临时 Gem、rbenv、Ruby 和 Specs 环境，不修改宿主机 Gem 安装。
* 验证修复顺序、错误传播、独立交互、颜色输出及终端条件。
* 汇总断言，失败时返回非零状态，并清理本次临时资源。

## <span id="jobs-toc-heading-86" data-jobs-toc="v2">十三、启动提示与模块加载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

如果打开终端看到类似 `JobsMacEnv: Scripts 目录不存在` 或 `入口脚本缺失` 的提示，先检查用户环境中的 `Scripts/` 是否完整，再从本仓重新执行安装同步入口：

```zsh
zsh ./【MacOS】install.command/【MacOS】install.command
```

安装完成后重新打开终端，或者执行：

```zsh
source ~/.zshrc
```

- `zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh` 按顺序加载 `【MacOS】runtime_init.command` 与 `【MacOS】entrypoints.command`。前者初始化已存在的 jenv / rbenv 和 Dart 补全，后者注册短命令。
- 标准运行路径为用户环境中的 `Scripts/<脚本全名>/<脚本全名>`；短命令解析器也接受 `Scripts/<脚本全名>` 的平铺文件。源码目录小写 `scripts/` 不等于用户运行目录。
- `d`、`zz`、`save`、`rb` 等命令通过当前 Shell 的函数包装执行，目录切换或重载才会影响当前终端；单独启动子进程不能反向修改父 Shell。
- `【MacOS】flutter_project.command` 是函数模块；是否加载由 `USE_FVM` 控制，不生成独立 `flutter` 可执行包装。`【MacOS】install_jdk17.command` 可直接运行，不生成名为 `jdk17` 的短命令。
- `clean` 的历史清理、失效 App 图标处理和 Homebrew 清理范围见其[独立说明](./scripts/【MacOS】clean.command/README.md)。运行自述内置于各脚本，README 不参与运行时加载。

## <span id="jobs-toc-heading-87" data-jobs-toc="v2">十四、命令菜单与媒体转换 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`list` 是可搜索的命令总菜单。展示内置自述并确认后进入 [**fzf**](https://github.com/junegunn/fzf)；`--plain` / `-p` 直接显示文字清单，依赖不可用或跳过安装时也回退为清单。菜单选择后执行相应功能，结束后可返回继续选择。完整入口见 [scripts/README.md](./scripts/README.md)，菜单参数和键位见 [list 说明](./scripts/【MacOS】list.command/README.md)。

媒体转换统一由 [【MacOS】to.command](./scripts/【MacOS】to.command/README.md) 处理。`to mp4 文件`、`mp4 文件`、`mov 文件`、`webm 文件`、`mp3 文件` 等入口共用同一实现。菜单分别提供 `to`、`mp4`、`mov`、`webm`、`mkv`、`avi`、`m4v`、`mp3`、`m4a`、`aac`、`wav`、`flac`、`ogg`、`opus`、`to gif`；选择格式后继续拖入或输入来源路径。输出保存在源目录，同名目标增加后缀，具体参数、跳过和失败处理见独立说明。

例如运行 `mp4 "$HOME/Desktop/我的视频.webm"` 并确认输出文件名，转换期间终端会显示百分比、已处理时长、速度和预计剩余时间，保存成功后显示 `100%`。源文件时长未知时仍可看到已处理时长和速度。

---

## <span id="jobs-toc-heading-88" data-jobs-toc="v2">十五、clr：清空 Chrome 下载历史 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行命令：

```zsh
clr
```

用途：清空 Google Chrome 浏览器下载历史，不删除本地真实文件。

第一次使用需要加载一次本地 Chrome 扩展：

```zsh
clr --install-extension
```

原因：Chrome 没有给普通 macOS 命令行提供稳定的清空下载历史接口；本工具通过本地 Chrome 扩展调用 Chrome downloads API 完成清理。

扩展部署、命令参数和排查方法见 [clr 功能说明](./scripts/【MacOS】clr.command/README.md)，扩展本身的加载与权限说明见 [chrome-extension/README.md](./scripts/【MacOS】clr.command/chrome-extension/README.md)。

## 十六、<span id="selective-environment-manager">分项安装与卸载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双击 `安装面板/【MacOS】🌍环境配置管理.app`，勾选需要的配置或命令，查看计划后执行安装或卸载。[面板说明](./安装面板/README.md)包含界面、主题、语言、日志、构建与随包资源边界。根目录的 `【MacOS】install.command/【MacOS】install.command` 与 `【MacOS】install（快捷入口）.command` 提供终端完整同步，`scripts/` 存放终端命令。完整同步和分项管理需错开执行。

分项目录包含基础环境、交互与 Git 行为、模块加载器、命令函数加载器、Shell 入口和公共脚本支持；终端命令各自独立可选。媒体转换组件同时注册各格式别名；录屏保留完整 Core 源码；Gem 修复器和全局 Markdown 过滤器也可独立部署。2026-11-16 源码后端与重建 App 均提供 50 个组件（6 个配置／支持组件、44 个命令组件），包括 `cmd-orc`；App 内后端与功能资源已按当前源码逐文件核对。分项安装只部署 OCR 入口与源码，识别依赖及模型仍由业务入口按需准备；面板文件回归和 OCR 业务实跑的范围分别记录在资产表。

网页整页截图可通过终端完整同步或原生源码后端的 `cmd-jshot` 单独部署。现有随包 App 的目录状态见[资产盘点](./项目相关报告/环境安装管理资产盘点.md#jshot-verification)。

安装配置和命令仅部署文件，不运行其业务，不自动安装 Homebrew、SDK、模型，不执行清理、录屏、工程构建、Git 过滤器安装或网络代理变更。所选命令自动补齐需要的公共配置和加载器；未选命令不会随该次操作全部安装。

卸载使用逐文件原件备份和安装后指纹：新建对象核验后移除，原有对象恢复原件。用户后来修改、未选依赖、未知共享引用、残缺收据和历史无收据安装均保留并报告未完成。若原终端安装已有环境，面板安装会备份当前状态，反安装恢复到这次面板安装之前；不能把它解释为能还原未知的更早系统原点。SDK、模型、用户数据、缓存、恢复材料和空目录保留。

### <span id="jobs-toc-heading-90" data-jobs-toc="v2">[【MacOS】环境管理后端.command](./安装面板/【MacOS】环境管理后端.command/【MacOS】环境管理后端.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 以同一生命周期实现为图形面板、自动化和终端卸载提供按组件部署与恢复。

- 从自身所在目录解析完整配置与脚本来源，查询实时组件和收据状态。
- `--dry-run` 生成只读计划；真实操作需要显式 `--yes`，先备份、复核再发布。
  - 选中命令自动补齐所需公共支持，未知 ID 或计划后的文件变化会停止。
  - 卸载按反向依赖处理，失败后仍存活的配置或命令引用会保留共享模块。
- 输出逐项事件、纯文本日志与真实退出码，备份及恢复材料位于用户资源库 `Application Support` 的 `JobsMacEnvManager`。

### <span id="jobs-toc-heading-91" data-jobs-toc="v2">[【MacOS】卸载终端环境.command](./安装面板/【MacOS】卸载终端环境.command/【MacOS】卸载终端环境.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 在保留终端安装方式的同时，提供可多选的终端反安装入口。

- 先展示范围与取消方式，检查可运行的 fzf 和完整管理后端。
- 用方向键／Tab 移动、回车勾选配置或命令、空格形成计划；提供取消、全选、清空操作行，空选不能隐式取高亮项。
- 最终确认层 ← 返回组件选择并保留勾选；组件层 Esc／← 取消本轮。
- 最终确认默认取消，明确选择执行后转交统一后端恢复，并传递非零失败或未完成状态。

后端有[独立临时 HOME 文件回归](./安装面板/【MacOS】环境管理后端.command/Tests/【MacOS】环境后端回归.zsh/README.md)，覆盖全部组件、原件与权限恢复、用户修改、未知共享引用、源码迁移和计划后并发变化；真实用户安装／卸载、业务工具与界面按键另行验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
