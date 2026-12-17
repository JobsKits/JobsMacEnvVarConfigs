# 网页视频下载回归

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行方式](#jobs-toc-heading-2)
- [二、验证范围](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[test_web_download.py](./test_web_download.py) 用本地测试页调用 [MacOS 下载命令](../../【MacOS】download.command)或 [WindowsOS 下载脚本](../../【WindowsOS】download.ps1/【WindowsOS】download.ps1)，检查一个视频直接保存、多个视频归入同一子目录，以及断流后的清理行为。测试也会对照双端内嵌的插件源码。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在本目录运行以下命令。需要 [**Python**](https://www.python.org/) 3.9 或更高版本、[**zsh**](https://www.zsh.org/)、[**yt-dlp**](https://github.com/yt-dlp/yt-dlp)、带 `libx264` 和 AAC 编码器的 [**FFmpeg**](https://ffmpeg.org/)、`ffprobe` 和位于 `/Applications` 的 [**Google Chrome**](https://www.google.com/chrome/)。测试不安装依赖。

```shell
python3 -B ./test_web_download.py --yes -v
```

只验证连续下载时，在本目录运行以下命令。测试通过伪终端（PTY）加载真实 zsh 函数，关闭浏览器扫描，仅访问本机测试服务。

```shell
python3 -B ./test_web_download.py --yes -v -k test_continue
```

安装了 [**PowerShell**](https://github.com/PowerShell/PowerShell) 的 [**MacOS**](https://www.apple.com/macos/) 可用 `--powershell` 让网页用例改走 `pwsh`，只复用已装依赖并跳过 zsh 交互测试。WindowsOS 原生启动、命令转发、安装及中断行为需另行验证。

```shell
python3 -B ./test_web_download.py --yes --powershell -v
```

`--yes` 允许启动本机回环服务和测试进程，`-v` 显示每项结果。追加 `WebDownloadTests.test_mixed` 可单测混合页面。按 `Ctrl+C` 中止。测试通过 `source` 或点加载调用下载函数，使用临时主目录和输出目录，并传入 `--ignore-config`、`--no-cookies-from-browser`。日志和下载文件随临时目录清理，失败信息显示在终端。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、验证范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 仅在 `127.0.0.1` 提供测试页。三个颜色不同的短片共用 `/clip.mp4` 路径，服务端校验原始查询串和所属页面的 `Referer`。测试逐文件比对内容，并检查普通输出、下载日志和文件名均不含原始或解码后的示例签名。
- 无参启动时通过自述确认，在首次地址提示处连按十次回车，再输入纯空格和非法地址。每次都应重问，直到收到有效地址。测试在转交下载时才注入隔离选项。
- 连续下载测试在“是否继续下载”处重复上述无效输入，不得重放上次下载。再粘贴含 `&` 和签名的新地址及第三个地址，逐轮核对请求次数、`-P` 指定的中文空格目录和成品。失败后也要持续重问。
- 按 `Ctrl+C` 或关闭终端可停止连续下载，已保存的成品应保留。另测输入流断开后能结束并保留最后一轮的失败状态，避免空转。
- 混合页包含重复的 `video/source`、内嵌子页面和延迟渲染的播放器。动态地址在脚本请求 JSON 后才出现。用 `--no-browser-scan` 关闭浏览器探测时，纯动态页面不得请求该接口。
- 已开标签页测试会启动独立的无头 Chrome，使用临时主目录内的专用资料及随机本机调试端口。模拟登录页只发放一次签名媒体地址。默认模式、`--current-tab` 和旧选项 `--browser-login` 都应从已有页面读取视频，保持播放状态且不关闭、刷新或另开该页。同一路径、不同查询参数应拒绝匹配。测试结束后仅退出本轮创建的浏览器。
- 覆盖直接媒体地址、页面数据属性、转义配置，以及只提供 `blob:` 播放地址的页面。无扩展名的视频由响应类型识别。
- 用 `python3 -B ./test_web_download.py --yes -v -k hls -k short` 单测 [**HLS**](https://developer.apple.com/streaming/) 和短片。两段 TS 组成 8 秒有声视频，检查输出位置、`.mp4` 后缀、实际容器、时长、音视频解码和暂存清理。无效的 FFmpeg 目录应报错且不留下成品。
- 同页附带的 1.13 秒无声测试片段默认跳过。分别验证显式保留、独立播放器、有声短片、仅有短片、直链及清单失效时的保留行为。
- 显式 `-o` 应按指定模板保存。无视频页只含普通链接，命令应返回失败且不追到下一页。第二段传输中断时应返回失败、保留第一段成品并清除临时文件。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
