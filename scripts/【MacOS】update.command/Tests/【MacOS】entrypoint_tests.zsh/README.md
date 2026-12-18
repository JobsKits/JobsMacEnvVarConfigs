# `【MacOS】entrypoint_tests.zsh`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录与调用](#jobs-toc-heading-2)
- [二、验证边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本工程开发回归或隔离夹具；只按当前源码说明运行，需保留相邻生产脚本和测试资源。实际解释器：系统 zsh；平台前缀不替代外部依赖要求。 伪终端另核对同一行的成功码、失败码、无关 HTTP 数字、原颜色恢复及日志纯文本。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、目录与调用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[实际源码](<./【MacOS】entrypoint_tests.zsh>)与本说明在同名目录中；工程根目录、资源和测试基准从实际脚本位置解析，不依赖当前工作目录。终端可见 alias 保持原名称，内部实现文件按平台和角色包装。

在本目录运行 `/bin/zsh './【MacOS】entrypoint_tests.zsh'`。默认加载相邻生产脚本。可用 `JOBS_UPDATE_TEST_SCRIPT` 传入其它入口的绝对路径。测试右键菜单副本时同时设定 `JOBS_UPDATE_TEST_VARIANT=finder`。完整流程包含 18 个更新组，其中 Dart Pub 缓存修复按选择执行。终端版本另外检查 `bin/update` 是否从已安装环境目录加载私有库。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、验证边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在本目录只读检查原生语法：

```shell
/bin/zsh -n './【MacOS】entrypoint_tests.zsh'
```

测试参数、临时目录和假命令边界见源码自述；source 模块不直接当安装入口运行。语法通过不等于真实环境安装、卸载或网络行为通过。覆盖及例外见配置总仓 `项目相关报告/脚本统一审查.md`。

隔离用例覆盖帮助及已移除参数不清旧日志、首屏绿色显示、空回车启动、输入字符或空格后重问、拒绝重定向输入、纯文本日志与颜色降级、已确认流程的后台失败传播、缓存授权与一次模拟密码、非 Homebrew 步骤继续使用 `sudo -n`、保活退出以及 TERM 子进程回收。[**Terminal.app**](https://support.apple.com/guide/terminal/welcome/mac) 用例直接执行生产配色保护块和假业务，核对升级完成行的绿色粗体、纯文本日志、无 OSC 查询、输入模式不变及原始参数和退出码透传。完整主流程在独立 PTY 中执行对应的假更新组。首组故意失败，后续组继续执行，收尾不询问重试，最终保留失败。所有升级、管理员命令和浏览器入口均由假函数拦截。

模拟 Homebrew 在前台通过控制终端请求输入，核对原生提示不被进度行擦除、输入不进入日志、拒绝时保留退出码、后台禁用交互，以及只读和后续命令沿用原限制。测试不调用真实 sudo。

下载用例用临时缓存和模拟原生回车进度验证旋转、单文件速率与总量、共享缓存变化、百分比、独立错误行、纯文本降级和下载中按 Ctrl+C 返回 130。Dart Pub 缓存用例通过伪终端覆盖直接回车、任意字符加回车、空格加回车和输入结束，并检查选择修复时在 FVM／Flutter 前仅执行一次。已确认流程中的重定向输入不授权修复，更新仍继续。

URL 用例核对下载出口地址的蓝色下划线、普通链接的绿色下划线、地址外原样式、同一行多地址、已有 ANSI、成对括号及查询参数，并逐字核对纯文本日志与结果核验记录。空值 `NO_COLOR`、`TERM=dumb`、Sourcetree 和重定向场景分别检查。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
