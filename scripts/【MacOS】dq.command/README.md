# <span id="前言">【MacOS】dq.command</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、用途](#jobs-toc-heading-2)
- [二、使用方式](#jobs-toc-heading-3)
- [三、流程](#jobs-toc-heading-4)
- [四、安全边界](#jobs-toc-heading-5)
- [五、日志](#jobs-toc-heading-6)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：38（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

解决新装 App 无法打开、被系统建议移到废纸篓的问题；底层会清理传入路径上的 macOS quarantine 隔离标记。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、用途 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`dq` 是对下面命令的安全包装：

```zsh
xattr -dr com.apple.quarantine "目标路径"
```

它只处理你传入的路径，不会执行 `spctl --master-disable`，也不会全局关闭 Gatekeeper。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、使用方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
dq
dq ~/Downloads/Otty.dmg
dq "~/Downloads/Otty (1).dmg"
dq ~/Downloads/Otty\ \(1\).dmg
dq --open $APPLICATIONS_DIR/Otty.app
dq --dry-run ~/Downloads/Otty.dmg
```

直接输入 `dq` 时，阅读自述并按回车后输入文件路径；可以手动输入，也可以从 Finder 拖入文件、App 或目录后回车。没有输入内容时会继续询问，直到输入路径或按 `Ctrl+C` 取消。

参数说明：

| 参数 | 说明 |
| --- | --- |
| `--open` | 清理隔离标记后调用 `open` 打开目标 |
| `--dry-run` | 只检查并打印结果，不修改文件 |
| `-h` / `--help` | 显示帮助 |

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、流程 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
    A[输入 dq 或 dq 路径] --> B[解析命令参数]
    B --> C{是否已经传入路径}
    C -->|否| D[循环询问路径直到输入]
    C -->|是| E[检查 quarantine 标记]
    D --> E
    E --> F[执行 xattr -dr com.apple.quarantine]
    F --> G{是否传入 --open}
    G -->|是| H[open 打开目标]
    G -->|否| I[输出完成结果]
```

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、安全边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 只对明确传入的路径移除 `com.apple.quarantine`。
- 不提升权限，不请求 `sudo`。
- 不修改 macOS 全局安全策略。
- 只建议对来源可信、你主动下载的软件使用。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、日志 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
$TMPDIR/dq.log
```

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
