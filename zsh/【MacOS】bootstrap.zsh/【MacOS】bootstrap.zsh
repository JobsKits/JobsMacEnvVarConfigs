# shell: zsh
# 模块自述：只供 source，沿用原交互式启动和只读健康发现；不增加询问。
# 加载时初始化集中于本函数，保持模块内部原语句顺序。
jobs_initialize_bootstrap() {
  # JobsMacEnv 启动层
  # 这里放最基础、最稳定、适合全局执行的初始化逻辑

  # 仅交互式 shell 处理 UI / cd / 提示等动作
  [[ -o interactive ]] || return 0

  # Terminal.app 可能从旧脚本继承整组禁色变量，仅在系统登录窗口解除这组残留。
  # 保留单独的 NO_COLOR、显式纯文本、子 Shell 及自动化任务的设置。
  if [[ -o login && -t 0 && -t 1 && -t 2 && "$TERM_PROGRAM" == Apple_Terminal &&
        -n "$TERM" && "$TERM" != dumb && -n "${TERM_SESSION_ID:-}" &&
        "${NO_COLOR:-}" == 1 && "${FORCE_COLOR:-}" == 0 && "${CLICOLOR:-}" == 0 &&
        "${ANSI_COLORS_DISABLED:-}" == 1 && "${npm_config_color:-}" == false &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${JOBS_PLAIN_OUTPUT:-0}" != 1 &&
        "${IS_SOURCETREE_RUNTIME:-0}" != 1 && -z "${(k)parameters[(I)SOURCETREE*]}" &&
        -z "${(k)parameters[(I)SOURCE_TREE*]}" &&
        "$(/bin/ps -p "$PPID" -o comm= 2>/dev/null)" == login ]]; then
    unset NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
  fi

  # Oh My Zsh（存在才启用）
  if [[ -d "$HOME/.oh-my-zsh" ]]; then
    export ZSH="$HOME/.oh-my-zsh"
    : "${ZSH_THEME:=robbyrussell}"
    typeset -ga plugins
    if (( ${plugins[(Ie)git]} == 0 )); then
      plugins+=(git)
    fi
    source "$ZSH/oh-my-zsh.sh"
  fi

  # Homebrew shellenv（Apple Silicon / Intel 自动兼容）
  # 输出当前脚本内的 Homebrew 健康诊断。
  jobs_brew_note() {
    print -u2 -r -- "ℹ $*"
  }
  # 验证 Homebrew 命令和真实前缀均可用。
  jobs_brew_candidate_ok() {
    local candidate="$1" prefix
    [[ -n "$candidate" && -x "$candidate" ]] || return 1
    HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --version >/dev/null 2>&1 || return 1
    prefix="$("$candidate" --prefix 2>/dev/null)" || return 1
    [[ "$prefix" == /* && -d "$prefix" ]]
  }
  # 在当前脚本内发现健康 Homebrew，不触发安装或升级。
  jobs_brew_find() {
    local candidate
    local -a candidates
    candidates=("${JOBS_HOMEBREW_BIN:-}" "$(command -v brew 2>/dev/null)" /opt/homebrew/bin/brew /usr/local/bin/brew
      "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}/bin/brew" "$HOME/.homebrew/bin/brew")
    for candidate in "${candidates[@]}"; do
      if jobs_brew_candidate_ok "$candidate"; then
        print -r -- "$candidate"
        return 0
      fi
    done
    return 1
  }
  jobs_bootstrap_brew() {
    local brew_bin="" brew_env=""
    brew_bin="$(jobs_brew_find)" || return 0
    brew_env="$("$brew_bin" shellenv)" || return 0
    eval "$brew_env"
  }

  jobs_bootstrap_brew
}

jobs_initialize_bootstrap
