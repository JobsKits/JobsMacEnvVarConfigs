# `jshot` 网页整页截图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、启动与保存](#jobs-toc-heading-2)
- [二、浏览器与依赖](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

从终端输入网址，把网页主体的完整滚动区域保存成一张 PNG 长图。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、启动与保存</span><!-- jobs-toc:heading-end -->

```zsh
jshot
```

- 也可以在 `list` 中选择「网页整页截图」，或直接运行[同目录入口](./【MacOS】jshot.command)。
- 例如输入 `https://example.com`。也可以只输入 `example.com`，此时使用 HTTPS。空输入和无效网址会留在网址提示。本地 HTTP 页面请填写协议和端口，例如 `http://localhost:3000`。
- 保存位置直接回车使用当前用户的 macOS 系统桌面。输入或拖入现有目录时，文件名自动生成。也可以手输完整路径指定一个新 `.png` 文件。目标已存在或目录不可写时会重新询问。
- 按 `Ctrl+C` 取消。完成时终端显示保存路径和图片尺寸。每次运行的日志在系统临时目录下，文件名形如 `jshot.log.XXXXXXXX`。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、浏览器与依赖</span><!-- jobs-toc:heading-end -->

- 运行需要 Node.js 20 或更高版本及 npm。首次使用时，npm 下载固定版本的 Playwright Core。优先使用系统或用户「应用程序」目录中的 Google Chrome。没有 Chrome 时，缓存 Playwright 的无头 Chromium。缓存位于 `~/Library/Caches/JobsMacEnv/jshot/`。 [Playwright 整页截图](https://playwright.dev/docs/screenshots) · [Playwright 浏览器](https://playwright.dev/docs/browsers)
- 截图使用独立浏览器会话和 1440 像素宽的桌面视口。会话从输入网址重新加载，Safari 和 Chrome 已打开标签页的登录状态不会带入。
- 工具截图前会向下滚动以触发懒加载。无限滚动页面以本次实际加载的内容为准。网页内独立滚动区域按其当前显示范围截图。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
