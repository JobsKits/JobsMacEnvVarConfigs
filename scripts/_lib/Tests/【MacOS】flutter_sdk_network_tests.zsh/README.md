# <span id="前言">SDK网络适配隔离回归</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

暂无章节。

</details>
<!-- jobs-toc:end -->

---

在本目录运行 `/bin/zsh ./【MacOS】flutter_sdk_network_tests.zsh`。测试将真实适配器复制到含中文和空格的临时目录，用本地替身模拟 SDK、[**Homebrew**](https://brew.sh/) 和 [**fvm**](https://fvm.app)。用例检查预检顺序、安装参数、原始 cask URL、标准输入、失败码、业务只执行一次以及 `source` 不触发下载。测试只清理自建临时目录，不联网，也不安装工具。

地区测试调用真实的[选路模块](../../【MacOS】FlutterSDK网络选路.zsh/README.md)，模拟出口从中国大陆切换到美国，再模拟地区查询失败。测试核对请求记录和缓存，确认后两种情况下不会沿用大陆镜像，官方主站低速时可选用官方备用地址。另有用例检查 cask 元数据超时、[**Git**](https://git-scm.com/) 查询失败、`pub.dev` 响应缓慢、镜像摘要不一致及用户显式指定源或空值。

本地查询回归使用临时 Git 提交、[**Dart**](https://dart.dev) 缓存和 [**Flutter**](https://flutter.dev/) 工具快照，验证健康 SDK 的版本 JSON、全局帮助和单独 `-v` 只执行原生命令。工具快照过期或 SDK 未就绪时，验证原有准备流程和取消退出码。带子命令的 `-v doctor` 仍经适配器执行一次。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
