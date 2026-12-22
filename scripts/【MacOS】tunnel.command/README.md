# 【MacOS】tunnel.command

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、准备与启动](#jobs-toc-heading-2)
- [二、短域名与访问范围](#jobs-toc-heading-3)
- [三、后台保留与结束共享](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：24（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

把本地文件夹或 HTTP(S) 服务临时映射为公网 HTTPS 地址。可为每条共享分配数字编号，用于查看或停用。域名后缀可用时，同一数字也用作公网子域。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、准备与启动 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 在 macOS 图形登录会话中打开终端，从 JobsMacEnv 的 `list` 选择“内网穿透”，或运行 `tunnel`。直接从源码运行时，在本目录执行 `./【MacOS】tunnel.command`。
- 选择“开启共享”时会检查 [**ngrok**](https://ngrok.com/download/mac-os) 和 `jq` 能否运行，通过检查的直接复用，缺失或损坏的由 [**Homebrew**](https://brew.sh/) 自动安装或修复。复检通过后继续配置共享。“查看共享”和“结束共享”不触发工具安装。
- 首次使用时，在终端提示处粘贴自己账号的 Authtoken，输入不会回显，直接回车可返回。由 ngrok 保存账号配置，已有可用配置直接复用，已有配置检查失败时提示对应路径。[获取 Authtoken](https://dashboard.ngrok.com/get-started/your-authtoken)
- 选择“开启共享”，再选择“本地 HTTP(S) 服务”或“文件夹”。输入 `3000` 会映射回环地址的 3000 端口，也可输入 `http://demo.local:3000` 一类源站地址。源站地址只填协议、主机和可选端口，本地域名会用于转发请求的 `Host`。
- 可从 Finder 拖入目标文件夹，ngrok 使用内置文件服务提供目录访问。子目录和隐藏文件一并公开。系统根目录、用户主目录及含符号链接的目录会被拒绝。
- 编号范围为 `1` 至 `99`，留空选最小的空闲编号。确认目标和地址后启动，将终端显示的公网 HTTPS 地址发给访问者。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、短域名与访问范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 域名后缀输入 | 公网地址示例（编号为 `1`） | 使用条件 |
| --- | --- | --- |
| 留空 | 账户分配的 `https://…ngrok-free.dev` | 使用 ngrok 账户自带的开发域名 |
| `ngrok.io` | `https://1.ngrok.io` | 该数字域名可用，且已在付费 ngrok 账户预留 |
| `example.com` | `https://1.example.com` | 已持有域名并在 ngrok 配好对应子域或通配域与 DNS |

例子只展示组合规则。免费账户的开发域名由 ngrok 分配，数字仍可作为本机的共享编号。数字短域名取决于账户方案、域名归属和可用性。[ngrok 域名说明](https://ngrok.com/docs/gateway/domains)

共享开始后，公网访问者可访问所选文件夹的内容或本地服务。数字编号用于识别和管理，访问控制由上游服务或 ngrok 设置决定。[ngrok HTTP 与目录共享说明](https://ngrok.com/docs/gateway/endpoints/http)

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、后台保留与结束共享 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 共享运行时可直接从终端选择“保留后台并返回”或“结束共享并返回”。关闭发起共享的终端，或按 `Ctrl+C` 后，桌面会弹出同样的选择。如果终端先弹出系统的关窗确认，确认关窗后才会出现共享选择。
- 桌面确认默认选“结束共享”，30 秒无选择时会停止映射。选“保留后台”后，公网地址仍有效。若共享的是本地 Web 服务，该服务也需要继续运行。
- 从另一窗口运行 `tunnel` 或再进菜单，选择“查看共享”可看到编号与公网地址，选“结束共享”后指定编号可关闭该条映射。
- 关机或重启会结束映射。开机后要再次对外共享，需要手动重新启动。用户缓存目录中的 `JobsMacEnv/tunnel` 按开机会话保存状态和日志。启动失败时，终端会给出 `events.log` 路径，其中记录取得的公网地址及 ngrok 错误码，可用错误码查阅 [ngrok 错误说明](https://ngrok.com/docs/errors)。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
