# `【MacOS】jdf.command`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、适用场景](#jobs-toc-heading-2)
- [二、运行方式](#jobs-toc-heading-3)
- [三、交互流程](#jobs-toc-heading-4)
- [四、执行前检查](#jobs-toc-heading-5)
- [五、流程图](#jobs-toc-heading-6)
- [六、风险说明](#jobs-toc-heading-7)
- [七、日志文件](#jobs-toc-heading-8)
- [八、常见问题](#jobs-toc-heading-9)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：126（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

`jdf` 是 JobsMacEnv 的局域网目录共享命令。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、适用场景 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 采用 Shell 脚本的原因：Shell 来自 [**macOS**](https://www.apple.com/macos/) 原生系统底层，虽然写法相对繁琐冗杂，但执行效率高，并且不需要额外介入 [**Ruby**](https://www.ruby-lang.org)、[**Python**](https://www.python.org) 等第三方运行环境，因此具备更好的移植性。



它会把一个本地目录交给 [**dufs**](https://github.com/sigoden/dufs) 提供文件服务，再自动写入 [**Caddy**](https://caddyserver.com/) 的 `Caddyfile`，让同一局域网里的其它电脑 / 手机可以直接用浏览器访问。默认使用 Caddy 的 `80` 端口，所以浏览器地址不用带端口。

运行系统命令 `df -h` 可查看磁盘空间。

当前入口内嵌完整的 [**Homebrew**](https://brew.sh/) 健康发现、必要安装及 `shellenv` 激活函数，可单独复制脚本运行，不依赖外置环境模块。健康环境直接复用；必须安装管理器时输入精确大写 `YES` 选择系统目录，其他输入选择用户目录；安装或复检失败立即停止。原软件安装确认保持“回车跳过，任意字符执行”，不升级无关公式。

| 场景 | 说明 |
| --- | --- |
| 局域网临时传文件 | Mac 开一个目录，其它电脑浏览器下载 |
| 手机访问 Mac 文件 | 手机和 Mac 在同一 Wi-Fi 下直接访问 |
| 临时替代 FTP | 不需要 FTP 客户端，浏览器即可 |
| Caddy 统一入口 | `Caddyfile` 由脚本自动维护 |
| 本地短域名访问 | 默认使用 `jobsdocs.test` 这类短域名；脚本会自动写入本机 `$SYSTEM_CONFIG_DIR/hosts`。手机 / 其它电脑优先用 IP 或 Mac 的 `.local` 名称；自定义短域名需要路由器 / 局域网 DNS |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

共享启动前，按 `←` 逐页修改目录、外部及内部端口、短域名和访问权限。用参数直接指定的页面按实际交互顺序跳过。

- 最推荐的交互式运行：

  ```shell
  jdf
  ```

  直接输入 `jdf` 后会询问要开放的目录；直接回车就使用当前终端所在目录。

- 直接开放当前目录：

  ```shell
  jdf .
  ```

- 直接开放指定目录：

  ```shell
  jdf ../../../../JobsDocs
  ```

- 少问问题，全部使用默认值：

  ```shell
  jdf --yes
  ```

- 指定短域名前缀，脚本会自动补 `.test`：

  ```shell
  jdf --domain jobsdocs
  ```

- 指定 Caddy 对外端口：

  ```shell
  jdf --external-port 8099
  ```

- 不自动写入本机 hosts：

  ```shell
  jdf --no-hosts
  ```

- 需要上传 / 删除 / 编辑时才启用写模式：

  ```shell
  jdf --rw --auth 'admin:123456@/:rw'
  ```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、交互流程 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

直接输入：

```shell
jdf
```

脚本会依次做这些事：

| 步骤 | 说明 |
| --- | --- |
| 显示内置自述 | 运行时不读取 `README.md`，直接显示脚本内置说明 |
| 询问目录 | 默认当前终端所在目录；可拖入目录、输入路径，或直接回车确认当前目录 |
| 询问端口 | 默认 Caddy 对外端口 `80`，浏览器不用带端口；dufs 内部端口 `5010` |
| 询问本地短域名 | 直接回车默认用 `目录名.test`；输入 `jobsdocs` 会自动变成 `jobsdocs.test`；禁止使用 `.cn` / `.com` 等公网真实后缀 |
| 询问权限 | 默认只读；如选择读写，会继续询问账号密码 |
| 写入 Caddyfile | 自动插入 Jobs 托管块，并先做备份 |
| 重载 Caddy | 让新配置生效 |
| 自动写本机 hosts | 选择短域名后，自动把 `127.0.0.1 短域名` 写入这台 Mac 的 `$SYSTEM_CONFIG_DIR/hosts` |
| 本机自测 | 自动测试 `127.0.0.1` 和短域名入口是否能访问 |
| 打印访问地址 | 明确告诉你本机 / 其它电脑浏览器应该输入什么 |

成功后会输出类似：

```text
访问方式汇总

1）IP 访问：不需要配置域名，最稳。
  http://192.168.31.66

2）本机浏览器短域名访问：脚本已处理本机 hosts。
  本机已自动写入：127.0.0.1 jobsdocs.test
  http://jobsdocs.test

3）其它同局域网电脑 / 手机短域名访问：其它设备也要能解析这个短域名。
  192.168.31.66 jobsdocs.test
  http://jobsdocs.test
```

其它电脑 / 手机如果没有配置局域网 DNS，就先输入 IP 地址这一行，或者尝试脚本输出的 Mac `.local` 地址。本机短域名由脚本自动配置；手机上的 `jobsdocs.test` 这种自定义短域名，必须在路由器 / AdGuard Home / Pi-hole / dnsmasq 里做局域网 DNS 映射。

> 不要使用 `.cn`、`.com`、`.net`、`.org`、`.io` 等公网真实后缀做局域网短域名。脚本默认统一使用 `.test`。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、执行前检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

确认有效目录与访问配置后，脚本按需检查并补齐共享依赖：

| 工具 | 用途 | 缺失时 |
| --- | --- | --- |
| [**Homebrew**](https://brew.sh/) | 安装或修复依赖 | 需要准备 dufs 或 Caddy 时才进入 Homebrew 安装流程 |
| [**dufs**](https://github.com/sigoden/dufs) | 本地文件服务 | 自动安装或修复，复检实际命令 |
| [**Caddy**](https://caddyserver.com/) | 局域网入口 / 反向代理 | 自动安装或修复，复检实际命令 |

默认端口：

| 端口 | 作用 |
| --- | --- |
| `80` | Caddy 对局域网暴露的端口，浏览器不用带端口 |
| `5010` | dufs 只监听 `127.0.0.1` 的内部端口 |

短域名默认规则：

| 输入 | 实际使用 |
| --- | --- |
| 直接回车 | 根据目录名生成，例如 `JobsDocs` → `jobsdocs.test` |
| `jobsdocs` | 自动补成 `jobsdocs.test` |
| `jobsdocs.test` | 直接使用 |
| `jobsdocs.cn` | 拒绝，公网真实后缀不用于局域网短域名 |
| `none` | 不使用短域名，只输出 IP 访问 |

本地短域名说明：

| 项 | 说明 |
| --- | --- |
| Caddy | 接收 `http://jobsdocs.test` / `http://192.168.x.x` 这类请求并反代到 dufs |
| 本机 `$SYSTEM_CONFIG_DIR/hosts` | 脚本自动写入 `127.0.0.1 jobsdocs.test`，用于这台 Mac 自己访问 |
| 其它设备 / 局域网 DNS | 这台 Mac 不能自动改手机；手机要用 `jobsdocs.test` 必须让路由器 / DNS 知道它指向这台 Mac |
| 访问地址 | 默认是 `http://jobsdocs.test`，不是 `https://`；只有改用 `--external-port 8099` 时才必须带 `:8099` |

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```mermaid
flowchart TD
  A[输入 jdf] --> B[显示内置自述]
  B --> C[检查 dufs / caddy]
  C --> D[询问要开放的本地目录]
  D --> E[询问端口 / 本地短域名 / 权限]
  E --> F[dufs 只监听 127.0.0.1]
  F --> G[写入 Caddyfile 托管块]
  G --> H[重载 / 启动 Caddy]
  H --> I[必要时用 sudo 启动 80 端口并自动写入本机 hosts]
  I --> J[本机访问自测]
  J --> K[打印局域网访问地址]
  K --> L[保持终端窗口打开]
  L --> M[回车或 Ctrl+C 停止共享]
```

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、风险说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 默认只读，适合临时下载。
- `--rw` 会允许上传 / 删除 / 编辑，必须谨慎使用。
- `--rw` 未配置 `--auth` 时，脚本会要求输入大写 `YES` 才继续。
- 脚本只面向局域网使用，不建议直接暴露公网。
- 共享期间不要关闭当前终端窗口。
- 退出时默认移除 `Caddyfile` 的 Jobs 托管块；需要保留可加 `--keep-caddy`。
- 选择短域名时会修改本机 `$SYSTEM_CONFIG_DIR/hosts`，脚本会先备份为 `$SYSTEM_CONFIG_DIR/hosts.backup.jobs-df.时间戳`。
- 默认使用 `80` 端口，macOS 会要求管理员权限来启动 / 重载 Caddy。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">七、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 日志 | 路径 |
| --- | --- |
| 主脚本日志 | 短命令使用 `/tmp/jdf.log`，直接运行脚本使用 `/tmp/【MacOS】jdf.log` |
| dufs 日志 | `$TMPDIR/df.dufs.5010.log` |
| Caddy 校验日志 | `$TMPDIR/df.caddy.validate.log` |

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">八、常见问题 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 问题 | 处理 |
| --- | --- |
| 其它电脑打不开 | 确认在同一 Wi-Fi / 局域网；检查 Mac 防火墙；确认终端还开着 |
| 想看磁盘空间 | 使用 `df -h` |
| 想换端口 | 执行 `jdf --external-port 8099` |
| 本机短域名打不开 | 新版脚本会自动写入本机 `$SYSTEM_CONFIG_DIR/hosts` 并做自测；默认访问 `http://短域名`，不要带 `https://` |
| 手机短域名打不开 | 手机不能被 Mac 自动写 hosts；优先用 `http://Mac本地主机名.local` 或 `http://192.168.x.x`，自定义短域名要配路由器 / 局域网 DNS |
| 想保留 Caddy 配置 | 执行 `jdf --keep-caddy` |
| 想停止共享 | 回到运行 `jdf` 的终端窗口，按回车 |

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
