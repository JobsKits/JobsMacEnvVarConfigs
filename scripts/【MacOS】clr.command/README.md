# 【MacOS】clr.command

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [功能](#jobs-toc-heading-2)
- [命令](#jobs-toc-heading-3)
- [现实结论](#jobs-toc-heading-4)
- [v7 修正](#jobs-toc-heading-5)
- [v8 修正](#jobs-toc-heading-6)
- [看到 ERR\_BLOCKED\_BY\_CLIENT 怎么办](#jobs-toc-heading-7)
- [第一次使用](#jobs-toc-heading-8)
- [常用参数](#jobs-toc-heading-9)
- [边界](#jobs-toc-heading-10)
- [日志](#jobs-toc-heading-11)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：67（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

- 脚本入口使用 macOS 原生 Shell；其中的解析、转换或服务功能需要下述已验证的 Python 运行时。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

> **Python 环境预检**：实际调用 [**Python**](https://www.python.org/) 前使用本文件内嵌的环境预检函数，通过 [**Homebrew**](https://brew.sh/) 管理运行时；脚本可单文件复制运行，不需要旁边的支持目录。终端自述确认后执行 `brew update` 更新本体及公式索引；优先复用达到 `3.11+` 的健康公式。确需安装或修复时，从 Homebrew 目录和稳定版本元数据选择兼容公式，执行后复检。缺失 Homebrew 时强提示选安装路径：精确大写 `YES` 选系统标准目录，其它输入或回车选用户目录；失败停止，不自动换路。必需安装或修复直接回车执行，任意非空输入（含空格）取消。预检不执行全局 `brew upgrade`。
>
> 从 [`list`](../【MacOS】list.command/README.md) 进入并确认后，直接检查实际运行所需的 Python 公式。已就绪即复用，缺失或损坏则定向准备并复检。本分支不额外运行 `brew update` 或要求再次确认 Python 的安装。

清空 Google Chrome 浏览器下载历史，不删除已经下载到本地的真实文件。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">命令 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
clr
```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">现实结论 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

Chrome 没有给普通 macOS 命令行提供稳定的「清空下载历史」接口。坐标点击 `chrome://downloads/` 右上角「全部清除」不稳定；直接改 Chrome `History` 数据库也不能稳定影响正在运行的 Chrome 内存状态。

这一版改为可靠方案：使用一个极小的本地 Chrome 扩展，通过 Chrome `downloads` API 清除下载历史。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">v7 修正 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 不再盲信 `~/.JobsMacEnv/ChromeExtensions/jobs-clear-downloads/extension_id.txt` 里保存的旧扩展 ID。
- 每次运行会先检查 Chrome `Preferences` / `Secure Preferences`，确认扩展仍然存在并处于启用状态。
- 已删除、已禁用、已被 Chrome 屏蔽的旧 ID 会被自动忽略，避免浏览器出现 `ERR_BLOCKED_BY_CLIENT`，但脚本仍误判为“已触发清理”。
- manifest.json 继续使用合法固定 `key`，预期新版扩展 ID 为：`fglcbiaddbchgemaegkjejejikhilpon`。
- 如果 Chrome 扩展页已经显示装好了，但 `clr` 仍识别不到，可手动保存一次扩展 ID。

```zsh
clr --extension-id 扩展卡片里显示的32位ID
```

不要继续硬写旧截图里的 `bceffimgdjebjemfhcfkombngddhmdee`；除非 Chrome 扩展页明确显示这个 ID 仍然存在且已启用。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">v8 修正 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 修复 `zsh` 下 `jobs_clr_read_saved_extension_id: read-only variable: status`。
- 原因是 `status` 是 `zsh` 的只读特殊变量，脚本里不能再 `local status=...`。
- 已改为 `ext_status`，保留扩展 ID 校验逻辑不变。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">看到 ERR_BLOCKED_BY_CLIENT 怎么办 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

这不是下载历史清理成功，而是 Chrome 拦截了扩展内部页面。常见原因：

- `clr` 还在使用旧的扩展 ID，但这个扩展已经被你移除。
- 旧扩展被 Chrome 禁用。
- 本地扩展目录的 manifest 更新后，Chrome 里的旧扩展 ID 已经失效。

处理方式：

```zsh
rm -f ~/.JobsMacEnv/ChromeExtensions/jobs-clear-downloads/extension_id.txt
clr --install-extension
```

然后到 `chrome://extensions/`：

1. 开启「开发者模式」。
2. 移除旧的 `Jobs Clear Chrome Downloads`。
3. 重新「加载已解压的扩展程序」。
4. 选择 `~/.JobsMacEnv/ChromeExtensions/jobs-clear-downloads`。
5. 确认扩展开关处于启用状态。
6. 重新执行 `clr`。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">第一次使用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
clr --install-extension
```

然后按提示操作：

1. 打开 Chrome 的 `chrome://extensions/`
2. 开启右上角「开发者模式」
3. 点击「加载未打包的扩展程序」
4. 选择脚本提示的扩展目录
5. 加载完成后重新执行：

```zsh
clr
```

如果之前加载过旧版且仍不生效，先在 `chrome://extensions/` 移除旧的 `Jobs Clear Chrome Downloads`，再重新加载目录。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">常用参数 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```zsh
clr
clr --install-extension
clr --extension-id 扩展卡片里显示的32位ID
clr --open-only
clr --open
clr --yes
```

说明：

- `clr`：触发下载历史清理。
- `clr --install-extension`：生成并打开本地 Chrome 扩展安装指引。
- `clr --extension-id ID`：手动指定并保存 Chrome 扩展卡片里的 32 位 ID。
- `clr --open-only`：只打开 `chrome://downloads/`，不清理。
- `clr --open`：清理触发后打开 `chrome://downloads/` 查看结果。
- `clr --yes`：跳过回车确认，适合脚本化调用。

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 只清除 Chrome 下载历史。
- 不删除 `~/Downloads` 或其它目录里的真实文件。
- 不退出 Chrome。
- 不备份 Chrome History 数据库。
- 不关闭或替换原来的网页。

## <span id="jobs-toc-heading-11" data-jobs-toc="v2">日志 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
$TMPDIR/clr.log
```

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
