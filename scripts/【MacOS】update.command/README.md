# `【MacOS】update.command`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行方式](#jobs-toc-heading-2)
- [二、交互规则](#jobs-toc-heading-3)
- [三、与 【MacOS】install.command 的对应关系](#jobs-toc-heading-4)
- [四、Homebrew 第三方配置](#jobs-toc-heading-5)
  - [4.1、brew cask](#jobs-toc-heading-6)
  - [4.2、brew formula](#jobs-toc-heading-7)
  - [4.3、Homebrew 全局自适应下载](#jobs-toc-heading-8)
- [五、更新顺序总览](#jobs-toc-heading-9)
  - [5.1、CodeGraph 升级说明](#jobs-toc-heading-10)
  - [5.2、CocoaPods 网络选路与受限网络排查](#cocoapods-network)
  - [5.3、Ruby 原生扩展的平台迁移修复](#gem-native-extensions)
- [六、风险说明](#jobs-toc-heading-13)
- [七、日志文件](#jobs-toc-heading-14)
- [八、结构约定](#jobs-toc-heading-15)
  - [8.1、隔离回归与检查](#jobs-toc-heading-16)
- [九、流程图](#jobs-toc-heading-17)
  - [Flutter SDK获取与网络](#jobs-toc-heading-18)

</details>
<!-- jobs-toc:end -->

---

> **Python 环境预检**。实际调用 [**Python**](https://www.python.org/) 前使用本文件内嵌的预检函数，通过 [**Homebrew**](https://brew.sh/) 管理运行时。完整更新入口还需携带文末说明的 `_lib/` SDK 网络资源。预检共用本轮公式索引结果，先实际验证并复用满足 `3.11+` 的 Homebrew Python。需要准备时才按公式目录选取兼容的正式版本，定向安装或修复并复检。
> 无参数 `update` 默认自动维护必要运行时，不借用系统 Python 绕过检查；缺失 Homebrew 时报告未完成，由安装入口配置安装路径，不在更新中询问路径或自动换路。
>
> 脚本包使用相邻的 `_lib/`。已安装的 `bin/update` 只在 `jobs_update_resolve_installed_lib` 查找当前用户的环境目录，先核对路径和网络模块。移植独立包可注释这一行调用。缺少模块时跳过依赖它的 FVM 和 Flutter 阶段。
>
> 经 [`list` 的“环境更新”入口](../【MacOS】list.command/README.md)确认后，默认流程所需的 Homebrew 缺失时由当前位置选择、安装并复检。更新 npm 包时若当前 Node.js／npm 不可用，会尝试复用已具备该目标包的其它健康工具链。未安装的目标包留给安装菜单。
## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

- 脚本入口使用 macOS 原生 Shell；其中的解析、转换或服务功能需要下述已验证的 Python 运行时。

`【MacOS】update.command` 用于升级和维护 `【MacOS】install.command` 已安装 / 初始化过的 [**macOS**](https://www.apple.com/macos/) 开发环境。

核心原则：

```text
【MacOS】update.command 维护 【MacOS】install.command 已安装 / 初始化的开发工具和依赖，不拉取或克隆工作区源码仓库。
```

该脚本适合 `.command` 双击运行，也可以在终端直接输入 `update`。无参数时，先显示绿色自述，按回车后维护系统和开发环境。交互终端可在启动时要求系统密码，Homebrew 需要提权时可再次请求。FVM／Flutter 更新前可选择是否修复 Dart Pub 缓存。

Finder 扩展管理面板中勾选“更新开发环境（update）”安装／更新后，系统桌面空白处提供“🔄 更新开发环境（update）”。点击后在独立 Terminal 会话运行 App 包内脚本，采用与终端 `update` 相同的缓存选择和结果汇总。菜单管理独立于终端 alias／PATH。两处按共同交互结对维护，并同步适用的包内资源。见[桌面右键入口](../../../../OS@Extension/MacOS@Extension/【MacOS】更新开发环境（update）/README.md)、[Finder 扩展管理面板](../../../../OS@Extension/MacOS@Extension/README.md)及[资产盘点](../../../../OS@Extension/项目相关报告/右键菜单顺序资产盘点.md#environment-update)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

进入 `【MacOS】update.command` 所在目录后执行：

```zsh
./【MacOS】update.command
```

如果已经自行加入 `PATH`，也可以执行：

```zsh
【MacOS】update.command
【MacOS】update.command [参数...]
```

已部署 JobsMacEnv 短命令时直接执行：

```zsh
update
update --help
```

`bin/update` 使用环境目录 `Scripts/_lib` 下的 Flutter 和 Git 私有库。环境目录由 `JOBS_MAC_ENV_HOME` 决定，默认为 `~/.JobsMacEnv`。直接执行工程脚本时使用相邻的 `scripts/_lib`。

移植时可注释脚本内唯一一行 `jobs_update_resolve_installed_lib`。该函数只处理已安装的 `bin/update`，检查个人目录及入口文件是否存在和可读。独立包继续从相对位置找库。更新不扫描开发工程，工程清理见 [clean](../【MacOS】clean.command/README.md)。

直接按回车后开始维护，无需附加参数。脚本在 [**Homebrew**](https://brew.sh/) `Do you want to proceed with the upgrade? [y/n]` 这类已知确认点定点输入 `y`。Homebrew 按公网出口选源，使用真实样本测速并在传输持续缓慢时换线。缓存增量只用于进度显示。

支持颜色的终端将退出码 `0` 显示为绿色，非零显示为红色。命令返回 `0` 但结果校验失败时保留原始数字，并将失败计入汇总。日志、重定向和禁色模式保留纯文本。

npm、pip、nvm LTS 和 RubyGems 的公开源在安装前按出口和有效响应测速。保留显式源与凭证配置，选中后只执行一次安装命令。Flutter SDK 按版本与架构选择清单和制品，项目锁定继续生效。

启动时复用已有管理员授权，必要时系统通过 `sudo -v` 请求密码。脚本每 45 秒尝试以 `sudo -n -v` 保活。仅在前台交互终端，Homebrew 安装、重装、升级或清理需要提权时，可以由系统 `sudo` 再次请求密码。密码直接输入系统终端，脚本不读取、保存或代填，也不修改 `sudoers`。后台、重定向运行及其他工具不会追加密码提示。

quicktype 等其他工具的提权继续使用 `sudo -n`。Homebrew 仅在符合前台交互条件时移除该子命令的 `SUDO_ASKPASS`，由系统决定是否需要重新验证。拒绝授权会保留真实失败并继续其他项目，不因授权错误重放安装。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、交互规则 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

终端 `update`、直接运行脚本和桌面右键使用同一默认交互约定：

- 首屏说明系统更新、工具和缓存的影响。按回车继续，非空输入重问，`Ctrl+C`、输入结束或无交互输入时停止。禁色和重定向输出使用纯文本。
- 在支持 ANSI 的终端中，“下载出口”后的 URL 用蓝色下划线，其余 URL 用绿色下划线，地址前后的原样式继续生效。重定向输出、关闭颜色的终端和日志文件保留纯文本。
- 启动后只有 Homebrew 可以按需再次请求管理员密码。其他提权使用 `sudo -n`，授权不足计入未完成。
- Dart 可用时，在前台终端的 FVM／Flutter 更新前询问一次缓存选择。直接回车保留缓存并继续更新。输入任意字符（含空格）后回车，先用 `dart pub cache repair` 重新获取缓存包，再继续更新。输入结束或后台运行时沿用缓存。
- 普通子命令以输入结束运行，已知确认点定点自动回答；不把未知输入等待交给用户，不自动打开手动下载页。
- 单项失败、缺失或无权限后继续其它独立项目；`Ctrl+C` 可中止本轮，已完成更新不自动回滚。
- 收尾直接列出未完成项、汇总与日志路径，不询问重试，也不循环重跑整组。处理阻塞后，需要再试时重新运行 `update`；既有命令内部的下载／网络重试保留。

命令退出码、明确错误输出和必要的更新后核验共同决定结果。每组区分完成、部分执行、跳过和失败。已确认未安装或停用的 cask，以及已确认未安装的 OpenCLI，会继续列在跳过统计中。失败及阻断更新的跳过返回非零，待重试列表显示可重试的未完成组。纯健康告警独立统计。

工具不存在时，`【MacOS】update.command` 默认只提示，不静默补装整套工具。更新所需的已声明运行时依赖可自动准备并复检；需要补装其它工具请回到 `【MacOS】install.command`。

参数只保留帮助：

```zsh
-h, --help  # 只显示参数说明，不初始化日志或运行更新。
```

`-t`、`--trust`、`--unattended` 不再接受，传入时报告参数错误且不开始更新。默认流程已经无需这些开关。首屏仍展示用途、影响和取消方式，`JOBS_MAC_ENV_SKIP_README` 不再用于启用免确认。低打扰约定覆盖脚本自身交互；普通命令的输入结束与非交互环境不能保证任意第三方安装器绝不弹出独立系统授权或自行读取终端，实际要求以该安装器行为为准，不绕过权限。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、与 `【MacOS】install.command` 的对应关系 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

当前 `【MacOS】update.command` 已对齐 `【MacOS】install.command` 的这些安装 / 初始化项，并且按 `【MacOS】update.command` 实际执行顺序排列：

- [**Xcode Command Line Tools**](https://developer.apple.com/xcode/resources/) / [`softwareupdate`](https://support.apple.com/guide/terminal/install-system-software-updates-apdc2ebf20d5/mac)
  - 检查 CLT 并接受 [**Xcode**](https://developer.apple.com/xcode/) License。`softwareupdate --install --all --verbose` 自动安装所有可用系统更新，脚本不请求自动重启。连续 15 分钟无原生输出或累计等待 2 小时，先到者生效。到限只结束前台等待，记为未完成（124）并继续其它工具。旋转符和脚本计时不会重置静默时限。
  - 终端和右键入口共用 `~/Library/Logs/JobsEnvironmentUpdate/`。`latest` 指向最近取得安装锁的任务目录，`output.log` 保留原生输出，命令结束后写入 `exit-code`。持锁期间再次运行不会重复发起安装（75）。`Ctrl+C` 取消本轮后安装可能继续。缺少退出码时，请到“系统设置 → 通用 → 软件更新”核对。
  - 可按需设置 `JOBS_SOFTWAREUPDATE_IDLE_SECONDS`（默认 900）和 `JOBS_SOFTWAREUPDATE_TIMEOUT_SECONDS`（默认 7200），均接受 1～86400 的整数秒。
- [**Xcode**](https://developer.apple.com/xcode/) iOS 平台组件
  - 对应更新：清理 Xcode / CoreSimulator 缓存，执行 `xcodebuild -downloadPlatform iOS -verbose`
- [**Oh My Zsh**](https://ohmyz.sh/)
  - 对应更新：执行已有安装内的官方 `tools/upgrade.sh`，随后独立读取实际跟踪分支的远端提交，核验本地 HEAD 已包含它；远端不可达或本地落后时明确未完成，不受上游脚本成功横幅影响。使用当前 `ZSH` 目录，未设置时使用默认安装目录。Oh My Zsh 只运行一次官方升级脚本。官方 HTTPS 仓库遇到明确的网络故障时，只重试对应 Git 命令一次，最后仍核对远端提交。
- [**Homebrew**](https://brew.sh/)
  - 先用 `brew outdated --cask --json=v2` 核对待更新名单，保留已锁定版本。`BREW_CASKS` 清单中的应用只走各自的逐项流程，避免把 Motrix 等应用的升级结果重复计入两组，Flutter 先检查 SDK 工作区。其余待更新应用按名称批量升级。空名单不执行批量升级，名单异常则报告未完成并继续逐项检查。升级失败时保留缓存。
  - 容错处理：`brew update` 遇到 `formulae.brew.sh/api` 或 `.jws.json` 下载失败时，自动使用 `HOMEBREW_NO_INSTALL_FROM_API=1 brew update` 降级重试
  - 信任处理：全局 `brew upgrade --formula` 前会先处理脚本维护的第三方 tap，避免 Homebrew 扫描阶段提前跳过 `fvm` 等非官方 formula
  - 自动确认：对 `brew upgrade --formula` / `brew upgrade --cask` 的已知 `[y/n]` 确认定点输入 `y`
  - 网络处理：`brew update`、全局及逐项 formula / cask 升级、Python 必需公式准备和 CocoaPods 本体统一复用下载重试；索引按真实 Brew 路径在本轮缓存结果。更新索引失败时停止相应升级；升级失败时跳过 cleanup，保留已完成包与下载缓存。
  - 类型与健康状态：公式升级显式使用 `--formula`；`go-task` 使用 `homebrew/core/go-task`，避免同名第三方 cask 歧义。`brew doctor` 的已识别健康警告单独计数并保留原文，不冒充升级失败；明确错误、异常退出或日志写入失败仍记未完成。不会自动删除废弃软件、根证书或强制覆盖链接。
  - `brew cask`：由 `BREW_CASKS` 自动生成逐项升级入口
  - `brew formula`：由 `BREW_FORMULAE` 自动生成逐项升级入口
  - `github-store`：升级前确认 `OpenHub-Store/tap`，升级后对 `$APPLICATIONS_DIR/GitHub-Store.app` 执行 `xattr -dr com.apple.quarantine`
- [**Rosetta 2**](https://support.apple.com/en-us/102527)
  - 对应更新：检查安装状态；Rosetta 2 通常跟随 [**macOS**](https://www.apple.com/macos/) 系统更新维护
- [**Dart**](https://dart.dev/) `pub` 缓存
  - 默认保留缓存。前台终端选择修复后，执行 `dart pub global list`，按当前 `dart pub cache repair --help` 决定是否添加 `--all`。`No pubspec.yaml found` 等错误即使返回零也按失败处理，其余独立更新继续。
  - 修复可能重新下载并解压缓存包，终端原位显示用时，日志每 20 秒记录一次，并输出 Dart 提供的原生结果。按 `Ctrl+C` 可取消本轮。
- [**FVM**](https://fvm.app/) / [**Flutter**](https://flutter.dev/)
  - 对应更新：只维护已安装的 FVM 工具和已配置的独立全局 Flutter SDK；两者缺失时正常跳过，不安装。FVM 工具优先复用 `brew formula` 升级逻辑，已安装的 Dart pub 版才重新激活。全局 SDK 执行 `flutter upgrade` 获取当前频道最新版本，通常为 stable；沿用现有频道和来源，不自动切换。升级失败后停止该 SDK 的隔离标记处理与 doctor。参见 [Flutter 官方升级说明](https://docs.flutter.dev/install/upgrade)。doctor 的纯 `Network resources` 连通性告警单独计为健康警告；升级、组件下载和其它命令错误仍计入未完成。
  - 全局发现：依次检查 PATH 中的候选、`FLUTTER_ROOT`、`FLUTTER_HOME` 以及 Homebrew 实际前缀下的 `share/flutter`，解析符号链接并核对 SDK 内部文件。PATH 前面的项目 FVM 或未知包装命令不会阻断后续全局 SDK 查找；不执行未知包装命令，也不扫描硬盘或补装 Flutter。找到首个有效独立 SDK 后仅维护该环境。
  - 全局 Flutter 升级前先检查 SDK 的 Git 工作区。Homebrew 更新 Flutter Cask 前也检查它管理的 SDK。若 stable 频道的 `pubspec.lock` 等文件有改动，终端和日志会列出首个变动文件及查看全部改动的命令。脚本保留文件，将该项记为未完成，继续其它更新。核对并处理改动后可重新执行 `update`。
  - `flutter upgrade` 从没有 `pubspec.yaml` 的系统根目录调用，避免连带更新当前工程或 SDK 自身的 Pub 依赖。网络超时仍自动重试，按 `Ctrl+C` 可取消。调用方工作目录保持不变。
  - Android 依赖自愈：以 doctor 报告的 SDK 与 JDK 为准，实际验证 `sdkmanager --version`；缺失时复用已有引导工具，包括 SDK 内非标准目录的健康工具，否则通过 Homebrew 官方 `android-commandlinetools` cask 补齐引导，再安装目标 SDK 中 Flutter 可识别的 `cmdline-tools;latest`。引导与目标修复各最多一次，安装后复检，再接受许可并重新运行 doctor。默认自动回答已知许可提示；安装或许可的网络错误、目录不可写、修复失败明确未完成，普通设备离线提示保留为健康警告。环境变量仅在本次维护作用域生效；不改项目 SDK 配置。参见 [Android sdkmanager](https://developer.android.com/tools/sdkmanager)。
  - 等待时限：每段 SDK 安装 / 许可命令默认总时限 600 秒，`JOBS_ANDROID_SDK_TIMEOUT` 可设置为 `1`～`1800` 秒；超时终止本次进程树并报告未完成。
  - 项目隔离：工程内 SDK、`.fvm/flutter_sdk`、FVM 数字版本及 stable / beta 等频道缓存均不原地升级；`fvm/default` 指向这些缓存时同样保护。仅有 FVM 缓存不视为已配置独立全局环境；不修改 `.fvmrc`、项目 SDK 链接或 `fvm global`。项目声明与实际 SDK 不符属于项目绑定问题，由项目 FVM 流程处理；更新全局 SDK不会自动修复该绑定。参见 [FVM 官方说明](https://fvm.app/documentation/getting-started/faq)。
  - 隔离处理：`brew cask：flutter` 和 `flutter upgrade` 完成后，先验证 SDK 内 Dart 二进制文件的 `FLUTTER.IO LLC (S8QB4VV633)` 官方签名；仅在签名有效且签名方匹配时，定向解除 Flutter SDK 的 `com.apple.quarantine` 标记，避免 macOS 将可验证的 `dart` 误报为“已损坏”
- Android SDK 平台与 Build Tools
  - 已有 SDK 时自动独立执行，和 Flutter 是否安装无关。SDK 根目录按 `ANDROID_HOME`、`ANDROID_SDK_ROOT`、macOS 用户的默认 SDK 目录查找。未配置且默认目录不存在时跳过。显式目录无效时报告未完成。
  - 用 [**Android sdkmanager**](https://developer.android.com/tools/sdkmanager) 查询 Google 稳定频道，按数字比较正式平台的主版本和次版本及 Build Tools 的三段版本。即使列表包含 Beta、RC 或 Canary 包，也只选正式包。2026-11-28 核对目标为 Android SDK 37.2 与 Build Tools 37.0.0，实际运行时重新查询。
  - 通过 `--sdk_root` 定向安装两个最高正式包，复用已经健康的目标修订。平台复检 `android.jar` 和修订，Build Tools 复检修订、`aapt2` 和 `apksigner`。已安装的其它平台、Build Tools、NDK、模拟器镜像与工程版本绑定继续保留。
  - 等待时限沿用 `JOBS_ANDROID_SDK_TIMEOUT`，也覆盖目录查询。目录远端结果不完整时结束该项。任一包安装或复检失败会记录未完成，另一包和后续维护项目继续执行。
- [**Node.js**](https://nodejs.org/) / [**Corepack**](https://nodejs.org/api/corepack.html) / [**npm**](https://www.npmjs.com/) / [**pnpm**](https://pnpm.io/)
  - 兼容 [**nvm**](https://github.com/nvm-sh/nvm) LTS 维护，启用 `corepack`，按当前 Node.js 解析兼容的 `npm` 版本。
- `npm` 全局包：[**quicktype**](https://quicktype.io/)
  - 对应更新：检测已安装后执行 `npm update -g quicktype`；目标包目录可写时使用当前用户，历史遗留的 root 所有目录进入统一提权策略
- `npm` 全局包：[**OpenCLI**](https://www.npmjs.com/package/@jackwener/opencli)
  - 通过现有 Node.js 检查后执行 `npm install -g --engine-strict @jackwener/opencli`，解析兼容版本。提权策略由当前包目录权限决定，完成后提示 `opencli doctor`。
- `npm` 全局包：[**CodeGraph**](https://github.com/colbymchenry/codegraph)
  - 检测已安装后执行 `npm install -g --engine-strict @colbymchenry/codegraph`，输出版本并执行 `codegraph install --yes` 刷新 Agent 配置。
- [**Ruby**](https://www.ruby-lang.org/) / [**RubyGems**](https://rubygems.org/) / [**rbenv**](https://github.com/rbenv/rbenv)
  - 对应更新：刷新 `rbenv` 初始化配置并 rehash。Homebrew / 系统 Ruby 的 RubyGems 本体由原包管理器维护，不执行 `gem update --system`；其它自管 Ruby 先检查实际目标权限。
  - Gem 权限与运行时：扩展检查、Gem 环境读取及升级使用同一个已选定的 Ruby，通过该运行时直接执行 RubyGems，不依赖 PATH 中另一个 `gem` 的 shebang。检查安装目录、插件及 bin 等实际写入位置。共享目录不完整可写时，只在用户 Gem 目录位于当前 HOME 内、可写且当前 Ruby 确认可加载时执行 `gem update --user-install`；更新后复检搜索路径，用户 bin 仅追加到本次进程 PATH，已有命令保持原来源优先。失败明确返回，不自动 sudo 或改所有权。参见 [RubyGems 安装说明](https://guides.rubygems.org/gem-installation-and-loading/)。
  - 文档生成：Gem 更新统一使用 `--no-document`，只升级所选包或 RubyGems 本体，不生成本地 ri / RDoc 文档；实际下载、安装和升级错误仍按未完成报告。
  - 原生扩展：更新前后检查当前 CocoaPods 所用 Ruby，仅对缺失的已安装扩展版本备份重建；健康版本直接跳过，详见 [原生扩展修复](#gem-native-extensions)。
- [**CocoaPods**](https://cocoapods.org/) 工具与公共规格源
  - 工具更新：按当前 PATH 中 `pod` 的实际路径判断是否由 Homebrew 管理，命中时先通过统一索引门禁，再沿用下载重试；本轮逐项 formula 阶段已成功升级则跳过重复升级。活跃命令不属于该 formula、但当前 RubyGems 已安装时，复用上述 Gem 目标权限检查与用户目录回退。归属无法确认或工具未登记时明确提示，不自动补装或切换活跃 Homebrew pod 来源。
  - 规格刷新：先复用工程相同的网络模块验证原链路及已有代理，再让同一子流程中的 CDN / GitHub Specs 实测与定向刷新继承选中环境；只按源的实际本地名称刷新，双源失败保留缓存并记录未完成。具体边界见 [CocoaPods 网络选路](#cocoapods-network)。
- [**Python**](https://www.python.org/) / [**pip**](https://pip.pypa.io/) / [**uv**](https://docs.astral.sh/uv/)
  - 对应更新：先执行内嵌运行时预检，再按已安装工具执行 `pyenv update`、`pyenv rehash`、`pipx upgrade-all`；pip 使用预检选定的解释器。检测到 `EXTERNALLY-MANAGED` 时只检查 pip 版本，其升级随 Homebrew Python 公式维护，避免触发 [PEP 668](https://peps.python.org/pep-0668/)；不绕过系统包管理保护。
- [**Git LFS**](https://git-lfs.com/) 初始化
  - 对应更新：执行 `git lfs install`，刷新 `core.compression`、`http.postBuffer` 等大文件相关 [**Git**](https://git-scm.com/) 参数
- 手动下载 / 更新页面
  - [**Visual Studio Code**](https://code.visualstudio.com/)
  - [**Android Studio**](https://developer.android.com/studio?hl=zh-cn)
  - [**Python Downloads**](https://www.python.org/downloads/)

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、Homebrew 第三方配置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`【MacOS】update.command` 内部保留与 `【MacOS】install.command` 同源的数组。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">4.1、`brew cask` <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

当前 `BREW_CASKS`：

```zsh
readonly -a BREW_CASKS=(
  hammerspoon
  flutter
  trex
  iina
  jdownloader
  codex-app
  codex
  github-store
  jtool2
  motrix
  onlyoffice
  pot
  qlcolorcode
  temurin@17
)
```

| cask | 说明 |
| --- | --- |
| [**hammerspoon**](https://www.hammerspoon.org/) | 自动化与快捷键工具 |
| [**flutter**](https://flutter.dev/) | Flutter SDK / 桌面开发工具链 |
| [**trex**](https://formulae.brew.sh/cask/trex) | OCR / 取词相关工具 |
| [**iina**](https://iina.io/download/) | macOS 视频播放器，可单独执行 `brew install iina` |
| [**jdownloader**](https://formulae.brew.sh/cask/jdownloader) | 下载管理工具 |
| [**codex-app**](https://formulae.brew.sh/cask/codex-app) | Codex 图形化应用入口 |
| [**codex**](https://formulae.brew.sh/cask/codex) | Codex 相关图形化入口 |
| `github-store` | GitHub-Store 图形化应用入口；来自 `OpenHub-Store/tap` |
| `jtool2` | iOS / Mach-O 辅助工具 |
| [**motrix**](https://motrix.app/) | 下载管理工具 |
| [**onlyoffice**](https://www.onlyoffice.com/) | Office 文档套件 |
| [**pot**](https://pot-app.com/) | 翻译工具 |
| [**qlcolorcode**](https://github.com/sbarex/QLColorCode) | Quick Look 代码预览 |
| `temurin@17` | Eclipse Temurin JDK 17 |

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">4.2、`brew formula` <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

当前 `BREW_FORMULAE`：

```zsh
readonly -a BREW_FORMULAE=(
  agg
  asciinema
  caddy
  cloudflared
  git-lfs
  gh
  nushell
  rbenv
  ruby
  node
  jenv
  openjdk
  openjdk@17
  openjdk@21
  fvm
  pnpm
  python
  python3
  python-tk
  pyinstaller
  pyside
  cocoapods
  fastlane
  mysql
  hugo
  yt-dlp
  ffmpeg
  cmake
  graphviz
  sevenzip
  go-task
  uv
  fzf
  glow
  lazygit
  dufs
  git-filter-repo
  nginx
  radare2
)
```

| formula | 说明 |
| --- | --- |
| [**agg**](https://github.com/asciinema/agg) | asciinema 录制转 GIF / 视频 |
| [**asciinema**](https://asciinema.org/) | 终端录制工具 |
| [**caddy**](https://caddyserver.com/) | Web 服务器 / 反向代理 |
| [**cloudflared**](https://github.com/cloudflare/cloudflared) | Cloudflare Tunnel 工具 |
| [**git-lfs**](https://git-lfs.com/) | Git 大文件支持 |
| [**gh**](https://cli.github.com/) | GitHub CLI |
| [**nushell**](https://www.nushell.sh/) | 结构化 Shell |
| [**rbenv**](https://github.com/rbenv/rbenv) | Ruby 版本管理 |
| [**ruby**](https://www.ruby-lang.org/) | Ruby 运行环境 |
| [**node**](https://nodejs.org/) | Node.js 运行环境 |
| [**jenv**](https://www.jenv.be/) | Java 版本管理 |
| [**openjdk**](https://openjdk.org/) | Java 开发工具包 |
| [**openjdk@17**](https://openjdk.org/projects/jdk/17/) | Java 17 开发工具包 |
| `openjdk@21` | Java 21 开发工具包 |
| [**fvm**](https://fvm.app/) | Flutter 版本管理 |
| [**pnpm**](https://pnpm.io/) | Node.js 包管理器 |
| [**python**](https://www.python.org/) | Python 运行环境 |
| [**python3**](https://www.python.org/) | Python 3 运行环境 |
| `python-tk` | Python Tk 运行组件。按 Homebrew 当前 Python 公式派生对应版本，已有旧版 Tk 的环境可补齐新 ABI 并保留旧版。 |
| [**pyinstaller**](https://pyinstaller.org/) | Python 应用打包工具 |
| [**pyside**](https://formulae.brew.sh/formula/pyside) | Qt 官方 Python 绑定；代码中使用 `PySide6` 导入 |
| [**cocoapods**](https://cocoapods.org/) | iOS 依赖管理工具 |
| [**fastlane**](https://fastlane.tools/) | 移动端自动化发布工具 |
| [**mysql**](https://www.mysql.com/) | MySQL 数据库 |
| [**hugo**](https://gohugo.io/) | 静态站点生成器 |
| [**yt-dlp**](https://github.com/yt-dlp/yt-dlp) | 视频下载工具 |
| [**ffmpeg**](https://ffmpeg.org/) | 音视频处理工具 |
| [**cmake**](https://cmake.org/) | 跨平台构建工具 |
| [**graphviz**](https://graphviz.org/) | Graphviz 图形渲染工具 |
| [**sevenzip**](https://formulae.brew.sh/formula/sevenzip) | 7-Zip 压缩 / 解压工具 |
| [**go-task**](https://taskfile.dev/) | 任务运行器 |
| [**uv**](https://docs.astral.sh/uv/) | Python 包与项目管理工具 |
| [**fzf**](https://github.com/junegunn/fzf) | 命令行模糊查找工具 |
| [**glow**](https://github.com/charmbracelet/glow) | 终端 Markdown 阅读器 |
| [**lazygit**](https://github.com/jesseduffield/lazygit) | Git 终端 UI |
| [**dufs**](https://github.com/sigoden/dufs) | 文件服务器工具 |
| [**git-filter-repo**](https://formulae.brew.sh/formula/git-filter-repo) | Git 仓库历史重写 / 清理工具 |
| [**nginx**](https://nginx.org/) | Web 服务器 / 反向代理 |
| [**radare2**](https://www.radare.org/n/) | 逆向分析工具 |

维护规则：

```text
【MacOS】install.command 增加 brew cask / formula 后，【MacOS】update.command 的同名数组必须同步增加；对应 README.md 也必须同步更新。
```

少数特殊 `cask` 的 tap 与更新后置动作已经适配：

- `github-store`：升级前执行 `brew tap OpenHub-Store/tap` 确认 tap；检测已安装后执行 `brew upgrade --cask github-store`；升级后执行 `xattr -dr com.apple.quarantine $APPLICATIONS_DIR/GitHub-Store.app`
- [**Flutter**](https://flutter.dev/)：升级后先使用 `codesign` 校验 SDK 内 Dart 的官方签名，通过后才定向解除 Flutter SDK 的 `com.apple.quarantine` 标记；签名无效或签名方变更时保留隔离标记并输出警告。
- `iina`：Homebrew 未登记、但本机已有 `/Applications/IINA.app` 时，只读核对官方 cask 元数据与 App 版本。对象、App 路径及简单稳定版本严格一致才记为已完成。版本不等、独立构建号无法核对、复合版本、`latest` 或元数据无效时保留手动安装并报告跳过。

少数特殊 `formula` 的更新后置动作已经适配：

- [**fvm**](https://fvm.app/)：自动确认 `leoafarias/fvm` tap；如果当前 Homebrew 开启 tap trust 策略，会先执行 `brew trust leoafarias/fvm`
- [**go-task**](https://taskfile.dev/)：使用官方 core 公式 `brew upgrade --formula homebrew/core/go-task`，不依赖第三方同名 cask 的 tap
- [**rbenv**](https://github.com/rbenv/rbenv)：升级后刷新 `rbenv` 初始化配置
- [**jenv**](https://www.jenv.be/)：升级后刷新 `jenv` 初始化配置
- [**openjdk**](https://openjdk.org/) / [**openjdk@17**](https://openjdk.org/projects/jdk/17/)：升级后输出 Java 配置提示
- [**fzf**](https://github.com/junegunn/fzf)：升级后刷新 `fzf` shell 配置

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">4.3、Homebrew 全局自适应下载 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`【MacOS】update.command` 分开选择索引、公式包和 Cask 安装包的下载线路。

1、需要下载时限时查询公网出口地区，仅取地区码。中国大陆先测[清华](https://mirrors.tuna.tsinghua.edu.cn/help/homebrew-bottles/)和[中科大](https://mirrors.ustc.edu.cn/help/homebrew-bottles/)镜像。境外、港澳台和地区未知时，自动选路只用官方渠道，首选慢、失败或断网重试都不探测中国大陆镜像。此规则也适用于 Flutter、FVM、npm、pip、RubyGems 和公共 Specs。显式源、自定义下载配置及其空值优先。

2、对首个可识别的公开 formula，按版本和架构取实际 bottle 的前 `64 KiB`，其余情况采样 API。每个候选的 IPv4、IPv6 并行，单次最多 `4` 秒。校验 HTTP 206、范围、大小和文件头，首选组达不到 `128 KiB/s` 时比较本地区允许的备用路线。Cask 的索引测速只用于索引。

3、支持动态显示的终端把下载进度放在同一行，行尾的旋转符在等待时继续转动。下载器提供实际量与总量时显示两者和百分比，只有百分比时沿用原值。预取 Cask 时显示包名、单文件速率、已下载量、总量、百分比、用时和 IP 协议。只能观察 Homebrew 公共缓存时，标明共享未完成缓存合计及变化，可能包含并发下载。普通输出、警告和错误各自保留。重定向和禁色时合并连续进度，日志保留纯文本。缓存目录沿用 `HOMEBREW_CACHE`。

4、官方 `homebrew/cask` 中可验证 SHA-256 的公开 GitHub Release 安装包，按实际版本和文件名并行试取 IPv4、IPv6 的前 `256 KiB`。大陆先查[山东大学镜像](https://mirrors.sdu.edu.cn/github-release/)，Motrix 也可试项目下载站。境外和未知地区从 GitHub 原地址开始。低速或失败时可换用 [GitHub 官方附件 API](https://docs.github.com/en/rest/releases/assets)。检查范围、长度及完整 SHA-256，持锁写入新缓存后由 Homebrew 复验。保留旧断点，不跨源拼接。禁用项、已有缓存、自定义来源、特殊下载参数及无法可靠校验的包交给 Homebrew 处理。

5、公式和 Cask 分开升级。公式下载前两轮连续 `20` 秒低于 `64 KiB/s` 即结束本次慢传输。网络错误触发重新测速，遇到 HTTP/2 流错误先在原线路重试 HTTP/1.1。最多三轮，仅公式等非 Cask 命令末轮放宽至 `8 KiB/s` 持续 `45` 秒。Cask 全程保持 `64 KiB/s` 和 `20` 秒，原生下载发生网络错误时最多追加一次 HTTP/1.1 重试。保留缓存，跨域能否续传取决于 Homebrew。权限、认证、证书、磁盘和校验错误直接报告。停用 cask 保留原版本并记录跳过。

6、选源和临时 curl 配置仅作用于当前命令，结束或中断时回收临时文件。Homebrew 自身的 API 请求可能采用独立的速度限制，Git 传输独立处理。选路不修改系统代理、Git 远端、用户 curl 配置或 Shell 启动文件。原有 shellenv 维护范围不变。

7、同轮的索引成功 / 失败按实际 Brew 可执行文件缓存；Python 与 CocoaPods 共用结果。索引失败时停止依赖该索引的公式或 cask 升级，保留日志，修复网络后重新运行。下载命令关闭自动 cleanup；仅本组升级全部完成后运行显式 cleanup，避免失败后清走重试所需内容。

- `brew update` 明确报告锁占用时，检查当前 Brew 前缀下的实际系统锁，最多等待 `120` 秒；释放后在原线路额外补试一次。可通过 `JOBS_UPDATE_BREW_LOCK_TIMEOUT_SECONDS=1~600` 调整等待秒数。不会删除锁文件、终止原任务或把锁冲突当成网络换线；仍被占用时保留真实失败。
- 随包 Jobs Git 入口存在、且用户未显式设置 `HOMEBREW_GIT_PATH` 时，传入该入口；同时传入 `GIT_EXECUTABLE`。部分 Homebrew 启动器会过滤该变量。
- `brew update` 单独探测 Homebrew 本体的 Git 服务。中国大陆先测中科大或清华，境外和未知出口只连 GitHub。仓库握手或传输失败时，大陆可切换候选，其他地区可在未指定 HTTP 版本时使用 HTTP/1.1 重试。只对默认公开仓库临时映射，保留自定义仓库、显式配置和其他 tap 的地址。若启动器会过滤 Git 变量，本次更新使用临时主目录引用原 Git 配置，沿用 Homebrew 缓存和日志目录。结束后清理临时配置，原 `origin` 保持不变。
- 显式变量（包括空值）优先保留。代理仅传给当前 Git 子进程，脱敏审计沿用 Jobs Git 日志；不修改全局配置。Homebrew 可能优先采用自己的 Git，不能只凭 `HOMEBREW_GIT_PATH` 宣称所有下载均经代理。

边界：[Homebrew 官方配置说明](https://docs.brew.sh/Manpage#environment)明确区分 curl 下载与 Git 传输。上述入口修复覆盖 `brew update` 的 Shell Git 拉取；其它 Git 下载仍由 Homebrew 的工具选择和既有配置决定。额外传入当前子命令的低速保护与禁止凭据交互参数；curl 的 IPv4 / IPv6 切换不控制 Git 出口。`softwareupdate`、`npm`、`gem`、`pod`、`dart`、`flutter` 各有自己的下载器。完全不可达的 GitHub、GHCR 或 Flutter 存储服务仍会失败，脚本会如实记录，不能通过切换 IP 协议恢复不存在的网络链路。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">五、更新顺序总览 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`【MacOS】update.command` 当前按以下顺序自动维护；手动下载页不自动打开：

1. [**Xcode Command Line Tools**](https://developer.apple.com/xcode/resources/) / `softwareupdate`
2. [**Xcode**](https://developer.apple.com/xcode/) iOS 平台组件
3. [**Oh My Zsh**](https://ohmyz.sh/)
4. [**Homebrew**](https://brew.sh/)
5. 清单内 Cask 逐项维护，前面升级成功后再运行 `brew cleanup`
6. `brew formula` 批量升级
7. [**Rosetta 2**](https://support.apple.com/en-us/102527) 状态检查
8. [**Dart**](https://dart.dev/) `pub` 缓存可选修复
9. [**FVM**](https://fvm.app/) / [**Flutter**](https://flutter.dev/)
10. Android SDK 正式平台与 Build Tools
11. [**Node.js**](https://nodejs.org/) / `corepack` / `npm`
12. `npm` 全局包：[**quicktype**](https://quicktype.io/)
13. `npm` 全局包：[**OpenCLI**](https://www.npmjs.com/package/@jackwener/opencli)
14. `npm` 全局包：[**CodeGraph**](https://github.com/colbymchenry/codegraph)
15. [**Ruby**](https://www.ruby-lang.org/) / [**RubyGems**](https://rubygems.org/)
16. [**CocoaPods**](https://cocoapods.org/)
17. [**Python**](https://www.python.org/) / `pip`
18. [**Git LFS**](https://git-lfs.com/) 初始化刷新
19. 手动下载 / 更新页面：默认跳过，不弹出浏览器

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">5.1、CodeGraph 升级说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[**CodeGraph**](https://github.com/colbymchenry/codegraph) 通过 `npm` 安装时，升级会解析符合当前 Node.js 要求的版本。

需要提权的 npm 操作用管理员主目录与独立缓存。普通用户的默认 `~/.npm/_cacache` 有异主或只读目录时，仅该命令改用 `~/Library/Caches/JobsMacEnv/npm`。保留显式缓存设置和原缓存。CodeGraph 写缓存失败时保留真实退出码，不自动提权或重放安装。

```zsh
npm install -g --engine-strict @colbymchenry/codegraph
codegraph --version
codegraph install --yes
```

其中 `codegraph install --yes` 用于刷新 Claude Code / Cursor / Codex CLI / opencode / Hermes Agent 等 Agent 的 MCP 配置和说明文件；项目内 `.codegraph/codegraph.db` 不会在全局升级时强制重建，需要进入具体项目后按需执行：

```zsh
codegraph index --force
```

### 5.2、<span id="cocoapods-network">CocoaPods 网络选路与受限网络排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

工具本体升级、公共 Specs 索引刷新和具体 Pod 源码下载是三个独立步骤。Homebrew 本体升级继续使用第 4.3 节的出口和测速策略；以下选源只用于公共规格源刷新，不会把 CDN 地址当作 Gem 下载地址，也不会修改工程的 `Podfile`、`Podfile.lock` 或 `Pods/`。

| 环节 | 实际执行 |
| --- | --- |
| 选已有网络链路 | 内嵌完整 `JobsCocoaPodsNetwork` 模块及 update 专用交接策略，用 CocoaPods 所用 Ruby 验证显式设置、系统已启用代理及当前链路 |
| 环境交接 | 仅把选中代理和新增 Git 配置写入权限 `0600` 的临时 NUL 键值载荷；Shell 校验完整受控键名后按字面值导出，不执行载荷代码，不输出 URL / 凭据 |
| 首次探测超时 | CocoaPods 的自动选源若没有可刷新源，只对明确超时且能刷新的源再测一次。复测沿用原代理并用 HTTP/1.1 请求。CDN 恢复后未指定并发时使用两路并发。仍失败就保留缓存并报告未完成。 |
| 后续 Specs 请求 | 同一个子 Shell 内的 GET、Git 协议检查及 `pod repo add-cdn` / `pod repo update` 全部继承本次选中配置；返回后父 Shell 环境不变，私有载荷删除 |

1、保留显式 `JOBS_POD_PROXY_URL`、代理环境变量及目标 URL 的 Git 代理设置，包括显式空值。海外自动模式先试官方直连。直连探测达到 3 秒或失败时，以及大陆与未知地区自动模式下，读取 macOS 已开启的 HTTPS / HTTP / SOCKS 手工代理并发验证，把选中的代理真正传给本次 CDN、Git 与 pod 子进程；已有代理不可用时再验证原链路。不能仅因 PATH 中的 Git 包装器自行选路成功，就认定后续 CDN 已继承代理。update 专用策略验证真实 CocoaPods CDN podspec JSON 或 Specs Git 协议，任一可达即可将环境交给下一步双源实测，不因无关仓库失败而拒绝可用 CDN。单个 HTTP / Git 探测默认限时 `6` 秒，系统配置读取另限时 `1` 秒；不运行 PAC、不扫描端口、不猜代理、不安装软件。选路失败或 Ruby 不可用时，告警并保留原环境，继续独立判断 Specs 是否可达。此顺序只用于 update 的公共源维护，共用工程网络模块原文保持独立。

2、从 CocoaPods 官方分片索引选出一个已发布的稳定 AFNetworking 版本，再同时从 `https://cdn.cocoapods.org/` 和 GitHub Raw 获取同一份 podspec，验证完整 JSON、名称和版本。主索引不可用时依次尝试官方镜像和官方 CDN 仓库 `gh-pages` 的原始索引。索引请求分别控制连接和整体下载时限，全部无法取得可用样本时记录各主机的结果，保留现有缓存并跳过刷新。GitHub 候选额外执行 `git ls-remote` 检查 Specs 仓库协议，并访问真正刷新还会调用的 `https://api.github.com/repos/CocoaPods/Specs/commits/master`，使用 CocoaPods 的 SHA 响应协议严格校验提交号；仅 Raw 和 Git 可达不代表 GitHub API 可用。每个候选默认整体限时 `8` 秒，包含 HTTP、API 和 Git 子进程。该额外请求来自 [CocoaPods Core 的 GitHub 预检实现](https://raw.githubusercontent.com/CocoaPods/Core/1.17.0/lib/cocoapods-core/github.rb)。

3、自动模式下仅复用已经登记的[清华 Specs 镜像](https://mirrors.tuna.tsinghua.edu.cn/help/CocoaPods/)，不新增 Git 仓库。只有明确的中国大陆出口才探测、选择或复测该镜像。其他地区只在官方 CDN 与 GitHub 间选择。若 GitHub HEAD 同时可用但与镜像不同，跳过镜像。显式 `cdn`、`git` 和私有源保持原语义。官方双源只选通过探测的源，两者可用时，GitHub GET 必须比 CDN 快超过 `15%` 且已有对应的本地 Git Specs，才优先选 Git，避免相近测量导致选源反复变化或引发首次大仓库克隆。Git 尚未登记、但 CDN 测通时，自动模式改用 CDN。小文件探测成功不保证完整大仓库或具体 Pod 下载成功。

4、读取 `pod repo list --no-ansi` 获取 CocoaPods 实际配置的源名称，兼容自定义别名和仓库目录；只定向刷新所选公共源，保留私有源、原 Git Specs 和缓存。CDN 尚未登记时新增独立的 `jobs-public-cdn`，同名已占用则追加 `-cdn` 避让；不覆盖已有名称。Git 源尚未登记时提示未完成，不在全局升级中冷克隆巨大 Specs 仓库。

5、双源不可用、明确指定的源未通过探测或源清单不可读时，该项返回失败，由总流程告警后继续。真实的源登记 / 刷新命令各自默认整体限时 `120` 秒，超时终止本次进程树；正常结束回收计时器时不会生成超时标记。仅自动选源模式下，初选源实际刷新超时或本次命令输出明确的连接／传输失败，且另一官方源已登记时，重新实测另一源，通过才额外刷新一次；包括 CocoaPods 的 GitHub API 连接错误返回 `1`，不只处理超时 `124`。分类只读取该次命令的私有临时输出，不扫描全局旧日志。显式 `cdn` / `git`、取消、认证、证书、权限、运行时异常、未知错误、无可用备用源或再次刷新失败均保留真实失败，不删除缓存、不冷克隆、不切换未验证的源。保留缓存不表示刷新成功。刷新使用 `--verbose` 同步显示真实请求进度；本次 pod 命令默认设置 `COCOAPODS_CDN_MAX_CONCURRENCY=8`，避免默认高并发挤占代理连接，已有显式值原样保留，不写入 Shell 配置。

| 环境变量 | 默认值 | 用途 |
| --- | --- | --- |
| `JOBS_POD_NETWORK_ADAPT` | 开启 | `0` 关闭已有代理探测 / 继承，保留 Specs 实测 |
| `JOBS_POD_PROXY_URL` | 未设置 | 可选已有 HTTP / HTTPS / SOCKS5 / SOCKS5H 代理，真实验证通过后仅用于本次子流程；不要将凭据写入仓库或共享日志 |
| `JOBS_POD_NETWORK_PROBE_TIMEOUT` | `6` | 选路中单个 HTTP / Git 探测秒数，范围 `1..30`；HTTP 不可用时才继续 Git 探测 |
| `JOBS_SPECS_SOURCE` | `auto` | `auto` 实测选源；`cdn` / `git` 明确指定源，仍需该源通过探测 |
| `JOBS_SPECS_PROBE_TIMEOUT` | `8` | 单个候选 HTTP + API + Git 整体秒数，范围 `1..30` |
| `JOBS_SPECS_CONNECT_TIMEOUT` | `2` | curl 连接秒数，范围 `1..30`，不超过候选整体时限 |
| `JOBS_SPECS_UPDATE_TIMEOUT` | `120` | 单次源登记 / 刷新整体秒数，范围 `1..900` |
| `COCOAPODS_CDN_MAX_CONCURRENCY` | 本入口未设置时使用 `8` | 仅本次 pod 命令的 CDN 并发数；显式值原样保留 |

选源和失败摘要统一写入 `$TMPDIR/update.log`；临时响应、底层工具错误、超时标记和私有网络载荷随子流程结束清理，避免将可能包含凭据的原始诊断落入公共日志。代理只覆盖本次子流程；Git 临时配置追加到原 `GIT_CONFIG_COUNT`，限定 GitHub URL 范围，保留原私有域配置和 `NO_PROXY`。curl / CocoaPods 使用进程环境代理，不写全局 Git、系统代理或 shell profile，不关闭 TLS 校验；`curl -q` 不读取个人 `.curlrc`。模块完整内嵌在 `【MacOS】update.command` 的标记块中，不依赖外置支持目录。

受限网络出现 `Error installing AMPopTip`，并在 `git clone https://github.com/andreamazz/AMPopTip.git ... --branch 4.12.0` 报 `Couldn't connect to server` / `Operation timed out` 时，失败点是源码仓库连接。源码 URL 来自 [CocoaPods podspec 的 source 字段](https://guides.cocoapods.org/syntax/podspec.html#source)，切换公共索引源不能把它变成 CDN 下载。应在失败的那台电脑确认终端 Git 能通过当前网络或已有代理连接 GitHub；浏览器可访问并不能证明该 Git 进程的链路可用。可先做只读验证：

```zsh
GIT_TERMINAL_PROMPT=0 git \
  -c http.lowSpeedLimit=1 \
  -c http.lowSpeedTime=15 \
  ls-remote --exit-code \
  https://github.com/andreamazz/AMPopTip.git \
  HEAD
```

返回 `HEAD` 对象 ID 说明远端 Git 引用可达，源码包传输仍需实际验证。该命令继续超时时，应先打通终端 Git 的网络 / 代理再运行 `pod install`。CDN 探测的 `curl 35` 表示 TLS 握手阶段失败，具体原因以对应 TLS 诊断为准。

隔离回归通过假 `curl` / `git` / `pod` / `brew` / `gem` 验证选源、定向刷新与超时，不运行真实安装或升级。从脚本目录执行：

```zsh
/bin/zsh Tests/【MacOS】cocoapods_network_tests.zsh/【MacOS】cocoapods_network_tests.zsh
ruby Tests/cocoapods_proxy_tests.rb/cocoapods_proxy_tests.rb
```

网络与升级回归覆盖 46 项，包括响应真实性、15% 阈值、并发、HTTP / Git 协议及刷新墙钟超时、后代进程回收、私有源保留、自定义别名、同名避让、混装归属和升级失败传播；其中代理层被替换为空操作，保证不访问宿主运行时。独立代理回归使用真实内嵌 Ruby 模块、假 Git / curl / pod 与系统配置夹具，检查选中代理实际到达后续命令、原 Git 配置 / NO_PROXY 保留、父环境恢复、私有载荷权限和清理、非法载荷拒绝及日志不泄露凭据。均不执行真实联网、安装或升级；结果不替代受限网络电脑上的实际安装验收。

### 5.3、<span id="gem-native-extensions">Ruby 原生扩展的平台迁移修复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

`Ignoring ... because its extensions are not built` 表示当前 Ruby 找不到该已安装版本的平台扩展。本机旧扩展保存在 `arm64-darwin-25/4.0.0`，当前 Ruby 需要 `arm64-darwin-27/4.0.0`。修复会使用当前 Ruby 重新编译，再用新进程精确激活原版本并实际加载原生二进制；平台名称取自当前运行时，不写死 `27`，不通过改名目录或复制完成标记绕过构建。

`update` 的 Ruby / RubyGems 项在 Gem 更新前后执行检查；CocoaPods 项在工具升级后、Specs 刷新前也会复检。优先从活跃 `pod` 的脚本及 Homebrew 包装层定位 Ruby；无法解析时使用 PATH 中的 Ruby，再检查标准 Homebrew Ruby 路径。仅处理其 Gem 搜索路径中缺失扩展的非默认 Gem，Gem 环境与更新绑定同一运行时，避免混用系统 Ruby 的目录。

每个待修目标先将完整 Gem 目录、当前平台已有扩展及原始 gemspec 备份到 `~/.JobsMacEnv/backups/gem-native-extensions/`，再通过 RubyGems 构建接口使用本机已有 `extconf.rb` 源码重编译。构建或加载验证失败时恢复该目标并保留失败材料；其它已成功目标保留。没有缺失项时不编译、不写备份。缺少编译工具链、源码或目录写权限时明确报失败，由更新总流程记录后继续其它更新项；CocoaPods 项复检失败时跳过本次 Specs 刷新。

这段修复本身不下载依赖、不安装新 Gem、不调用 sudo、不升级 Ruby，也不修改旧平台目录；原有 `gem update` / Homebrew 更新仍按原流程执行。修复结果同步写入 `$TMPDIR/update.log`。独立检查与修复入口见 [【MacOS】repair_gem_extensions.command](../【MacOS】repair_gem_extensions.command/README.md)，其实现原样内嵌，`【MacOS】update.command` 可以单文件复制运行。

2026-10-17 本机实测：Ruby `4.0.7` 下 25 个版本重建成功，`pod --version` 的 `Ignoring` 从 75 条降为 0 条，正常输出 `1.17.0`；144 个旧平台文件与 gemspec 指纹保持一致，第二次执行缺失数为 0。未执行整套 `update` 来验收此功能，避免触发无关系统升级。

从本脚本目录执行隔离回归：

```zsh
JOBS_GEM_REPAIR_SCRIPT="$PWD/【MacOS】update.command" /usr/bin/ruby ../【MacOS】repair_gem_extensions.command/Tests/native_extensions_test.rb/native_extensions_test.rb
/bin/zsh ../【MacOS】repair_gem_extensions.command/Tests/【MacOS】update_integration_test.zsh/【MacOS】update_integration_test.zsh
```

## <span id="jobs-toc-heading-13" data-jobs-toc="v2">六、风险说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

以下步骤可能耗时较长或触发系统级行为：

```text
sudo -n /usr/sbin/softwareupdate --install --all --verbose
sudo xcodebuild -license accept
xcodebuild -downloadPlatform iOS -verbose
HOMEBREW_NO_INSTALL_FROM_API=1 brew update
brew trust --tap leoafarias/fvm
brew upgrade --formula / brew upgrade --cask <核对过的名称...>
xattr -dr com.apple.quarantine $APPLICATIONS_DIR/GitHub-Store.app
codesign --verify --strict $FLUTTER_ROOT/bin/cache/dart-sdk/bin/dart
xattr -dr com.apple.quarantine $FLUTTER_ROOT
gem update / npm install -g --engine-strict npm
npm install -g --engine-strict @colbymchenry/codegraph
codegraph install --yes
dart pub cache repair  # 前台终端选择修复时执行
```

直接执行 `update` 即开始维护。Dart Pub 缓存修复由前台终端选择。启动后只有前台 Homebrew 可按需请求管理员密码。权限不足明确记录未完成后继续。

Homebrew 换线会重新执行当前幂等的 `brew update` / `brew upgrade --formula` 命令。Homebrew 负责管理下载缓存和已完成项；脚本不手工删除缓存，也不回滚已完成的包。

## <span id="jobs-toc-heading-14" data-jobs-toc="v2">七、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行日志固定写入：

```text
$TMPDIR/update.log
```

日志以纯文本落盘。支持 ANSI 的交互终端使用绿色粗体显示升级完成行，非 TTY、`TERM=dumb` 和 `NO_COLOR` 不输出 ANSI。帮助和参数错误保留上一份日志；首屏确认后才初始化日志。最终汇总区分完成、部分执行、跳过和失败，另列 Homebrew 健康告警数量，不以最后一条命令成功覆盖此前错误。

## <span id="jobs-toc-heading-15" data-jobs-toc="v2">八、结构约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行时说明和核心流程已经写在 `【MacOS】update.command` 内部，不依赖同级 `README.md`。

本 README 用于源码浏览、维护说明和当前流程说明。

`【MacOS】update.command` 当前通过 `jobs_update_main` 统一收口：

```zsh
jobs_update_show_readme_and_wait
update "$@"
```

如果脚本被其他脚本 `source`，可以通过 `JOBS_MAC_ENV_SOURCE_MODE=1` 避免自动执行主流程。

### <span id="jobs-toc-heading-16" data-jobs-toc="v2">8.1、隔离回归与检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从本目录运行；测试使用专属临时目录与假命令，不执行真实 `update`，不安装或升级宿主工具：

```zsh
/bin/zsh -n ./【MacOS】update.command
/bin/zsh ./Tests/【MacOS】update_result_tests.zsh/【MacOS】update_result_tests.zsh
/bin/zsh ./Tests/【MacOS】homebrew_network_tests.zsh/【MacOS】homebrew_network_tests.zsh
/bin/zsh ./Tests/【MacOS】flutter_gem_tests.zsh/【MacOS】flutter_gem_tests.zsh
/bin/zsh ./Tests/【MacOS】update_audit_tests.zsh/【MacOS】update_audit_tests.zsh
/bin/zsh ./Tests/【MacOS】entrypoint_tests.zsh/【MacOS】entrypoint_tests.zsh
/bin/zsh ./Tests/【MacOS】brew_diagnostics_tests.zsh/【MacOS】brew_diagnostics_tests.zsh
/bin/zsh ./Tests/【MacOS】android_sdk_tests.zsh/【MacOS】android_sdk_tests.zsh
/bin/zsh ./Tests/【MacOS】ruby_runtime_tests.zsh/【MacOS】ruby_runtime_tests.zsh
/bin/zsh ./Tests/【MacOS】cocoapods_network_tests.zsh/【MacOS】cocoapods_network_tests.zsh
/usr/bin/ruby ./Tests/cocoapods_proxy_tests.rb/cocoapods_proxy_tests.rb
```

| 回归文件 | 验证内容 |
| --- | --- |
| `【MacOS】update_result_tests.zsh/【MacOS】update_result_tests.zsh` | 非零退出、零退出码明确错误、远端提交核验、Shell 函数环境保留、日志写入、sudo 精确授权、失败 / 部分 / 跳过汇总、未完成组汇总、不询问重试与真实退出状态、Dart 参数适配 |
| `【MacOS】homebrew_network_tests.zsh/【MacOS】homebrew_network_tests.zsh` | 地区优先级、实际 bottle、私有源、持续低速、协议重试、恢复后的最终状态、索引共享、失败索引门禁、API 降级、缓存保留、curl 配置还原 |
| `【MacOS】flutter_gem_tests.zsh/【MacOS】flutter_gem_tests.zsh` | 全局 Flutter 发现、未安装跳过、项目及 FVM 缓存保护、SDK 失败后停止后续动作、doctor 错误、隔离标记查询失败、只读插件、用户 Gem 安装与路径边界 |
| `【MacOS】update_audit_tests.zsh/【MacOS】update_audit_tests.zsh` | 含空格路径、配置写入失败、健康发现、Python 无人值守授权与只读边界、包管理约束、信号退出与私有临时文件回收 |
| `【MacOS】entrypoint_tests.zsh/【MacOS】entrypoint_tests.zsh` | 帮助与旧参数拒绝、启动空回车、非空重问、重定向停止、一次管理员授权、后台授权不足、保活回收、退出码数字配色、下载出口蓝色下划线及普通链接绿色下划线、日志初始化与纯文本输出 |
| [Homebrew 诊断测试](./Tests/【MacOS】brew_diagnostics_tests.zsh/README.md) | doctor 健康警告与执行失败分类、go-task 官方公式及包类型、tap 失败传播 |
| [Android SDK 测试](./Tests/【MacOS】android_sdk_tests.zsh/README.md) | 正式版数值排序与预览排除、定向安装和复检、SDK／JDK 发现、Flutter 工具与许可自愈、超时及失败传播 |
| [Ruby 运行时测试](./Tests/【MacOS】ruby_runtime_tests.zsh/README.md) | PATH 中旧 gem 隔离、相同解释器绑定、缺少 gem 启动器及失败传播 |
| `【MacOS】cocoapods_network_tests.zsh/【MacOS】cocoapods_network_tests.zsh` / `cocoapods_proxy_tests.rb/cocoapods_proxy_tests.rb` | CocoaPods 归属、索引门禁、选源、代理继承、超时与失败保留缓存 |

原生扩展的独立回归命令见 [Ruby 原生扩展](#gem-native-extensions)。隔离回归证明分支和结果判定符合预期；真实受限网络上的整轮更新仍需在目标电脑运行，不能把假命令成功当作 GitHub / GHCR / Flutter 存储已恢复。

## <span id="jobs-toc-heading-17" data-jobs-toc="v2">九、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A([启动 【MacOS】update.command 或终端 update]) --> B{参数是否合法}
    B -->|帮助| C([仅显示帮助 不写日志])
    B -->|其它参数| D([报告参数错误 不开始更新])
    B -->|无参数| E{终端显示自述并等空回车}
    E -->|输入文字或空格| E
    E -->|取消或无交互输入| X([停止更新 保留原日志])
    E -->|空回车| F[启动授权并保活<br/>仅前台 Homebrew 可按需再次请求密码]
    F --> G[按顺序自动维护及准备必要依赖]
    G --> P{当前项为 Dart Pub 缓存且 Dart 可用}
    P -->|是| Q{前台输入任意字符后回车}
    Q -->|是| R[修复 Pub 缓存]
    Q -->|回车、输入结束或后台| S[复用 Pub 缓存]
    R --> H
    S --> H
    P -->|否| H{当前项结果}
    H -->|失败 缺失 认证或权限不足| I[记录未完成 继续其它项]
    H -->|完成| J[记录完成或部分执行]
    I --> K{还有后续项}
    J --> K
    K -->|有| G
    K -->|无| L[汇总结果及日志 不询问重试]
    L --> M{是否全部完成}
    M -->|是| N([成功退出并停止本轮保活])
    M -->|否| O([保留未完成 非零退出并停止本轮保活])
```

`brew` 数组对齐关系：

```mermaid
flowchart TD
    A[【MacOS】install.command: BREW_CASKS] --> B[【MacOS】update.command: BREW_CASKS]
    C[【MacOS】install.command: BREW_FORMULAE] --> D[【MacOS】update.command: BREW_FORMULAE]
    B --> P[按地区实测 Cask 安装包]
    P --> Q[校验可用预取包，交给 Homebrew 复核和升级]
    Q --> N
    D --> E[按地区探测公式包]
    E --> F[按出口优先级取样并比较有效速度]
    F --> G{持续低速或网络中断}
    G -->|是| H[换线后重试当前 brew 命令]
    G -->|否| I[继续当前下载]
    H --> J{前两轮是否都失败}
    J -->|是| K[8 KiB/s 持续 45 秒的末轮保护]
    J -->|否| L[保留结果并继续下一项]
    I --> L
    K --> N{是否成功}
    N -->|是| L
    N -->|否| O[记录失败并保留缓存]
    L --> M[下一项按实际目标选路]
```

**终端配色保护**。Apple Terminal 的两个 `update` 入口沿用窗口原配色，执行期间不查询终端配色。升级完成行以绿色粗体显示。支持完整配色读写的其它交互终端仍可临时使用黑底白字及统一强调色，退出或可捕获中断时恢复。非交互、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景沿用纯文本输出。配色保护启动后若被强制终止（如 `kill -9`），可使用运行时显示的独立恢复入口。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录安装先定位并检查可用 Git，只有在交互终端确需 Apple Command Line Tools 时才打开一次原生安装窗口并持续复检。显式或已有开发目录异常时保留原配置并报告。随后只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

### <span id="jobs-toc-heading-18" data-jobs-toc="v2">Flutter SDK获取与网络</span><!-- jobs-toc:heading-end -->

Flutter SDK首次自举、FVM SDK安装和Flutter维护在获取前探测真实来源并选择当前任务路线，网络失败持续重试，Ctrl+C/终止信号取消。健康缓存可直接使用；run/pub/analyze/build等业务只执行一次。库被source时不下载、不更改父Shell代理或源。Brew Flutter cask通过`brew info --json=v2 --cask flutter`读取真实URL，仅比较连接路线，Brew原URL和SHA校验保留；更新入口继续沿用原双栈回退及结果统计。`update` 只维护已配置的独立全局 Flutter；全部 FVM SDK 缓存与项目绑定保持不变，未安装全局 SDK 时不补装。部署时需携带`scripts/_lib`内的`【MacOS】FlutterSDK网络入口.zsh/`、`【MacOS】FlutterSDK命令适配.sh/`、`【MacOS】FlutterSDK网络选路.zsh/`和`【MacOS】SDK获取重试.zsh/`四个模块目录；每个目录包含同名脚本和配套说明，只复制`【MacOS】update.command`会缺少运行依赖。
