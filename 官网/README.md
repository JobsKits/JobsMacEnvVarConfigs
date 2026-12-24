# JobsMacEnvVarConfigs · 官网

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、从源码到网站](#publish)
- [二、在本机预览](#preview)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：19（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[访问官网](https://jobskits.github.io/JobsMacEnvVarConfigs/) · [产品说明](../README.md) · [查看发布进度](https://github.com/JobsKits/JobsMacEnvVarConfigs/actions/workflows/website-pages.yml)

把终端配置同步到一处，按需安装工具。换电脑时，从常用命令到开发环境，都有清楚的恢复路径。

## 一、<span id="publish">从源码到网站</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1. 在仓库 Settings → Pages 选择 GitHub Actions。只有推送到该仓库的 `main` 分支才自动发布。
2. 在 `官网/` 更新正文和目录链接。页面使用相对资源路径。添加静态文件时同时登记[属性](../.gitattributes)中的 `jobs-pages` 和[导出清单](../.github/Pages/Build.mjs)。Markdown 自述沿用仓库的 `jobs-markdown-toc` 过滤器，整文件暂存时处理目录，正文与清单不进入站点。
3. 推送 `main` 后，[工作流](../.github/workflows/website-pages.yml)从该次提交读取已登记的普通文件。先验收再发布，文件缺失、为空、仍是 LFS 指针或变为链接时构建失败。仅部署步骤有 Pages 写入权限。也可以在 Actions 选 `main` 手动运行。
4. 打开部署记录的站点地址，核对首页、搜索、版本或工具入口。桌面和窄屏分别切换语言，核对顶栏和正文分组同名同序，逐个点击并刷新确认标题可见。项目有子仓时，更新导航内容后再推送本仓。站点不读取本机工具配置。

## 二、<span id="preview">在本机预览</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

顶栏依次直达[功能目录](./index.html#tools)、[从一台新 Mac 开始](./index.html#guide)。[页面脚本](./app.js)在加载和切换语言后按正文标题同步导航，窄屏下链接另起一行。在[首页](./index.html)选择分类、输入关键词或按 `/` 搜索。卡片直达 GitHub 仓库或对应项目目录，下载入口保留 Releases。顶栏主题默认跟随系统，也可固定为白天或黑夜。浏览器保存主题和语言偏好，无法识别的旧主题按跟随系统处理。

切换工具分类，终端屏幕随之显示对应命令。本地和在线访问都可拖动模型，或用左右键旋转、Home 复位。设备无法使用 WebGL 2 时显示静态预览。

顶栏始终可见。向下阅读时，当前组名停在顶栏下方，读完该组后随内容移出。右下角的箭头可立即跳到页首或页尾。到达一端时只显示另一个方向，整页可见时隐藏两键。[样式](./style.css)和[页面脚本](./app.js)按顶栏实际高度定位，滚动状态不写入浏览器存储。

在本地 Chrome 用 320 至 1440 像素宽度、键盘和模拟触控核对分组与首尾跳转。按 `frontend-design` 和 `impeccable` 复查截图，窄屏仅固定组名，给正文留出阅读空间。真机与线上版本需分别验证。

双击 [index.html](./index.html) 即可离线操作。也可在 Git 仓库根执行以下命令，再打开 [本机预览](http://127.0.0.1:8765/)。按 `Ctrl+C` 停止。

```shell
python3 -m http.server 8765 --bind 127.0.0.1 --directory "官网"
```

使用 [**Three.js**](https://threejs.org/) 0.180.0，模块和圆角几何体随站点本地提供，保留 [MIT 许可](./Vendor/LICENSE)。[页面交互](./app.js)与[三维场景](./Scene.js)分离。预览图取自本场景。修改场景后，在本目录执行以下命令并将 [离线脚本](./Scene.runtime.js) 一起提交。浏览器直接加载同一份普通脚本。

```shell
npm exec --yes --package=esbuild@0.28.2 -- esbuild Scene.js --bundle --alias:three=./Vendor/three.module.min.js --format=iife --target=es2020 --minify --legal-comments=inline --outfile=Scene.runtime.js
```

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
