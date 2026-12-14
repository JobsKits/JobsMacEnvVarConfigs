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

执行`zsh 【MacOS】flutter_sdk_network_tests.zsh`。测试将实际适配器复制到含中文和空格的临时包，网络模块和SDK/Brew/FVM全部替换为假命令，验证预检顺序、FVM参数、原始cask URL、stdin、失败码、业务一次执行和source不下载。测试仅清理自建临时目录，不联网、不安装真实工具。

本地查询回归使用临时 Git 提交、Dart 缓存和 Flutter 工具快照，验证健康 SDK 的版本 JSON、全局帮助和单独 `-v` 只执行原生命令。工具快照过期或 SDK 未就绪时，验证原有准备流程和取消退出码。带子命令的 `-v doctor` 仍经适配器执行一次。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
