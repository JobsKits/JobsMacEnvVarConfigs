# download.Tests.ps1

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、运行与结果](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[本地回归脚本](./download.Tests.ps1)检查 [Windows 下载入口](../../README.md) 的启动字节、参数透传、临时文件清理和后端选择。脚本以本地替身模拟下载、API 与媒体请求，无需网络或安装工具。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行与结果 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在此目录使用 [**PowerShell**](https://learn.microsoft.com/powershell/) 5.1 或新版运行。未提供 `-Run` 时返回 2。

```powershell
.\download.Tests.ps1 -Run
```

连续下载测试模拟首次和后续网址输入，包含连续空行、纯空白、非法地址、普通失败和中文签名网址。确认空行持续重问、输入流真正结束时停止，核对保留选项、只替换网址、最后一轮退出码和中断后不再询问。也会检查多目标、查询、批量和自定义请求头等单轮分支。无效地址提示属于测试预期。

测试在系统临时目录建立独立目录，生成两个插件和测试文件。核对当前标签参数、旧参数兼容和独立窗口模式，只有严格复用时强制使用通用解析器。成功、取消、已分组、提示登录、已连接当前标签和显式登录模式都不应切换后端。仅普通失败应调用一次已配置的 API，并让两项保存在同一目录。通过时返回 0，异常时返回非零并清理临时目录。

这里的验证不包含真实 `cmd.exe`、系统执行策略、安装工具或登录操作。真实本地网页场景见[下载测试夹具](../../../Tests/test_web_download.py/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
