# frun · Flutter Demo 独立运行

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行示例](#usage)
- [二、参数、路径与边界](#parameters)
- [三、SDK、缓存与生命周期](#sdk-and-lifecycle)
  - [3.1、Jobs 双 SDK 工程](#dual-sdk)
  - [3.2、其它工程](#ordinary-sdk)
  - [3.3、终端和日志](#terminal)
- [四、安装、分项管理与验证](#deployment)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：47（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

新开终端输入 `frun`，阅读自述后按回车，再手动输入或把一个 `.dart` 文件拖入终端，回车即运行该 Demo。源码必须有直接 `main` 入口，继续使用它所属的 [**Flutter**](https://flutter.dev/) 工程、依赖、资源及平台宿主，不需要打开 Demo 总目录 App。

## 一、<span id="usage">运行示例</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```shell
frun
# 此时输入 / 拖入文件：/你的工程/lib/demos/某功能/某功能.dart
# 回车运行；Flutter 结束后继续等待下一份源码，q 退出备战状态。

frun '/你的工程/lib/demos/某功能/某功能.dart'
frun -d chrome '/你的工程/lib/demos/某功能/某功能.dart'
frun --yes -d '完整设备ID' '/你的工程/lib/main.dart'
frun -d '完整设备ID' '/你的工程/JobsByPubs/JobsRunnersByPub/example/lib/main.dart'
frun --dry-run '/你的工程/JobsByPubs/JobsRefreshByPub/example/上拉加载&下拉刷新/Refresh.dart'
frun --dry-run '/你的工程/lib/demos/某功能/某功能.dart'
frun '/你的工程/lib/demos/某功能/某功能.dart' -- --release
frun --help
```

未部署短命令时，可从完整 `scripts/` 目录直接执行：

```shell
/bin/zsh './【MacOS】frun.command/【MacOS】frun.command'
```

该相对路径示例以 `scripts/` 为当前位置。入口从实际位置定位相邻 `_lib`，任意工作目录均可调用脚本绝对路径。运行时 `r` 热重载、`R` 热重启、`q` 结束本次 Flutter。备战状态的 `q` 才退出 frun。

## 二、<span id="parameters">参数、路径与边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 输入 | 行为与默认值 |
| --- | --- |
| 无参数 | 回车进入备战循环，提交有效路径即确认启动，运行结束后可换 Demo；空输入或无效目标重新询问 |
| 单个 `.dart` | 先显示目标和所属工程，按回车确认后运行一次 |
| `-d ID` / `--device ID` | 指定完整设备 ID。省略时，Jobs 双 SDK 工程合并两类设备供选择，其它工程沿用 Flutter 的选择器 |
| `--dry-run` / `--check` | 需要明确路径。只校验入口与打印计划，不执行项目脚本、不调用 SDK、不联网、不创建日志 |
| `--yes` | 确认指定目标。非交互执行双 SDK 工程还需 `-d`，无参模式仍需要交互终端 |
| `-- 参数…` | 原样透传 `flutter run` 参数；禁止再次指定 target / device 以免替换用户选中的源码 |
| `-h` / `--help` | 只打印帮助，无业务副作用 |

先接受真实文件路径，再按 zsh 词法解析 Finder 拖入的转义文本；兼容中文、空格、引号、相对路径与 `~/`。每次只能一个文件，不执行输入中的变量替换、命令替换或其它 Shell 表达式。路径按真实文件解析，向上选择最近 `pubspec.yaml`；普通 Dart package、辅助文件和 `part of` 文件明确报错，不跨过其它嵌套 package 找外层宿主。

入口检查是轻量的直接 `main` 声明检查，最终语法与入口合法性由 Dart 编译器决定。Demo 独立运行不等于把任意 helper 文件变成独立 App，也不复制实现或另造 `main`。

## 三、<span id="sdk-and-lifecycle">SDK、缓存与生命周期</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### 3.1、<span id="dual-sdk">Jobs 双 SDK 工程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

主工程的 `pubspec.yaml` 声明 `name: jobs_flutter_base_config`，并在同一根目录提供 `pubspec.ohos.yaml` 与 `Scripts/Tools/flutter.rb/flutter.rb` 时启用。确认后执行工程自带的 [**Ruby**](https://www.ruby-lang.org/) 入口，请只运行可信工程。

`JobsByPubs/Jobs…ByPub` 下的 [**Flutter**](https://flutter.dev/) 包及其 `example` 各自提供两份清单时，共用主工程的 SDK 发现与选择逻辑。运行时传入 `--package` 和相对最近清单的 Dart 入口，使用示例自身的依赖。普通嵌套工程仍独立处理。

| 场景 | 处理方式 |
| --- | --- |
| 已指定 `-d` | 直接交给项目命令 `ruby Scripts/Tools/flutter.rb/flutter.rb run -d 完整设备ID -t 工程内相对路径`，保留额外参数与原始退出码 |
| 自建包示例 | 例如 `run --package JobsRunnersByPub/example -d 完整设备ID -t lib/main.dart`，主工程的 `lib/main.dart` 不会替换示例入口 |
| 未指定设备 | 确认后合并 `stable devices --machine` 和 `hdc list targets`，使用 [**fzf**](https://github.com/junegunn/fzf) 单选。用 ↑ / ↓ 选择，回车确认，← 返回输入或确认页，跳过确认时左键取消。Esc 或 Ctrl+C退出 |
| 刷新设备 | 即使设备为零也可刷新。直接复用已准备的官方 SDK 与项目的 `hdc` 检测，清除上次列表，不安装或启动模拟器 |
| 鸿蒙 | 完整 ID 命中 `hdc` 时，使用项目核验的最新鸿蒙适配版及其独立工程副本，按相对路径运行同一份入口 |
| 其它平台 | 项目核验官方最新 stable，使用原工程。脚本本身不改全局 [**FVM**](https://fvm.app/) 默认版本 |

项目入口会联网核验版本，按需准备 SDK、依赖和构建缓存。无法枚举设备、SDK 校验失败或项目命令失败时停止该次运行，不再走通用 SDK 准备流程。使用 `--dry-run` 只展示计划，不能证明设备在线或已安装最新版。

### 3.2、<span id="ordinary-sdk">其它工程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

1、优先所属工程 / 上级配置的 `.fvm/flutter_sdk/bin/flutter`；FVM 配置存在但链接不可用时，自动准备 FVM 及该工程声明的 SDK，版本复检通过后使用 `fvm flutter`。

2、没有 FVM 绑定时优先复用通过体检的 Flutter，缺失才自动准备。普通运行不升级健康 SDK 或重绑频道。

3、实际运行复用随包 `_lib/【MacOS】FlutterSDK命令适配.sh/` 与相邻 SDK 网络模块；沿用其缺失组件补齐、下载前选路和取消策略。不额外运行 `clean`、`pub get` 或更新工程依赖命令；`flutter run` 自身仍可能解析依赖、下载平台组件、构建和写入工程缓存。

### 3.3、<span id="terminal">终端和日志</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

Flutter 的输入输出直接连接当前终端，热重载按键交由运行目标接收。运行时的独立日志位于系统临时目录 `frun.XXXXXXXX`，只记录调度信息及退出码。Flutter 全量输出直接显示于终端。失败退出码保留，`Ctrl+C` 取消。frun 本身不驻留后台，不持久化所选目标或设备。

当前终端采用内嵌保护保存临时配色，退出按可验证快照恢复。非 TTY、`NO_COLOR` 或不支持的终端保持纯文本。不会修改用户默认 Profile 或全局 Shell 配置。

## 四、<span id="deployment">安装、分项管理与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[环境同步入口](../../【MacOS】install.command/README.md)部署完整命令包和 `~/.local/bin/frun` 转发器；[分项管理后端](../../安装面板/【MacOS】环境管理后端.command/README.md)通过 `cmd-frun` 独立选择并按原有收据撤回。`list` 中的 Flutter Demo 与终端函数均调用同一包；分发时保留相邻 `_lib` SDK 资源，不能单独把真实脚本复制到 `bin/`。

双 SDK 隔离验证已覆盖设备选择、参数透传和嵌套工程。源码、终端验证、本机部署与真实 Demo 编译的范围见[独立运行验收](../../.项目相关报告/Flutter-Demo终端独立运行.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
