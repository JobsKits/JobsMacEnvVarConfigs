# `【MacOS】install.command`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、适用场景](#jobs-toc-heading-2)
  - [1.1、同步的脚本与工具](#%E5%90%8C%E6%AD%A5%E7%9A%84%E8%84%9A%E6%9C%AC%E4%B8%8E%E5%B7%A5%E5%85%B7)
- [二、目录结构](#jobs-toc-heading-4)
- [三、执行前检查](#jobs-toc-heading-5)
- [四、运行方式](#jobs-toc-heading-6)
  - [4.1、双击运行](#jobs-toc-heading-7)
  - [4.2、终端运行](#jobs-toc-heading-8)
- [五、操作流程](#jobs-toc-heading-9)
- [六、风险说明](#jobs-toc-heading-10)
- [七、日志文件](#jobs-toc-heading-11)
- [八、常见问题](#jobs-toc-heading-12)
  - [8.1、提示命令不存在](#jobs-toc-heading-13)
  - [8.2、提示权限不足](#jobs-toc-heading-14)
  - [8.3、双击后没有继续执行](#jobs-toc-heading-15)
- [九、未执行声明](#jobs-toc-heading-16)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：52（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

`【MacOS】install.command` 是纯 Shell 原生脚本，负责把仓库 [`scripts/`](../scripts/README.md) 下的脚本包和终端配置同步到本机。同步后，各功能脚本可独立运行，也可通过 `list` 查询后运行。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、适用场景 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

> 环境自检函数封装在每个实际业务脚本内部；包含原生源码或资源的命令须保留完整功能包，短命令转发到包内入口。此配置部署入口保留既有配置同步职责。

- 首次部署或重新同步当前用户的终端脚本和配置。
- 希望通过可重复运行的 Shell 脚本减少手工命令遗漏。
- 需要结合终端日志定位环境、路径或第三方工具问题。

### 1.1、<span id="同步的脚本与工具">同步的脚本与工具</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

配置同步会将 [【MacOS】codemap.command](../scripts/【MacOS】codemap.command/README.md) 部署到用户的 JobsMacEnv 脚本目录，同时注册 `codemap` 函数和终端命令。`codemap` 用于构建当前目录或指定目录的 [**CodeGraph**](https://github.com/colbymchenry/codegraph) 地图；配置同步只部署命令，不隐式安装 CodeGraph 引擎。

配置同步会部署[内网穿透](../scripts/【MacOS】tunnel.command/README.md)完整入口，供 `list` 和 `tunnel` 使用。启动公网共享在 `tunnel` 中单独确认。

配置同步会部署 [【MacOS】orc.command](../scripts/【MacOS】orc.command/README.md)，注册不区分大小写的 `orc`／`ORC` 等终端入口，并加入 `list` 功能菜单。该命令调用 [**Indra OCR**](https://pypi.org/project/indra-ocr/) 识别图片与 PDF；环境同步只复制和注册入口，不执行 `pip install` 或下载模型。首次实际识别时按需准备独立虚拟环境及缺失模型，`orc --install` 只安装工具；工具和模型准备完成后可用 `orc --offline` 离线处理。

配置同步同时部署[文件拆分](../scripts/【MacOS】split.command/README.md)与[分卷合并](../scripts/【MacOS】merge.command/README.md)，注册 `jsplit` / `jmerge` 函数、独立终端命令和 `list` 菜单入口，不覆盖系统 `split`。运行两个功能时，每次手动输入或拖入目标，无效目录或没有可处理文件会持续重问；最终确认按空格执行，回车或 Esc 取消，源文件和分卷默认保留。同步入口只复制和注册工具，不自动拆分或合并文件，也不代替工具自身的依赖检查。

配置同步还会完整复制[窗口录屏包](../scripts/【MacOS】jrecord.command/README.md)，注册 `jrecord` 函数、`list` 菜单和 `~/.local/bin/jrecord` 转发器。转发器运行时按 `JOBS_MAC_ENV_HOME_OVERRIDE`、`JOBS_MAC_ENV_HOME` 或默认用户环境目录定位包内入口，保留相邻 `Core/` 原生 [**Swift**](https://www.swift.org/) 源码，不将业务入口裸复制到 `bin/`。录屏工具首次使用时才体检、按需修复依赖及编译；环境同步本身不安装录屏依赖、不编译、不申请录屏权限，也不开始录制。

配置同步部署[网页整页截图](../scripts/【MacOS】jshot.command/README.md)的脚本包、`jshot` 函数、PATH 短命令与 `list` 菜单项。实际运行 `jshot` 时才检查或准备截图依赖。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">二、目录结构 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
【MacOS】install.command/
├── 【MacOS】install.command
└── README.md
```

同步位置与终端自述一致。

- 仓库 `scripts/` 下的完整脚本包同步到 `~/.JobsMacEnv/Scripts/`。
- 终端快捷命令安装到 `~/.local/bin/`。
- zsh 配置、`sync_env.txt`、README 和环境同步入口同步到 `~/.JobsMacEnv/`。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、执行前检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 确认当前系统为 MacOS，并已安装脚本实际调用的工具。
- 确认脚本路径、工程目录、输入文件和当前 Git 工作区正确。
- 打开主脚本检查其中的业务命令，不理解的操作不要直接执行。
- 按提示决定是否全局更新 Homebrew、是否安装缺失的 JDK。fzf 的可选升级随 Homebrew 全局更新执行。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">四、运行方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">4.1、双击运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在 Finder 中打开当前目录并双击 `【MacOS】install.command`。阅读终端自述后按回车继续，按 `Ctrl+C` 取消。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">4.2、终端运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```shell
cd "脚本所在目录/【MacOS】install.command"
./【MacOS】install.command
```

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">五、操作流程 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 阅读终端自述的「一、同步位置」和「二、流程」。直接回车继续，非空输入重问，按 `Ctrl+C` 取消。
- 校验同步源、解析 `sync_env.txt`，进入「Homebrew健康体检」。已有可用的 Homebrew 时，回车跳过全局更新，输入任意字符后回车执行 `brew update`、`brew upgrade`、`brew cleanup`、`brew doctor`。
- 跳过 Homebrew 全局更新时，直接复用通过实际筛选验证的现有 [**fzf**](https://formulae.brew.sh/formula/fzf)。同步前按需安装缺失的 fzf 或修复无法使用的 fzf，实际筛选复检失败时停止。
- 检查 `sync_env.txt` 中的 `JAVA_VERSION`。缺少时可按回车跳过。选择安装后，默认按同一主版本依次尝试 Temurin、Zulu、OpenJDK，再复检对应的 Java 能否运行。需要指定安装候选时可填写 `JAVA_CANDIDATES`。
- 同步配置及短命令，按提示选择是否替换 `~/.zshrc`，最后输出同步结果与日志位置。

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">六、风险说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 脚本包含删除、清理或重置动作，执行前必须确认目标路径和影响范围。
- 脚本可能修改文件权限或 MacOS 安全属性。
- 脚本可能访问网络、下载文件或更新本机工具链。
- 同步时会清理旧版的 `~/.JobsMacEnv/scripts/` 目录。当前脚本包部署到 `~/.JobsMacEnv/Scripts/`。

询问是否替换 `~/.zshrc` 时，回车立即替换，输入大写 `YES` 后回车先备份再替换，其它输入跳过。

## <span id="jobs-toc-heading-11" data-jobs-toc="v2">七、日志文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

按回车确认后创建日志。使用系统临时目录，`TMPDIR` 为空时使用 `/tmp`。

```text
${TMPDIR:-/tmp}/【MacOS】install.log
```

## <span id="jobs-toc-heading-12" data-jobs-toc="v2">八、常见问题 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">8.1、提示命令不存在 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

根据终端错误确认缺少的工具，先完成安装并保证命令已经加入 `PATH`。

### <span id="jobs-toc-heading-14" data-jobs-toc="v2">8.2、提示权限不足 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

检查目标文件权限和目录归属。只有确认命令及目标路径安全后，才按提示使用管理员权限。

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">8.3、双击后没有继续执行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

查看终端是否正在等待阅读确认或业务输入；不确定时按 `Ctrl+C` 退出后重新检查脚本。

## <span id="jobs-toc-heading-16" data-jobs-toc="v2">九、未执行声明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

README 只描述脚本职责和通用风险，不代表已经在当前 MacOS 环境执行真实业务命令。交付前应至少通过对应 Shell 的静态语法检查。

[**Homebrew**](https://brew.sh/) 安装路径由用户选择：已有可运行安装时复用；确实需要安装时先强提示，只有精确输入大写 `YES` 才选择系统标准目录，其它输入或直接回车选择当前用户的 `.local/homebrew`。`YES` 只表示选择路径，权限与密码由官方安装器实际处理；有管理员权限也可以选用户目录。选定路径失败立即停止，不自动切换；`Ctrl+C` / 输入结束取消整个任务。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

配色查询每次等待约 2 秒，未收到目标答复时重新发送请求，总共最多查询 3 次；完整解析 BEL／ST 颜色帧，排除合法的迟到或重复回复。启动保存和设置核验阶段仍严格拒绝键盘数据；退出恢复阶段可以识别颜色帧之间余留的 CR／LF、CSI／SS3 方向键，避免连续回车或方向键干扰正常恢复。整次退出最多接收 64 个控制单元，跨 19 个颜色项和重发累计；未知输入、帧内按键、残缺帧、非法 RGB、冲突回复或超限都停止自动覆盖。

退出时只恢复仍与本次临时设置一致的颜色，保留运行期间的其它改色。失败会指出具体原因，并保留仅适用于原终端的恢复入口。隔离终端配色测试覆盖 17 项基本场景和 47 项真实重入调用链的丢请求、合法按键余留、共享预算及重复／非法回复场景，共 64 项；测试不执行安装业务，也不改用户正在使用的终端。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
