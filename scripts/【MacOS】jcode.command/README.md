# 【MacOS】jcode.command

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、使用示例与程序查找](#%E4%BD%BF%E7%94%A8%E7%A4%BA%E4%BE%8B%E4%B8%8E%E7%A8%8B%E5%BA%8F%E6%9F%A5%E6%89%BE)
- [二、终端配色与下载](#%E7%BB%88%E7%AB%AF%E9%85%8D%E8%89%B2%E4%B8%8E%E4%B8%8B%E8%BD%BD)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：16（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

用 JobsMacEnv 的 `jcode` 查找并启动 VS Code。原生 `code` 由当前 Shell 的 PATH 解析。

## 一、<span id="使用示例与程序查找">使用示例与程序查找</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```zsh
jcode .
jcode pubspec.yaml
```

脚本会在常用位置查找 [**Visual Studio Code**](https://code.visualstudio.com/) 自带的官方 CLI，并实际执行 `--version` 检查：

- `$APPLICATIONS_DIR/Visual Studio Code.app/Contents/Resources/app/bin/code`
- `$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code`
- `/opt/homebrew/bin/code` 或 `/usr/local/bin/code`
- 当前 `PATH` 中的 `code`

如果 VS Code 放在非标准目录，脚本会按 Bundle ID 通过 Spotlight 查找。通过 [`list` 的“VS Code”入口](../【MacOS】list.command/README.md)确认后，缺少可运行的 CLI 时会用 [**Homebrew**](https://brew.sh/) 安装或修复 `visual-studio-code`，再复检并打开目标。直接运行 `jcode` 使用现有 CLI，缺失时可进入上述菜单准备。

## 二、<span id="终端配色与下载">终端配色与下载</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
