# 【MacOS】install.command

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、功能](#jobs-toc-heading-2)
- [二、运行](#jobs-toc-heading-3)
- [三、Homebrew 第三方配置](#jobs-toc-heading-4)
- [四、当前 brew cask](#jobs-toc-heading-5)
- [五、当前 brew formula](#jobs-toc-heading-6)
- [六、特殊处理](#jobs-toc-heading-7)
- [七、菜单顺序](#jobs-toc-heading-8)
- [八、brew 相关顺序](#jobs-toc-heading-9)
- [九、交互规则](#jobs-toc-heading-10)
- [十、npm 全局包](#jobs-toc-heading-11)
- [十一、gem 包](#jobs-toc-heading-12)
- [十二、Git LFS 初始化](#jobs-toc-heading-13)
- [十三、JobsKits 仓库](#jobs-toc-heading-14)
- [十四、手动下载页面](#jobs-toc-heading-15)
- [十五、网络前置检查](#jobs-toc-heading-16)
- [十六、结构约定](#jobs-toc-heading-17)
- [十七、流程图](#jobs-toc-heading-18)
  - [Flutter SDK获取与网络](#jobs-toc-heading-19)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：425（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

- 采用 Shell 脚本的原因：Shell 来自 [**macOS**](https://www.apple.com/macos/) 原生系统底层，虽然写法相对繁琐冗杂，但执行效率高，并且不需要额外介入 [**Ruby**](https://www.ruby-lang.org)、[**Python**](https://www.python.org) 等第三方运行环境，因此具备更好的移植性。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、功能 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 安装和初始化常用 [**macOS**](https://www.apple.com/macos/) 开发环境依赖。

- 适合 `.command` 双击运行，也可以在终端中执行。
  启动后会先打印内置自述，确认后进入 [**fzf**](https://github.com/junegunn/fzf) 多选菜单。

- 核心原则：

  ```text
  不存在：安装最新版
  已存在：更新到最新版 / 刷新配置
  ```

- 第三方依赖已存在时，会统一确认一次是否升级，不再逐项询问。
  统一范围包括：

  ```text
  brew cask
  brew formula
  npm 全局包
  gem 包
  ```

- 注意：`install` 这个命令名与系统 `$SYSTEM_USR_DIR/bin/install` 存在冲突风险。
  建议保留 `.command` 后缀，或放在明确的工具目录中调用。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 在脚本目录中执行：

  ```zsh
  ./【MacOS】install.command
  ```

- 如果已经自行加入 `PATH`，也可以执行：

  ```zsh
  【MacOS】install.command
  【MacOS】install.command [参数...]
  ```

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、Homebrew 第三方配置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 脚本顶部集中维护 [**Homebrew**](https://brew.sh) 第三方配置。

  ```zsh
  readonly -a BREW_CASKS=(
    hammerspoon
    flutter
    trex
    iina
    jdownloader
    codex-app # 图形化界面
    codex # 终端使用
    github-store
    jtool2
    motrix
    onlyoffice
    pot
    qlcolorcode
    temurin@17
  )

  readonly -a BREW_FORMULAE=(
    agg
    asciinema
    caddy
    cloudflared
    git-lfs
    gh
    nushell
    rbenv
    ruby
    node
    jenv
    openjdk
    openjdk@17
    openjdk@21
    fvm
    pnpm
    python
    python3
    python-tk
    pyinstaller
    pyside
    cocoapods
    fastlane
    mysql
    hugo
    yt-dlp
    ffmpeg
    cmake
    graphviz
    sevenzip
    go-task
    uv
    fzf
    glow
    lazygit
    dufs
    git-filter-repo
    nginx
    radare2
  )
  ```

- 维护规则：

  ```text
  brew cask：只在 BREW_CASKS 里写第三方名称
  brew formula：只在 BREW_FORMULAE 里写第三方名称
  ```

- 不要在数组里写完整命令。
  错误写法：

  ```zsh
  brew install git-lfs
  brew install iina
  ```

  正确写法：

  ```zsh
  git-lfs
  iina
  ```

- 菜单项会根据这两个数组自动生成，执行时会自动拼出：

  ```zsh
  brew install xxx
  brew install --cask xxx
  ```

- 少数需要 `tap` 或安装后置处理的 cask / formula，由脚本内部函数自动处理，不要在数组里写完整命令。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、当前 brew cask <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**Hammerspoon**](https://www.hammerspoon.org/)

- [**Flutter**](https://flutter.dev)

- [**trex**](https://formulae.brew.sh/cask/trex)

- [**IINA**](https://iina.io/download/) 是 macOS 视频播放器，单独安装可执行 `brew install iina`。

- [**JDownloader**](https://formulae.brew.sh/cask/jdownloader)
  下载管理工具，对应：

  ```zsh
  brew install --cask jdownloader
  ```

- [**Codex App**](https://formulae.brew.sh/cask/codex-app)
  图形化桌面工具，对应：

  ```zsh
  brew install --cask codex-app
  ```

- [**Codex CLI**](https://formulae.brew.sh/cask/codex)
  终端工具，对应：

  ```zsh
  brew install --cask codex
  ```

- [**GitHub Store**](https://github.com/OpenHub-Store/GitHub-Store)
  开源的 GitHub Releases 应用商店，对应：

  ```zsh
  brew tap OpenHub-Store/tap
  brew install --cask github-store
  xattr -dr com.apple.quarantine $APPLICATIONS_DIR/GitHub-Store.app
  ```

- `jtool2`
- [**Motrix**](https://motrix.app/)
- [**ONLYOFFICE**](https://www.onlyoffice.com)
- [**Pot**](https://pot-app.com/)
- [**QLColorCode**](https://github.com/sbarex/QLColorCode)
- `temurin@17`

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、当前 brew formula <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**agg**](https://github.com/asciinema/agg)
- [**asciinema**](https://asciinema.org)
- [**Caddy**](https://caddyserver.com)
- [**cloudflared**](https://github.com/cloudflare/cloudflared)
- [**git-lfs**](https://git-lfs.com)
- [**gh**](https://cli.github.com)
- [**nushell**](https://www.nushell.sh)
- [**rbenv**](https://github.com/rbenv/rbenv)
- [**Ruby**](https://www.ruby-lang.org)
- [**Node.js**](https://nodejs.org)
- [**jenv**](https://www.jenv.be)
- [**OpenJDK**](https://openjdk.org)
- `openjdk@17`
- `openjdk@21`
- [**fvm**](https://fvm.app)
- [**pnpm**](https://pnpm.io)
- [**Python**](https://www.python.org)
- `python3`
- `python-tk`。菜单按 Homebrew 当前 Python 公式解析并安装同版本 Tk 扩展。
- [**PyInstaller**](https://pyinstaller.org)
- [**PySide6**](https://doc.qt.io/qtforpython-6/)：Qt 官方 Python 绑定，Homebrew formula 名为 `pyside`。
- [**CocoaPods**](https://cocoapods.org)：Homebrew formula 名为 `cocoapods`。
- [**fastlane**](https://fastlane.tools)
- [**MySQL**](https://www.mysql.com)
- [**Hugo**](https://gohugo.io)
- [**yt-dlp**](https://github.com/yt-dlp/yt-dlp)
- [**FFmpeg**](https://ffmpeg.org)
- [**CMake**](https://cmake.org)
- [**Graphviz**](https://graphviz.org)
- [**sevenzip**](https://formulae.brew.sh/formula/sevenzip)
- [**go-task**](https://taskfile.dev)
- [**uv**](https://docs.astral.sh/uv/)
- [**fzf**](https://github.com/junegunn/fzf)
- [**Glow**](https://github.com/charmbracelet/glow)：终端 Markdown 阅读器，对应 `brew install glow`。
- [**lazygit**](https://github.com/jesseduffield/lazygit)
- [**dufs**](https://github.com/sigoden/dufs)
- [**git-filter-repo**](https://formulae.brew.sh/formula/git-filter-repo)
  用于重写 / 清理 [**Git**](https://git-scm.com) 仓库历史，例如移除误提交的大文件或敏感内容。
- [**nginx**](https://nginx.org)
- [**radare2**](https://www.radare.org/n/)

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、特殊处理 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**GitHub Store**](https://github.com/OpenHub-Store/GitHub-Store)
  安装 / 更新前会自动执行：

  ```zsh
  brew tap OpenHub-Store/tap
  ```

  安装 / 更新后会自动执行一次去隔离：

  ```zsh
  xattr -dr com.apple.quarantine $APPLICATIONS_DIR/GitHub-Store.app
  ```

- [**IINA**](https://iina.io/download/)
  如果 Homebrew 未登记 `iina`，但本机已经存在 `/Applications/IINA.app`，脚本会识别为本机已有 App 并跳过重复安装。

- [**fvm**](https://fvm.app)
  安装 / 更新前会自动执行：

  ```zsh
  brew tap leoafarias/fvm
  ```

- [**go-task**](https://taskfile.dev)
  安装 / 更新前会自动执行：

  ```zsh
  brew tap go-task/tap
  ```

  实际安装参数为：

  ```zsh
  go-task/tap/go-task
  ```

- [**rbenv**](https://github.com/rbenv/rbenv)
  安装 / 更新后自动写入初始化配置：

  ```zsh
  eval "$(rbenv init - zsh)"
  ```

- [**jenv**](https://www.jenv.be)
  安装 / 更新后自动写入初始化配置：

  ```zsh
  export PATH="$HOME/.jenv/bin:$PATH"
  eval "$(jenv init -)"
  ```

- [**OpenJDK**](https://openjdk.org) / `openjdk@17`
  安装 / 更新后会输出 [**Java**](https://www.java.com) 配置提示。

- [**fzf**](https://github.com/junegunn/fzf)
  安装 / 更新后自动写入 shell 配置：

  ```zsh
  key-bindings.zsh
  completion.zsh
  ```

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">七、菜单顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**fzf**](https://github.com/junegunn/fzf) 菜单固定为按显示顺序从上到下排列。

  ```text
  ✅ 全选安装
  Xcode Command Line Tools
  Xcode iOS 平台组件
  Oh My Zsh
  Homebrew
  brew cask：hammerspoon
  brew cask：flutter
  brew cask：trex
  brew cask：iina
  brew cask：jdownloader
  brew cask：codex-app
  brew cask：codex
  brew cask：github-store
  brew cask：jtool2
  brew cask：motrix
  brew cask：onlyoffice
  brew cask：pot
  brew cask：qlcolorcode
  brew cask：temurin@17
  brew formula：agg
  brew formula：asciinema
  brew formula：caddy
  brew formula：cloudflared
  brew formula：git-lfs
  brew formula：gh
  brew formula：nushell
  brew formula：rbenv
  brew formula：ruby
  brew formula：node
  brew formula：jenv
  brew formula：openjdk
  brew formula：openjdk@17
  brew formula：openjdk@21
  brew formula：fvm
  brew formula：pnpm
  brew formula：python
  brew formula：python3
  brew formula：python-tk
  brew formula：pyinstaller
  brew formula：pyside
  brew formula：cocoapods
  brew formula：fastlane
  brew formula：mysql
  brew formula：hugo
  brew formula：yt-dlp
  brew formula：ffmpeg
  brew formula：cmake
  brew formula：graphviz
  brew formula：sevenzip
  brew formula：go-task
  brew formula：uv
  brew formula：fzf
  brew formula：glow
  brew formula：lazygit
  brew formula：dufs
  brew formula：git-filter-repo
  brew formula：nginx
  brew formula：radare2
  Rosetta 2
  npm 全局包：quicktype
  npm 全局包：OpenCLI
  npm 全局包：CodeGraph
  gem 包：cocoapods
  Git LFS 初始化
  JobsKits 仓库
  手动下载页面
  ```

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">八、brew 相关顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- brew 相关部分固定为：

  ```text
  Homebrew
  brew cask：...
  brew formula：...
  ```

- 也就是先处理 [**Homebrew**](https://brew.sh)，再紧接着显示依托 [**Homebrew**](https://brew.sh) 安装的 cask 与 formula 依赖。

- [**Homebrew**](https://brew.sh) 已存在时，选择更新会依次执行：

  ```zsh
  brew update
  brew upgrade
  brew cleanup
  brew doctor
  brew -v
  ```

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">九、交互规则 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 启动时检查 [**fzf**](https://github.com/junegunn/fzf) 能否筛选并支持菜单所需选项。经 `list` 进入时优先复用已经体检的 fzf。如果需要准备 fzf，先发现或按提示准备 [**Homebrew**](https://brew.sh)，定向安装或修复后复检。

- 从 `list` 进入并选择部件后，脚本按实际任务准备 Node.js／npm、Ruby／RubyGems、Git／Git LFS 等必要工具。Apple 安装、许可和管理员授权由系统处理，选中的 Command Line Tools 与 iOS 平台组件会复检后继续。

- 菜单内使用：

  ```text
  Tab 多选
  Enter 确认
  ```

- 部件提示仍处于配置阶段时，按 `←` 返回功能选择菜单，放弃本轮待执行列表。开始安装、升级、打开下载页或写入 Shell 配置后，后续提示继续按当前部件流程执行。

- 选择 `✅ 全选安装` 后，会按菜单顺序依次处理所有部件。

- 部件原有安装、更新确认照常处理；`list` 中已选择部件的上游依赖按需补齐。当前部件失败时记录实际退出码，最终汇总未完成的部件。

- 已存在的第三方依赖升级会统一确认一次，不再逐项询问。

- 已存在第三方依赖的统一升级范围：

  ```text
  brew cask
  brew formula
  npm 全局包
  gem 包
  ```

- 普通安装 / 更新步骤的确认逻辑：

  ```text
  直接回车：执行安装 / 更新
  输入任意字符后回车：跳过
  ```

## <span id="jobs-toc-heading-11" data-jobs-toc="v2">十、npm 全局包 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `quicktype`
  依赖 [**npm**](https://www.npmjs.com)。从 `list` 运行时缺少健康 Node.js／npm 会定向准备；直接运行安装器时，可在同一安装菜单选择上游组件：

  ```text
  brew formula：node
  ```

- [**OpenCLI**](https://www.npmjs.com/package/@jackwener/opencli)
  npm 包名为：

  ```text
  @jackwener/opencli
  ```

  安装前会检查 [**Node.js**](https://nodejs.org) 主版本，要求：

  ```text
  Node.js >= 21
  ```

  如果版本不足，脚本会尝试通过 [**Homebrew**](https://brew.sh) 安装 / 升级 `node`。

  npm 按当前 Node.js 选择兼容的 OpenCLI 版本，并校验包声明的运行时要求。

  安装后会尝试输出版本：

  ```zsh
  opencli --version
  ```

  另外会提示浏览器自动化还需要手动安装 `Browser Bridge` 扩展，安装后可执行：

  ```zsh
  opencli doctor
  ```

- [**CodeGraph**](https://github.com/colbymchenry/codegraph)
  npm 包名为：

  ```text
  @colbymchenry/codegraph
  ```

  安装和统一升级均由 npm 按当前 Node.js 选择兼容版本。需要提权的 npm 操作用管理员主目录与独立缓存。普通用户的默认 `~/.npm/_cacache` 有异主或只读目录时，仅该命令改用 `~/Library/Caches/JobsMacEnv/npm`。保留显式缓存设置和原缓存。CodeGraph 写缓存失败时保留真实退出码，不自动提权或重放安装。

  ```zsh
  npm i -g --engine-strict @colbymchenry/codegraph
  ```

  安装后会尝试输出版本：

  ```zsh
  codegraph --version
  ```

  说明：这里只负责安装 CodeGraph 全局命令；进入具体项目后，如需生成项目索引，再执行：

  ```zsh
  codegraph init -i
  ```

## <span id="jobs-toc-heading-12" data-jobs-toc="v2">十一、gem 包 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**CocoaPods**](https://cocoapods.org)
  依赖 [**RubyGems**](https://rubygems.org) 的 `gem` 命令。

  不存在时执行安装：

  ```zsh
  sudo gem install cocoapods
  ```

  已存在且选择统一升级时执行：

  ```zsh
  sudo gem update cocoapods
  ```

## <span id="jobs-toc-heading-13" data-jobs-toc="v2">十二、Git LFS 初始化 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**Git LFS**](https://git-lfs.com) 初始化部件会检查：

  ```text
  git
  git lfs
  ```

- 如果 `git-lfs` 不存在，会提示先选择：

  ```text
  brew formula：git-lfs
  ```

- 初始化 / 刷新时会执行：

  ```zsh
  git lfs install
  git config --global core.compression 0
  git config --global http.postBuffer 524288000
  ```

## <span id="jobs-toc-heading-14" data-jobs-toc="v2">十三、JobsKits 仓库 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 默认工作目录：

  ```zsh
  ~/Desktop/JobsKits
  ```

- 会处理以下仓库：

  ```text
  JobsSoftware.MacOS
  JobsMacEnvVarConfig
  ```

- 仓库不存在时会克隆。

- 仓库已存在时会询问是否执行：

  ```zsh
  git pull --ff-only
  ```

- 如果检测到 `JobsMacEnvVarConfig/【MacOS】install.command`，会询问是否添加可执行权限：

  ```zsh
  chmod +x 【MacOS】install.command
  ```

- 不会递归执行 `JobsMacEnvVarConfig/【MacOS】install.command`，避免自调用死循环。

## <span id="jobs-toc-heading-15" data-jobs-toc="v2">十四、手动下载页面 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [**Visual Studio Code**](https://code.visualstudio.com/)
- [**Android Studio**](https://developer.android.com/studio?hl=zh-cn)
- [**Python**](https://www.python.org/downloads/)
- [**Codex++**](https://github.com/BigPizzaV3/CodexPlusPlus)

## <span id="jobs-toc-heading-16" data-jobs-toc="v2">十五、网络前置检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 安装 [**Homebrew**](https://brew.sh) / [**Oh My Zsh**](https://ohmyz.sh) 前，会检查：

  ```text
  raw.githubusercontent.com
  ```

- 拉取 [**GitHub**](https://github.com) 仓库前，会检查：

  ```text
  github.com
  ```

- 如果网络不可达，脚本会直接提示并退出对应流程，避免后续命令假失败。

## <span id="jobs-toc-heading-17" data-jobs-toc="v2">十六、结构约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 运行时打印的自述已经写死在 `【MacOS】install.command` 内部，不依赖同级 `README.md`。

- 本 `README.md` 只用于源码浏览、维护说明和当前流程说明。

- 日志路径：

  ```zsh
  $TMPDIR/install.log
  ```

## <span id="jobs-toc-heading-18" data-jobs-toc="v2">十七、流程图 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 主流程：

  ```mermaid
  flowchart TD
      A([启动 【MacOS】install.command]) --> B[打印内置自述]
      B --> C[等待回车继续]
      C --> D[准备 fzf 菜单运行环境]

      D --> F{fzf 能否筛选及支撑所需选项}
      F -->|需修复| E[按需准备 Homebrew]
      E --> F1[定向安装或修复 fzf 并复检]
      F -->|健康| G[显示 fzf 多选菜单]
      F1 -->|复检通过| G

      G --> H{选择内容}
      H -->|选择 ✅ 全选安装| I[展开全部菜单项]
      H -->|手动多选| J[保留已选菜单项]

      I --> K[按菜单顺序逐项处理]
      J --> K

      K --> L{当前部件是否已存在}
      L -->|不存在| M{单项确认安装}
      L -->|已存在且属于第三方依赖| N{本轮是否已统一确认}
      L -->|已存在且非第三方依赖| O{单项确认更新}

      N -->|未确认| P{统一确认是否升级}
      N -->|已确认升级| Q[执行升级]
      N -->|已确认跳过| R[跳过当前部件]

      P -->|直接回车| Q
      P -->|输入任意字符后回车| R

      M -->|直接回车| S[执行安装]
      M -->|输入任意字符后回车| R

      O -->|直接回车| Q
      O -->|输入任意字符后回车| R

      S --> T{是否还有下一个部件}
      Q --> T
      R --> T

      T -->|有| K
      T -->|无| U[输出收尾摘要]
      U --> V([结束])
  ```

- brew 相关部件顺序：

  ```mermaid
  flowchart TD
      A[Homebrew] --> B[BREW_CASKS 自动生成]
      B --> C[BREW_FORMULAE 自动生成]
  ```

- 第三方依赖已存在时的统一升级确认：

  ```mermaid
  flowchart TD
      A[检测到已存在的第三方依赖] --> B{本轮是否已有统一选择}
      B -->|没有| C{是否统一升级}
      C -->|直接回车| D[记录：本轮统一升级]
      C -->|输入任意字符后回车| E[记录：本轮统一跳过]
      B -->|已有统一升级| D
      B -->|已有统一跳过| E
      D --> F[后续已存在依赖直接升级，不再询问]
      E --> G[后续已存在依赖直接跳过，不再询问]
  ```

- [**OpenCLI**](https://www.npmjs.com/package/@jackwener/opencli) 安装流程：

  ```mermaid
  flowchart TD
      A[npm 全局包：OpenCLI] --> B{Node.js 与 npm 能否运行}
      B -->|从 list 进入且需修复| C[定向准备 Node.js 与 npm]
      C -->|复检通过| D{Node.js 主版本是否 >= 21}
      B -->|健康| D
      D -->|否| E[尝试通过 Homebrew 安装 / 升级 node]
      E --> F{升级后是否满足}
      F -->|否| G[跳过 OpenCLI 安装]
      F -->|是| H[安装 / 更新 @jackwener/opencli]
      D -->|是| H
      H --> I{opencli 命令是否可用}
      I -->|可用| J[输出 opencli --version]
      I -->|不可用| K[提示重新打开终端或检查 npm global bin]
  ```

- [**CodeGraph**](https://github.com/colbymchenry/codegraph) 安装流程：

  ```mermaid
  flowchart TD
      A[npm 全局包：CodeGraph] --> B{Node.js 与 npm 能否运行}
      B -->|从 list 进入且需修复| C[定向准备 Node.js 与 npm]
      C -->|复检通过| D{全局包是否已存在}
      B -->|健康| D
      D -->|不存在| E[确认后安装兼容的 CodeGraph]
      D -->|已存在| F{是否已统一确认升级}
      F -->|统一升级| E
      F -->|统一跳过| G[跳过 CodeGraph]
      E --> H{codegraph 命令是否可用}
      H -->|可用| I[输出 codegraph --version]
      H -->|不可用| J[提示重新打开终端或检查 npm global bin]
  ```

[**Homebrew**](https://brew.sh/) 安装路径由用户选择：已有可运行安装时复用；确实需要安装时先强提示，只有精确输入大写 `YES` 才选择系统标准目录，其它输入或直接回车选择当前用户的 `.local/homebrew`。`YES` 只表示选择路径，权限与密码由官方安装器实际处理；有管理员权限也可以选用户目录。选定路径失败立即停止，不自动切换；`Ctrl+C` / 输入结束取消整个任务。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

必需 Homebrew 的获取沿用本入口已有授权和安装路径选择：系统安装器按出口选择候选，镜像脚本需与官方内容逐字节一致。用户目录安装从官方元数据解析目标版本，镜像获取仅使用已核对的提交，保留官方远端。用户目录只获取固定官方 release tag，在本轮私有暂存仓复用已收 Git 对象。临时网络错误持续退避（上限 30 秒），按 Ctrl+C 取消；本地、权限、认证、证书、版本及日志写入确定错误停止。获取成功后安装或业务只执行一次，不重放整个入口；终端显示真实进度，日志保持纯文本。

Homebrew 下载按当前公网出口选源。仅中国大陆出口优先测试清华和中科大镜像。境外和地区未知时只测官方线路，低速或失败重试也不访问大陆镜像。跳过更新且无需下载时不探测。保留用户显式源，不改全局配置。 RubyGems 只为本次命令选择公共源，不改用户源列表。 交互终端的退出码零绿、非零红，日志为纯文本。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

### <span id="jobs-toc-heading-19" data-jobs-toc="v2">Flutter SDK获取与网络</span><!-- jobs-toc:heading-end -->

Flutter SDK首次自举、FVM SDK安装和Flutter维护在获取前探测真实来源并选择当前任务路线，网络失败持续重试，Ctrl+C/终止信号取消。健康缓存可直接使用；run/pub/analyze/build等业务只执行一次。库被source时不下载、不更改父Shell代理或源。Brew Flutter cask通过`brew info --json=v2 --cask flutter`读取真实URL，仅比较连接路线，Brew原URL和SHA校验保留；更新入口继续沿用原双栈回退及结果统计。固定FVM版本缓存继续保留pin。部署时需携带完整`scripts/_lib`内三个SDK网络模块目录。
