# `jshot` 网页整页截图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、启动与保存](#jobs-toc-heading-2)
  - [1.1、使用已打开的 Chrome 标签页](#jshot-existing-tab)
- [二、浏览器与依赖](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：36（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

从终端粘贴浏览器地址或拖入本地文件，将浏览器呈现的完整滚动内容保存成一张 PNG 长图。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、启动与保存</span><!-- jobs-toc:heading-end -->

交互终端先展示绿色自述，按回车后选择截图目标。输入文字或空格后会再次等候回车。

```zsh
jshot
```

- 也可以在 `list` 中选择「网页整页截图」，或直接运行[同目录入口](./【MacOS】jshot.command)。
- 每次保存成功后，直接粘贴下一页地址或拖入另一个文件。自述只确认一次，每页重新选择截图方式和保存位置。启动时指定的模式对后续页面继续生效。按 `Ctrl+C` 结束。
- 浏览器地址可直接粘贴，例如 `https://example.com`、`file:///tmp/AccessQR/index.html`、`data:text/html,<h1>截图示例</h1>` 或 `chrome://settings`。输入 `example.com` 时默认使用 HTTPS。本地 HTTP 服务请写明协议和端口，例如 `http://localhost:3000`。
- 本地文件可以直接输入或从 Finder 拖入。支持带空格、中文等字符的路径，也可以输入当前目录下的相对路径，例如 `./访问页面/index.html`。空输入或无法识别的格式会留在目标提示。
- 确认目标后，终端使用 [**fzf**](https://formulae.brew.sh/formula/fzf) 选择截图方式。按 Esc 或 Ctrl+C 可取消。默认「不展开（保留网页原样）」，从独立浏览器打开目标。选「展开折叠内容（使用已打开的 Chrome 标签页）」可保留该标签页的登录状态和当前页面内容，将原生 HTML `<details>` 的内容一并截入长图。需要新会话时可选「在独立浏览器中展开折叠内容」。[使用已打开的 Chrome 标签页](#jshot-existing-tab)
- 如需在独立浏览器里登录或手动打开页面，可选「在浏览器登录或调整页面后截图」，也可直接运行 `jshot --interactive`。如需从浏览器地址栏操作，可输入 `about:blank` 开启空白页。在脚本打开的原标签页内完成操作，确认内容已显示，再回终端按回车截图。关闭该标签页或按 `Ctrl+C` 取消。显式传入 `--interactive --expand-details` 可在确认后展开原生折叠项。
- 网页导航遇到 HTTPS 证书错误时，交互终端会显示目标地址和浏览器错误码。确认站点可信后直接按回车，`jshot` 会在本次独立浏览器会话中临时忽略证书错误，并重新打开网页。按 `Ctrl+C` 取消。浏览器确认模式仍在页面就绪后另行确认截图。
- 在 fzf 中按左方向键回到目标输入，按 `Esc` 或 `Ctrl+C` 取消。在保存位置按左方向键回到截图模式。指定 `jshot --expand-details` 可在独立浏览器中展开并跳过 fzf。管道输入只处理一个目标和保存位置，默认在独立浏览器中保留网页原样。
- 保存位置直接回车使用当前用户的 macOS 系统桌面。输入或拖入现有目录时，文件名自动生成。也可以手输完整路径指定一个新 `.png` 文件。目标已存在或目录不可写时会重新询问。
- 每页完成时终端显示保存路径和图片尺寸。同一次运行共用系统临时目录下的一份 `jshot.log.XXXXXXXX` 日志。

### 1.1、<span id="jshot-existing-tab">使用已打开的 Chrome 标签页</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 在 Chrome 144 或更高版本中打开目标网页，准备好登录、筛选和展示状态，再从该标签页地址栏复制完整地址。[Chrome 连接现有会话说明](https://developer.chrome.com/docs/devtools/agents/get-started/configuration/#automatic-connection-chrome-144)
- 运行 `jshot`，粘贴完整地址，选「展开折叠内容（使用已打开的 Chrome 标签页）」并确认保存位置。Chrome 弹出连接请求时点击「允许」。
- 交互运行时，远程调试尚未启用或首次连接失败，脚本会在 Google Chrome 打开 `chrome://inspect/#remote-debugging`，每轮尝试打开一次。如果未能自动打开，可在 Chrome 地址栏粘贴该地址。请在设置页手动开启远程调试，并在 Chrome 弹出连接请求时点击「允许」。
- 回终端按回车重新检查，仍未启用就再次提示。连接未获允许或超时时，也可按回车重新连接。获得授权后继续原标签页截图，按 `Ctrl+C` 取消。非交互运行遇到未启用或连接失败时直接在终端报错。
- 也可运行 `jshot --current-tab --expand-details` 跳过截图模式菜单。只指定 `jshot --current-tab` 时，按该标签页当前的折叠状态截图。若网页使用自定义折叠控件，可以先在目标标签页手动调整。
- 完整地址唯一匹配时直接截图，带查询参数或片段的地址请原样粘贴。交互运行中找不到完整匹配或有多个匹配时，fzf 列出相同主机名的已打开标签页，界面隐藏查询参数和片段的值。选择目标会按其实际地址截图，无需重新加载。也可先调整 Chrome 标签页，再选「重新查找标签页」。按 `Esc` 或 `Ctrl+C` 取消。非交互运行须有唯一的完整匹配，否则报错。
- 没有完整匹配时，可选「从其他已打开的网页选择」，再手动选中另一个主机名的 HTTP 或 HTTPS 标签页。此列表也会隐藏查询参数和片段的值，确认所选标签页后才截图。
- 没有完整匹配时，也可选「在当前 Chrome 打开输入地址」。脚本会在已授权的 Chrome 会话中新开标签页。等页面跳转完毕、显示所需内容，再回终端按回车截图。
- 截图使用所选标签页及其登录状态。截图阶段临时调整的折叠、样式和滚动位置会在正常结束或可恢复错误时还原，断开连接后标签页保留。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、浏览器与依赖</span><!-- jobs-toc:heading-end -->

- 输入目标时，脚本检查 Node.js 20 或更高版本及 npm 的可用性。缺失或损坏时通过 [**Homebrew**](https://brew.sh/) 自动准备并复检。截图时，npm 根据当前 Node.js 和 npm 解析兼容的 Playwright Core，并优先复用 `~/Library/Caches/JobsMacEnv/jshot/` 缓存。实际使用的三个版本均写入日志。npm 的升级通知在本次截图中关闭。[npm exec](https://docs.npmjs.com/cli/v11/commands/npm-exec/)
- 优先使用系统或用户「应用程序」目录中的 Google Chrome。如需后备浏览器，由本轮选中的 Playwright Core 安装匹配的完整 Chromium。自动截图和浏览器确认模式都使用完整浏览器引擎。[Playwright 浏览器](https://playwright.dev/docs/browsers)
- 独立浏览器模式使用 1440 像素宽的桌面视口。登录仅限当次会话，截图完成后窗口关闭。在这类模式下，依赖会话的地址（如 `blob:`）需在本次浏览器窗口内由源页面生成，再回终端确认。
- 独立浏览器会限时等待动态请求与整页加载提示，整页仍在加载时会提示失败。两种截图来源都会向下滚动触发懒加载。占据视口的单一主滚动区可展开为整页，侧栏和局部列表按当前显示范围截图。无限滚动页面以本次实际加载的内容为准。
- 独立浏览器模式也会尝试展开浏览器内置页面的主滚动区。通过内置阅读器预览 PDF 时，会展开全部页面后保存为一张 PNG。无法完整展开时会提示失败。
- 浏览器无法按原尺寸输出超长页面时，脚本会按比例缩小后重试整页截图，并记录缩放比例。
- 网页返回 HTTP 错误时，终端显示状态码，PNG 记录浏览器实际收到的页面。展开模式会显示原生折叠项数量。
- 实际能否打开由当前浏览器决定。仅触发下载、外部应用或未能打开页面的目标会提示失败。本次会话的证书确认随浏览器退出失效。通过管道提供输入时，仍需通过交互终端确认才能继续证书异常页面的截图。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
