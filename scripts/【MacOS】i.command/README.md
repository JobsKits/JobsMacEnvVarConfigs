# 【MacOS】i.command

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、功能](#jobs-toc-heading-2)
- [二、运行](#jobs-toc-heading-3)
- [三、结构约定](#jobs-toc-heading-4)
- [四、流程图](#jobs-toc-heading-5)
- [五、日志文件](#jobs-toc-heading-6)
- [六、常见问题与影响范围](#jobs-toc-heading-7)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：44（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

- 采用 Shell 脚本的原因：Shell 来自 [**macOS**](https://www.apple.com/macos/) 原生系统底层，虽然写法相对繁琐冗杂，但执行效率高，并且不需要额外介入 [**Ruby**](https://www.ruby-lang.org)、[**Python**](https://www.python.org) 等第三方运行环境，因此具备更好的移植性。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

打开所选 [**Xcode**](https://developer.apple.com/xcode/) 对应的模拟器应用：Xcode 27 使用 [**Device Hub**](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub)，旧版使用 Simulator。

| 环境 | 原启动方式 | 当前启动结果 |
| --- | --- | --- |
| Xcode 27 | `open -a Simulator` 查找不存在的旧应用，报无法找到应用 | 定位 Xcode 内的 `Contents/Applications/DeviceHub.app` 并按完整路径打开 |
| 旧版 Xcode | 依赖系统按应用名称定位 | 定位 `Contents/Developer/Applications/Simulator.app` 并按完整路径打开 |

优先遵循 `DEVELOPER_DIR`，未设置时读取 `xcode-select -p`，再检查系统和用户 Applications 中的常见 Xcode 安装目录。显式指定的 `DEVELOPER_DIR` 无效时返回具体错误。默认路径找不到完整 Xcode 时打开 Mac App Store，并在本人授权安装后续行。

该脚本适合 `.command` 双击运行，也可以在终端中执行。启动后的说明展示、依赖检查和核心流程都写在脚本内部。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
./【MacOS】i.command
```

如果已经自行加入 `PATH`，也可以执行：

```zsh
i
i [参数...]
```

`i` 自身只确认一次；从 `list` 进入时，菜单确认仍独立保留。参数原样传给系统 `open -a <已定位的应用路径>`；直接运行 `i` 即可打开。临时指定其它 Xcode 时，可在命令前设置 `DEVELOPER_DIR`，支持 Xcode 应用根目录或 `Contents/Developer` 路径，不修改全局开发目录。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、结构约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行时说明和核心流程已经写在 `【MacOS】i.command` 内部，不依赖同级 `README.md`。

入口负责自述、确认和日志；应用定位及启动由相邻 `../_lib/【MacOS】jobs_session_lib.zsh/【MacOS】jobs_session_lib.zsh` 实现。旧 Flutter 私有入口也复用该实现，移动脚本时需保留相邻私有库。

本 README 只用于源码浏览、维护说明和当前流程说明。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A([启动 【MacOS】i.command])
    B[打印脚本内置自述并等待回车]
    A --> B
    C[加载 JobsMacEnv 私有 session 库]
    B --> C
    D[按所选 Xcode 定位 Device Hub 或 Simulator]
    C --> D
    F{找到应用}
    D --> F
    G[打印完整路径并启动，记录输出与退出码]
    F -->|是| G
    H[按需准备 Xcode 和 iOS Runtime，复检后启动]
    F -->|否| H
    E([结束])
    G --> E
    H --> E
```

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行日志写入系统临时目录中的 `i.log`；优先采用 `TMPDIR`，未设置时回退到系统 `/tmp`。确认后初始化日志，记录选中的应用完整路径及启动错误。日志位置可在终端查询：

```shell
printf '%s/i.log\n' "${TMPDIR:-/tmp}"
```

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、常见问题与影响范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 找不到应用：检查完整 Xcode 是否安装，以及 `DEVELOPER_DIR` 和 `xcode-select -p`；只有 Command Line Tools 无法提供模拟器应用。
- 启动前检查 iOS SDK 和可用的 iOS Runtime。缺项自动获取，自带 Apple 许可和管理员提示由本人处理。[`simios`](../【MacOS】simios.command/README.md) 也可独立体检和更新 Runtime。
- 启动失败：查看日志中的应用路径和 `open` 退出码；脚本保留失败状态，便于菜单和终端排查。
- 工具链通过复检后启动应用。本次开发目录通过进程的 `DEVELOPER_DIR` 传入。Ctrl+C 或输入结束可取消。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
