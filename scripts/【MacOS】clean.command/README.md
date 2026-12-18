# `【MacOS】clean.command`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、功能](#jobs-toc-heading-2)
- [二、运行](#jobs-toc-heading-3)
- [三、结构约定](#jobs-toc-heading-4)
- [四、失效 App 图标清理边界](#jobs-toc-heading-5)
- [五、iOS 模拟器残留登记](#simulator-orphans)
- [六、流程图](#jobs-toc-heading-7)
- [七、日志文件](#jobs-toc-heading-8)
- [八、风险说明](#jobs-toc-heading-9)
- [九、隔离验证](#validation)
- [十、终端与双端右键清理联动](#context-menu-symmetry)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

- 采用 Shell 脚本的原因：Shell 来自 [**macOS**](https://www.apple.com/macos/) 原生系统底层，虽然写法相对繁琐冗杂，但执行效率高，并且不需要额外介入 [**Ruby**](https://www.ruby-lang.org)、[**Python**](https://www.python.org) 等第三方运行环境，因此具备更好的移植性。

Homebrew 发现和健康检查封装在当前脚本内部，不依赖外置模块。仅复用能通过 `--version` 和真实前缀检查的已有安装；缺失或损坏时跳过对应的可选能力，不安装或升级管理器。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

启动后用绿色列出清理对象、风险和日志。按空回车进入阶段选择，再按回车扫描 Xcode 六组。Finder 磁盘菜单和终端 `clean` 采用相同的清理流程。无须退出 Xcode、`xcodebuild` 或 iOS 模拟器。预览先按实际磁盘占用统计候选，只为选中的项目生成清理前复检清单。单个模拟器设备集查询失败时，其它已扫描分组仍可选择。Device Support、Simulators、SwiftUI Previews、DerivedData、Archives、Caches 分组使用 fzf，选完后查看准确范围，回车确认。左方向键 `←` 返回重选。Xcode 阶段使用系统文件锁串行执行，进程退出后自动释放，无法确认身份的旧锁保留。常规步骤在开发阶段后独立确认。

预览分别显示可清理数量和受保护设备数量。正在运行或切换状态的设备按分组列出名称、UUID 和当前状态，由脚本保留。出现这些设备时，默认按回车沿用本次扫描。若要把其中某台列入候选，先手动关闭该设备，再输入 `R` 或 `r` 后回车重新扫描六组。可以重复扫描，脚本不会主动关闭模拟器。六组都没有选中项目时，明确显示本阶段没有执行清理。

- 清空 zsh 历史和 `zsh_sessions` 残留。
- 将 Spotlight 已收录的 iPhone、Apple TV、Apple Watch 和 Apple Vision 构建 App 移入废纸篓，从文件源头清理带禁止标记、无法在 [**macOS**](https://www.apple.com/macos/) 打开的图标。
- 定向注销 `LaunchServices` 中的非 macOS 构建 App 和 iOS Simulator App 记录。
- 在前置 Simulators 组列出 CoreSimulator 中目录或 `device.plist` 已缺失的登记，选定后备份残留数据并按 UUID 注销；后续常规步骤不补清跳过或未选的设备。
- 检测到 [**Homebrew**](https://brew.sh/) 时执行 `brew cleanup`。
- 枚举当前用户 `Library/Caches` 的实际候选，明确勾选、预检并核对最终范围后才清理，保留未选项和根目录。

开发分组扫描当前用户的 Xcode、CoreSimulator 数据及指定缓存和日志。

| 分组 | 候选与处理 |
| --- | --- |
| Device Support | Xcode 的 iOS／watchOS／tvOS／macOS／visionOS DeviceSupport 版本子项，确认后移除，后续调试可能重新准备。 |
| Simulators | 已关机的完整设备与实体缺失的残留登记。选定后按 UUID 复检，只注销仍处于关机状态的设备。共享 Runtime 保留。 |
| SwiftUI Previews | `Xcode/UserData/Previews/Simulator Devices` 的预览设备，使用其独立设备集。 |
| DerivedData | `Xcode/DerivedData` 的实际子项，后续构建／索引可能重建。 |
| Archives | `Xcode/Archives` 的具体归档，可恢复地移入私有废纸篓目录；未清空废纸篓前不计为立即释放容量。 |
| Caches | CoreSimulator dyld 子项、模拟器日志和 Xcode 服务的下载及测试报告缓存。 |

fzf 默认聚焦首行，用 ↑／↓／Tab 移动。在「全选」行按回车或空格，直接提交整组。普通项按回车只勾选或取消，按空格只提交已勾选项。没有勾选时，空格提交当前行。每组还可跳过，Esc／← 中止整个运行。全部选择结束后展示精确清单，**回车确认清理，任意非空字符加回车跳过 Xcode 清理并进入常规流程**；EOF／`Ctrl+C` 中止整个运行。未选的受管设备、Xcode 专属缓存和构建输出按原范围保留。请先完成所选工程正在进行的构建、测试或调试。路径或内容变化、链接或读取异常时，脚本保留对应内容并报告。普通失败后可继续其它阶段，最终保留失败退出码。

进入常规阶段前可选清理 Android 模拟器缓存和鸿蒙模拟器日志。Android 只处理已关机、没有已保存快照且登记可核对的 AVD 默认缓存镜像 `cache.img` 与 `cache.img.qcow2`。鸿蒙通过已安装的 DevEco Emulator 枚举，候选限于已关机实例的专用日志目录内的日志文件。发现对应环境才显示扫描提示。每组可跳过，选中后会显示完整路径，须单独确认，按 `←` 可返回重选。模拟器实例、已安装应用、用户数据、快照、自定义缓存，以及 SDK 与系统镜像均保留。[Android Emulator 命令行](https://developer.android.com/studio/run/emulator-commandline) · [DevEco Emulator 命令行](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-command-line/)

检测到多个 DevEco Emulator 时，可全选或勾选具体安装路径。使用 `HARMONY_EMULATOR_BIN` 指定工具时直接扫描该来源。每个候选的扫描与清理前复核均使用其原来源，同一个日志路径只保留一份。

DevEco 来源列表、Android 缓存列表与鸿蒙日志列表都把「全选」放在第一行并默认聚焦，「跳过」放在第二行。用方向键或 Tab 移动。在「全选」行按回车或空格，直接提交整组。普通项按回车只勾选或取消，按空格只提交已勾选项。没有勾选时，空格提交当前行。选择全选后使用本次完整候选，搜索仅用于定位。按 `←` 逐页返回本组实际显示过的上一页。最终范围确认返回候选列表，多来源的候选列表返回来源列表。只有一个来源时，候选列表直接返回扫描提示。清理前仍须查看准确路径并单独按回车确认，清理期间提前输入的文字或回车不会传给下一阶段。

在「开发构建产物及可重建依赖」提示输入 `s` 后回车，以路径、占用和分组选择。直接回车跳过。以下候选在独立确认后处理：

| 来源 | 范围 |
| --- | --- |
| iOS／SwiftPM | 可核对的工程构建目录、本地 DerivedData 和 SwiftPM `.build`，以及共享下载／制品缓存。 |
| Android／Flutter | Gradle 构建和指定共享缓存，Flutter 的 `.dart_tool`、构建输出和平台临时目录。保留归档及 IPA，保留 SDK、模拟器数据和签名材料。 |
| React Native 与前端 | 有项目描述和依赖锁文件的 `node_modules`，以及 npm 下载缓存。Metro 仅扫描位于用户目录中的临时缓存。 |
| npm 清理残留 | 上次清理留下的缓存内容和索引，与当前下载缓存分别选择。 |
| Dart／CocoaPods | Dart 公共源的可重新下载缓存和 CocoaPods 下载缓存，工程内的 Pods 和 Dart 私有源缓存保留。 |

默认扫描用户目录中的 `Documents/GitHub`、`Developer`、`Projects`、`Code`、`src` 与 `AndroidStudioProjects`，每个目录下最多七层。`JOBS_CLEAN_PROJECT_ROOTS` 可提供换行分隔的用户目录内绝对路径，替换默认工程根。工程候选须被 Git 忽略且无已跟踪文件。扫描发现 IPA、归档、签名材料或独立 Git 仓时，会列出原因并排除整个候选，正常保护不计为失败。通过扫描后再发生变化或检查失败时，保留该目录并报告未完成。进程正在使用的目录也会保留。清理依赖后可能需要联网和原包源权限重新下载。

**移植到其他电脑**　`jobs_clean_run_stages` 中只有一处 `jobs_clean_collect_private_paths "$@"`。注释这行即可关闭 `~/Documents/GitHub` 和 `~/Library/Application Support/JobsHarmonySimulator` 的探测。函数会跳过缺失、无权访问或不安全的路径，不创建目录。通用工程目录仍可用，显式指定的工程根目录或模拟器工具位置优先。

- **npm 清理残留**单独成组。即使 `_cacache` 已消失，也检查 `~/.npm` 和 `npm_config_cache`／`NPM_CONFIG_CACHE` 指定的用户目录。仅列出当前用户拥有、权限为 `700`、名称为 `.JobsXcodeClean.` 加八位英数字的目录。其内只能有 `payload` 和符合 `content-v2/sha512` 或 `index-v5` 层级的缓存，至少含一个散列文件。系统 Perl 负责核对路径及文件类型。新下载缓存与历史残留可分别选择。
- **管理员删除**仅适用于选中的 Xcode 普通目录、开发构建产物与依赖缓存。目录本身或子目录属于 `root`、非空且当前用户无法写入时，脚本在最终确认后另列路径。核对后输入大写 `YES`，按系统提示完成 `sudo` 认证。回车或其他输入保留这些项目，输入结束或 `Ctrl+C` 中止。确认范围仅本轮有效。常规缓存、归档、模拟器、只读预览和普通失败重试均不提权。
- 管理员操作前复核目录身份与内容。链接、特殊文件、其他用户的文件或无法完整检查的目录均保留。只在私有隔离目录中删除已复核的 `payload`，不会修改权限或属主。认证失败时不移动目标。删除中断时，旧残留仍在原处，新隔离的剩余内容在原路径未被占用且身份一致时移回，否则报告隔离路径。已删除内容无法恢复。复核清单和操作记录见本轮日志目录的 `sudo-selected.txt` 与 `action.log`。

`clean --scan-developer` 仅列出开发构建与依赖候选、估计占用及用时，不进入清理确认页。已归档内容移入废纸篓时，容量仍由当前磁盘保留。

检测到 Homebrew 时以关闭自动更新的方式执行 `brew cleanup`，沿用本机已有的 tap 信任设置。

该脚本适合 `.command` 双击运行，也可以在终端中执行。启动后的说明展示、依赖检查和核心流程都写在脚本内部。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
./【MacOS】clean.command
```

如果已经自行加入 `PATH`，也可以执行：

```zsh
clean
clean --scan-developer
clean --help
```

首屏按空回车继续，输入文字或空格后重新等待。`Ctrl+C`、输入结束或缺少交互终端会取消，确认前不进入 Xcode 检查或扫描。随后在开发分组提示按回车才进入检查、扫描和选择，输入任意字符后回车可跳过。该阶段需要已有健康的 fzf，缺失或不健康时保留开发数据并报告阶段失败。开发阶段完成、明确跳过或普通失败后，查看常规范围说明并单独按回车确认。只有已选、预检通过并核对最终范围的用户缓存候选才直接删除，不经过废纸篓。

常规清理出现失败时，显示未完成步骤和日志位置。还有可重试步骤时，**回车继续重试，任意非空输入加回车停止**。每轮仅重试仍可重试的常规步骤，已成功步骤不再重复。重试沿用路径、身份和备份检查，不自动提权或修改权限，权限问题未解决时仍可能失败。非空输入停止后返回失败状态；EOF／`Ctrl+C` 取消，不将读取失败当成回车。前置 Xcode 分组不纳入常规重试循环；其普通失败不会阻断常规清理，也不会被常规成功覆盖或清屏抹去。跨阶段汇总明确标记各阶段的退出码。

最终核对页用回车确认、左方向键返回。误按上、下、右方向键时留在核对页。Esc、Ctrl+C、Ctrl+D 或输入结束会显示取消原因。已选 DerivedData 在执行前发生内容或元数据变化时，脚本自动重新核对仍为同一目录的项目。看到最新范围和「继续清理以上 DerivedData？」后，按回车继续清理一次，输入任意字符再按回车则保留。复核期间提前键入的内容不会作为确认。被替换、再次复检仍有变化或选择保留的目录计为未完成。常规清理退出码单独显示。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、结构约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行时说明和核心流程已经写在 `【MacOS】clean.command` 内部，不依赖同级 `README.md`。

本 README 只用于源码浏览、维护说明和当前流程说明。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、失效 App 图标清理边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 只移动 Spotlight 已收录、位于当前用户目录内、且路径符合 Xcode `Build/Products` / `build` 输出特征的 iPhone、Apple TV、Apple Watch 和 Apple Vision `.app`。
- 构建 App 不直接删除，而是按原绝对路径结构移入废纸篓中的 `JobsClean-DevelopmentApps-*` 目录，可手动恢复；也可以通过 Xcode / Flutter 重新构建。
- 正常 `CoreSimulator` 设备容器中的 App 只注销 `LaunchServices` 记录，不移动实体；实体已缺失的设备按[残留登记规则](#simulator-orphans)另行备份并注销，`Applications` 里的正常 App 始终排除。
- 完成后会短暂重启 `Spotlight`、`corespotlightd`、`sharedfilelistd` 和 `Dock`，图标列表会重新加载，Dock 可能闪烁一次。
- 后续重新运行 Xcode 或 Simulator 时，开发 App 可能被系统再次登记；再次执行 `clean` 即可清理。

## 五、<span id="simulator-orphans">iOS 模拟器残留登记</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

第三方清理工具直接移除模拟器文件后，CoreSimulator 服务仍可能列出原设备。这里的“残留”是系统设备登记，不是普通文件快捷方式；脚本通过当前 Xcode 的 `simctl` 注销，避免只删磁盘文件后留下失配记录。

残留登记纳入前置 Simulators 组，与正常设备一同供单选／多选；没有选择该阶段或该设备时保留登记，后续常规清理不自主注销。

- 只处理当前用户默认 `Library/Developer/CoreSimulator/Devices` 设备集中的 iOS 设备，先校验 JSON、UUID、状态和精确 `dataPath`。
- 设备目录或 `device.plist` 缺失时识别为残留登记。正在运行或状态过渡中的设备保留。执行前再次读取设备集，目录恢复、状态变化或查询失败时保留。
- 在 `$HOME/.Trash/JobsClean-SimulatorOrphans-*` 保存原设备清单。仍存在的设备目录先备份并逐项比较，删除前再次确认数据未变化。备份仅保存清理前仍存在的内容。
- 逐个执行 `simctl --set <默认设备集> delete <UUID>`，并确认该 UUID 已从新清单消失。共享 Runtime 保留。
- 未安装可用的 Xcode `simctl` 时跳过。单次系统调用限时 30 秒；注销失败、查询异常或备份校验失败会进入日志，并使 `clean` 最终返回非零状态，原有其它清理步骤继续执行。

Device Hub 中看不到设备时，也要检查过滤器是否为 `All Devices` / `Simulators`，并展开设备分组；“仅真机”会隐藏模拟器，界面空白不代表磁盘或系统登记已清空。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A([启动 【MacOS】clean.command])
    Intro[显示绿色清理说明并等待空回车]
    X{是否进入开发分组}
    A --> Intro
    Intro -->|回车| X
    Intro -->|非空输入| Intro
    Intro -->|输入结束或Ctrl+C| Z
    X -->|回车| Scan[扫描六组并分别显示可清理项与受保护设备]
    Scan --> Protected{有受保护的模拟器设备}
    Protected -->|有| Rescan{沿用本次扫描或重新扫描}
    Rescan -->|手动关闭设备后输入 R 并回车| Scan
    Rescan -->|回车沿用本次扫描| P[用 fzf 选择可清理项]
    Rescan -->|EOF 或 Ctrl+C| Z
    Protected -->|无| P
    X -->|EOF或Ctrl+C| Z
    P --> Q{生成所选清单并确认}
    P -->|没有选中项目| Simulators
    Q -->|左方向键| P
    Q -->|回车| R[复检所选项并执行清理]
    Q -->|任意非空字符加回车| Simulators
    Q -->|EOF或Ctrl+C| Z([取消整个运行])
    X -->|任意输入加回车| Simulators[按需扫描并独立确认 Android 缓存和鸿蒙日志]
    R --> Simulators
    Scan -->|普通失败| Simulators
    P -->|Esc或左方向键| Z
    Simulators --> Dev[按需扫描并独立确认开发构建与依赖]
    Dev -->|已选项含 root 目录| Admin[列出需 sudo 的项目，输入 YES 授权，默认保留]
    Admin --> B
    Dev --> B[显示常规清理范围并等待独立确认]
    Simulators -->|取消整轮| Z
    C[清理 zsh 历史]
    B -->|回车确认| C
    B -->|非空输入、输入结束或Ctrl+C| Z
    D[清理 zsh_sessions 残留]
    C --> D
    E[将 Spotlight 收录的非 macOS 构建 App 移入废纸篓]
    D --> E
    S[核对失效模拟器归前置选择处理，不补清未选项]
    E --> S
    F[注销开发 App 并回收 LaunchServices 失效记录]
    S --> F
    G[刷新 Spotlight 和 Dock]
    F --> G
    H[检测 Homebrew]
    G --> H
    I[存在 brew 时执行 brew cleanup]
    H --> I
    J[选择并预检用户缓存，仅处理已确认范围]
    I --> J
    K([汇总 Xcode、模拟器、开发构建与依赖及常规阶段结果后结束])
    J --> L{常规步骤是否全部完成}
    L -->|是| K
    L -->|否| M[列出失败步骤和日志]
    M --> N{是否继续重试}
    N -->|回车| O[仅重试仍失败步骤并追加日志]
    O --> L
    N -->|非空输入或取消| V([保留失败状态并结束])
```

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">七、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

常规清理确认后才在系统临时目录通过 `mktemp` 创建本轮独立私有日志；模板的随机段 `X` 放在末尾，实际路径由终端打印。每次运行使用不同文件，避免覆盖或混入其它清理进程的记录；创建失败时停止常规阶段，不继续执行清理。

模拟器扫描与逐设备复检 JSON 保存在日志中打印的系统临时目录 `JobsClean-SimulatorScan.*`；有注销候选时，原清单与残留目录备份保存在前述废纸篓目录。

常规清理的重试轮次、失败步骤、退出码和停止原因追加到本轮同一日志，不因重试清空前面的错误。

删除、移动、备份或查询命令的具体错误同时打印到终端并写日志，例如 `Permission denied`（权限不足）及其对应路径。JSON／NUL 清单等机器输出单独保存，终端只展示诊断，不将错误文字混入候选数据。Xcode 动作失败或取消时显示该动作本次追加的详细日志，不重复回放此前错误。命令失败及取消保留原退出码，日志写入失败也不能冒充成功。

常规阶段发生失败并重试后，即使最终成功，也不清除本轮已显示的失败原因，便于在终端回看。

用户缓存先完整枚举，默认光标在「全选」，下一行可跳过。在「全选」行按回车或空格，直接提交整组。普通项按回车只勾选或取消，按空格只提交已勾选项。没有勾选时，空格提交当前行。随后展示最终准确范围并确认。通用预检按实际内容和权限判断，包含开发依赖／源码标记、只读内容、符号链接、异盘或无法在扫描预算内完整检查的候选整体保留，不依赖用户名、仓库位置或某个开发环境目录名。重试仍以首次确认的快照为准。已确认的缓存出现新增成员、同名重建、内容改变或无法复核时，保留剩余内容，从本轮的重试清单移除并保持未完成状态。可重试的其它步骤仍继续，最后返回非零。需要再次处理已保留缓存时，重新运行 `clean`，选择并确认当前范围。首次缓存枚举未完成时不扩大扫描。Homebrew 失败步骤仍按其自身 `cleanup` 策略重试。

确认清单会排除当前用户正在使用的缓存，执行前再次核对占用情况。只有全部名称都在同一候选内的硬链接才参与清理。每删一个名称，都要核对文件身份、大小、修改时间和剩余链接数。确认后出现占用、成员替换或改写时，保留剩余内容并报告未完成，不再提示直接重试。

用户缓存选择器使用 `↑↓`／`Tab` 导航。按回车或空格提交全选时，会展开本轮完整候选，搜索不缩小全选范围。搜索无匹配且无勾选时 Space 留在菜单，取消或失败不产生候选。通过预检的准确清单再次展示，左方向键 `←` 返回缓存列表重新选择，回车确认删除，非空输入加回车跳过，EOF／取消停止。单候选扫描预算为 10,000 项、64 层及操作间 5 秒检查；超过或检查不完整即保留，不承诺抢占单次阻塞的系统 I/O。标记如 `go.mod`、`package.json`、`pyvenv.cfg`、`package.xml` 会触发整候选保护；这是一项保守保护，用户仍应核对所选目录的实际用途。实际删除只逐个处理授权快照中的原成员，目录仅在空时移除，不再次对当前树递归全删。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">八、风险说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- zsh 历史会被清空，无法从脚本自动恢复。
- 只有已明确选择、预检通过并确认的缓存候选才直接删除，应用后续可能重新生成缓存；`Library`／`Caches` 符号链接入口和子树符号链接均保留，不沿链接清理其它目录。
- 常规用户缓存中的开发依赖、只读或检查不完整等保护项会解释原因并保留，不进入删除失败重试队列。实际删除仍可能因系统隐私保护或并发变化失败，错误同时打印并落盘，不使用 `sudo` 或修改权限强删。
- 非 macOS 构建 `.app` 会离开原构建目录；它们属于可重新生成的构建产物，可从废纸篓恢复或重新构建。
- LaunchServices 只注销符合开发输出路径特征的非 macOS App，不使用全局 `-kill` 重建，避免扰动正常 App 的打开方式关联。
- 注销实体已缺失的模拟器会移除其设备登记；残留数据只有备份成功后才删除。正常设备、真机和共享 Runtime 保留，清空废纸篓前请自行核对备份。

## 九、<span id="validation">隔离验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录运行[模拟器登记回归](./Tests/【MacOS】SimulatorOrphanTests.zsh/README.md)：

```shell
/bin/zsh './Tests/【MacOS】SimulatorOrphanTests.zsh/【MacOS】SimulatorOrphanTests.zsh'
```

用例使用临时 HOME、合成 JSON 和假 `simctl`，覆盖完整设备保留、残留登记注销、关闭失败／超时后的精确注销、卡在 `Shutting Down`、残留数据保护、备份失败、并发恢复、工具假成功、权限与软链接、取消、幂等及失败传播；不会执行真实 `clean` 的缓存／历史清理，也不会变更真实设备和 Runtime。这些测试不代表真实 CoreSimulator 服务端到端验收。

六组选择和并发保护另由[双端 Mac Xcode 阶段回归](../../../../OS@Extension/MacOS@Extension/【MacOS】磁盘空间总览（附：磁盘清理）/Tests/XcodeCleanupTests.rb/README.md)验证：临时 HOME、假系统接口及真实 fzf 按键夹具，核对原终端与右键脚本的内联块一致；不执行真实清理。后续修改需同步该回归和两端菜单对应检查，不能只验证一处函数。

[通用缓存范围回归](./Tests/CacheScopeTests.rb/README.md)使用不含个人环境目录名的临时 HOME、中文空格路径、普通缓存和合成依赖树，验证显式选择、保护标记、权限、预算、并发新增／改写、失败重试与取消；真实 fzf 仅连接临时夹具，不运行真实用户清理。

常规失败重试由[双入口清理回归](../../../../OS@Extension/MacOS@Extension/【MacOS】磁盘空间总览（附：磁盘清理）/Tests/DiskCleanupTests.rb/README.md)使用真实 PTY 和假命令验证，覆盖多轮失败队列缩减、成功步骤不重跑、非空／EOF／取消、日志保留、缓存原候选与身份保护，以及重试变更后的应用列表刷新；该重试用例已分别针对原终端与右键源码运行，不代表真实数据清理验收。

交互终端把完整询问提示显示为红色粗体，并在读取输入前复位。普通输出中的 URL 显示为绿色下划线。纯文本模式和落盘日志保留可读文字。格式化进程使用 UTF-8，调用者的语言环境照常保留。非交互、`NO_COLOR`（含空值）、`TERM=dumb` 和 Sourcetree 使用纯文本。详见[提示样式隔离回归](./Tests/PromptStyleTests.rb/README.md)。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

## 十、<span id="context-menu-symmetry">终端与双端右键清理联动</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本终端入口与 [macOS 右键清理](../../../../OS@Extension/MacOS@Extension/【MacOS】磁盘空间总览（附：磁盘清理）/README.md)、[WindowsOS 右键清理](../../../../OS@Extension/WindowsOS@Extension/【WindowsOS】磁盘剩余空间/README.md) 按同一功能清单对称维护。这里新增、删除或调整清理功能、范围、默认值、保护及失败处理时，同一任务必须同步两端右键版的独立代码、内置说明、README 和隔离验证，不能只更新其中一处。

三处各自携带完整实现，运行时不相互引用；平台专属能力按可核实的本地等价项或明确差异处理，不用无效占位宣称支持。当前功能映射、入口代码和验证边界集中在[磁盘空间信息资产盘点](../../../../项目相关报告/磁盘空间信息资产盘点.md)。仅右键宿主通信等入口差异不改变原终端版清理语义，验证仍使用隔离夹具，不自动执行真实清理或安装。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
