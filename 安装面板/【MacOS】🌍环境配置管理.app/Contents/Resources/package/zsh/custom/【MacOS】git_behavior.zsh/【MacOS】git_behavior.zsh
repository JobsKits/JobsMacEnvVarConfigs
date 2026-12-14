# shell: zsh
# 模块自述：只供 source，为交互式 zsh 提供独立的 jgit 和字符集设置。
jobs_initialize_git_behavior() {
  [[ -o interactive ]] || return 0

  # 重载时清除旧版自己挂载的入口，保留用户的其它 PATH 项与函数。
  local strategy_bin="${JOBS_MAC_ENV_HOME:-$HOME/.JobsMacEnv}/Scripts/_lib/jobs_git_network_strategy/bin"
  local directory
  local -a native_path=()
  for directory in "${path[@]}"; do
    if [[ -n "$directory" && "${directory:A}" == "${strategy_bin:A}" ]]; then
      continue
    fi
    native_path+=("$directory")
  done
  if (( ${#native_path} != ${#path} )); then
    path=("${native_path[@]}")
    rehash
  fi

  local legacy_git_source="${functions_source[git]-}"
  if [[ -n "$legacy_git_source" && "${legacy_git_source:A}" == "${${(%):-%x}:A}" &&
        "${functions[git]-}" == $'\t''command git -c core.quotepath=false "$@"' ]]; then
    unfunction git
  fi

  jobs_locale_is_utf8() {
    local value="${1:-}"
    value="${value:l}"
    [[ "$value" == *utf-8* || "$value" == *utf8* ]]
  }

  # 终端字符集优先保持用户现有语言，只在缺少 UTF-8 语义时补齐编码。
  if ! jobs_locale_is_utf8 "${LC_CTYPE:-}"; then
    export LC_CTYPE="${JOBS_TERMINAL_LC_CTYPE:-UTF-8}"
  fi

  if [[ -z "${LANG:-}" || "${LANG:l}" == "c" || "${LANG:l}" == "posix" ]]; then
    export LANG="${JOBS_TERMINAL_LANG:-zh_CN.UTF-8}"
  fi

  unfunction jobs_locale_is_utf8 2>/dev/null || true
}

# 显式运行 Jobs 的网络选路和中文路径显示；Git 配置仅作用于本次调用。
jgit() {
  local strategy="${JOBS_MAC_ENV_HOME:-$HOME/.JobsMacEnv}/Scripts/_lib/jobs_git_network_strategy/bin/git"
  if [[ "${JOBS_GIT_QUOTEPATH_FIX:-true}" == true ]]; then
    set -- -c core.quotepath=false "$@"
  fi
  if [[ -x "$strategy" ]]; then
    "$strategy" "$@"
  else
    command git "$@"
  fi
}

jobs_initialize_git_behavior
