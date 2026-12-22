# shell: zsh
# 模块自述：只供 source；定义会话命令，不主动读写用户文件或等待输入。
jobs_prompt_color_ready() {
  env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)' && return 1
  [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]
}
# 仅渲染展示流；color由调用者按实际TTY能力决定，日志传0。
jobs_url_format() {
  LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="${1:-0}" -v lines="${2:-1}" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 题干分段前临时遮蔽地址，地址里的 Enter、/、?、= 不参与选项识别。
    function urlProtect(value, output, at, size, token, marker, number, original) {
      urlProtectedCount = 0; output = ""; original = value; number = 0
      while (match(value, urlPattern)) {
        at = RSTART; size = RLENGTH; token = urlTrim(substr(value, at, size))
        do { marker = sprintf("%c", 2) "U" ++number sprintf("%c", 3) } while (index(original, marker))
        urlProtected[++urlProtectedCount] = token; urlMarkers[urlProtectedCount] = marker
        output = output substr(value, 1, at - 1) marker
        value = substr(value, at + length(token))
      }
      return output value
    }
    function urlRestore(value, idx, token, at) {
      for (idx = urlProtectedCount; idx > 0; idx--) {
        token = urlMarkers[idx]
        while ((at = index(value, token))) value = substr(value, 1, at - 1) urlProtected[idx] substr(value, at + length(token))
      }
      return value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN { esc = sprintf("%c", 27); first = 1; urlInit() }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", urlRender(pending)
        pending = $0; first = 0
      } else {
        if (!lines && !first) printf "\n"
        printf "%s", urlRender($0)
        if (lines) printf "\n"
        first = 0
      }
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", urlRender(pending)
      }
    }
  '
}
# 只在真正交互展示流上着色；读取与机器输出不经过此函数。
jobs_url_stream() {
  local url_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then url_color=1; fi
  jobs_url_format "$url_color" "${1:-1}"
}

# JobsMacEnv session private library. Do not call directly.
jobs_session_save_impl() {
  local files=(
    "$HOME/.bash_profile"
    "$HOME/.bashrc"
    "$HOME/.zshrc"
    "$HOME/.profile"
  )
  for file in "${files[@]}"; do
    if [[ -f "$file" ]]; then
      source "$file"
      echo -e "\033[1;32m✅ 已加载配置文件：file://$file\033[0m" | jobs_url_stream
    else
      echo -e "\033[1;33m⚠️ 未找到配置文件：file://$file\033[0m" | jobs_url_stream
    fi
  done
  echo -e "\n📎 ⌘Command + 点击路径可打开对应文件（macOS Terminal 支持）"
}

# 用用户当前 Shell 重新开启登录会话。
jobs_session_rb_impl() {
  exec -l "$SHELL"
}
# 打开当前用户 Bash 配置供编辑。
jobs_session_a_impl() {
  open "$HOME/.bash_profile"
}
# 打开当前用户 zsh 配置供编辑。
jobs_session_b_impl() {
  open "$HOME/.zshrc"
}
# 从开发目录或 Xcode 应用根目录定位新旧模拟器入口。
jobs_session_simulator_app_for_developer_dir() {
  emulate -L zsh
  local developer_dir="${1%/}"
  local candidate=""

  [[ "$developer_dir" == *.app ]] && developer_dir="$developer_dir/Contents/Developer"
  [[ -d "$developer_dir" ]] || return 1

  for candidate in \
    "$developer_dir/../Applications/DeviceHub.app" \
    "$developer_dir/Applications/DeviceHub.app" \
    "$developer_dir/Applications/Simulator.app" \
    "$developer_dir/../Applications/Simulator.app"; do
    if [[ -d "$candidate" ]]; then
      print -r -- "${candidate:A}"
      return 0
    fi
  done
  return 1
}
# 优先使用显式开发目录和当前 Xcode，随后检查常见安装位置。
jobs_session_find_simulator_app() {
  emulate -L zsh
  setopt NULL_GLOB
  local developer_dir=""
  local xcode_app=""

  if [[ -n "${DEVELOPER_DIR:-}" ]]; then
    jobs_session_simulator_app_for_developer_dir "$DEVELOPER_DIR" && return 0
    print -u2 -r -- "✖ DEVELOPER_DIR 中未找到 Device Hub 或 Simulator：$DEVELOPER_DIR"
    return 1
  fi

  developer_dir="$(xcode-select -p 2>/dev/null)"
  if [[ -n "$developer_dir" ]]; then
    jobs_session_simulator_app_for_developer_dir "$developer_dir" && return 0
  fi

  for xcode_app in \
    /Applications/Xcode*.app \
    "$HOME"/Applications/Xcode*.app \
    /Applications/Xcodes/Xcode*.app; do
    jobs_session_simulator_app_for_developer_dir "$xcode_app" && return 0
  done
  return 1
}

jobs_session_find_xcode_developer_dir() {
  emulate -L zsh
  setopt NULL_GLOB
  local candidate selected=''
  if [[ -n "${DEVELOPER_DIR:-}" ]]; then
    candidate="$DEVELOPER_DIR"
    [[ "$candidate" != *.app ]] || candidate+='/Contents/Developer'
    [[ -x "$candidate/usr/bin/xcodebuild" ]] || return 1
    print -r -- "$candidate"
    return 0
  fi
  selected="$(/usr/bin/xcode-select -p 2>/dev/null)" || selected=''
  for candidate in "$selected" /Applications/Xcode*.app/Contents/Developer \
      "$HOME"/Applications/Xcode*.app/Contents/Developer /Applications/Xcodes/Xcode*.app/Contents/Developer; do
    [[ -n "$candidate" && -x "$candidate/usr/bin/xcodebuild" ]] || continue
    print -r -- "$candidate"
    return 0
  done
  return 1
}

# 账号和安装许可由 App Store 处理；当前流程在安装完成后继续。
jobs_session_ensure_xcode_app() {
  if xcode_developer_dir="$(jobs_session_find_xcode_developer_dir)"; then
    return 0
  fi
  if [[ -n "${DEVELOPER_DIR:-}" ]]; then
    print -u2 -r -- "✖ 已指定的 DEVELOPER_DIR 缺少完整 Xcode：$DEVELOPER_DIR"
    return 1
  fi
  [[ -t 0 && -t 2 ]] || { print -u2 -r -- '✖ 安装完整 Xcode 需要在交互终端通过 App Store 授权。'; return 1; }
  print -u2 -r -- '➤ 已打开 Mac App Store 的 Xcode 安装页，请在原生界面完成安装。当前命令会自动复检并继续；Ctrl+C 取消等待。'
  /usr/bin/open 'macappstore://itunes.apple.com/app/id497799835' || return $?
  until xcode_developer_dir="$(jobs_session_find_xcode_developer_dir)"; do
    /bin/sleep 5 || return $?
  done
}

jobs_session_prepare_xcode_ios() {
  local sdk_name="$1" developer_bin sdk_path xcode_developer_dir
  if (( ${+JOBS_XCODE_IOS_SDK_DOWNLOADED} )); then
    JOBS_XCODE_IOS_SDK_DOWNLOADED=0
  fi
  jobs_session_ensure_xcode_app || return $?
  export DEVELOPER_DIR="$xcode_developer_dir"
  developer_bin="$DEVELOPER_DIR/usr/bin/xcodebuild"
  local -a apple_admin=()
  (( EUID == 0 )) || apple_admin=(/usr/bin/sudo)
  if ! "$developer_bin" -license check >/dev/null 2>&1; then
    [[ -t 0 && -t 2 ]] || { print -u2 -r -- '✖ Xcode 许可需要交互确认。'; return 1; }
    print -u2 -r -- '➤ Xcode 许可需要本人在 Apple 提示中确认。'
    "${apple_admin[@]}" "$developer_bin" -license || return $?
    "$developer_bin" -license check || return $?
  fi
  if ! "$developer_bin" -checkFirstLaunchStatus >/dev/null 2>&1; then
    if (( EUID != 0 )) && [[ ! -t 0 || ! -t 2 ]]; then
      print -u2 -r -- '✖ Xcode 首次启动组件需要管理员在交互终端授权。'
      return 1
    fi
    print -u2 -r -- '➤ 正在准备 Xcode 首次启动组件。'
    "${apple_admin[@]}" "$developer_bin" -runFirstLaunch || return $?
    "$developer_bin" -checkFirstLaunchStatus || return $?
  fi
  "$developer_bin" -version || return $?
  sdk_path="$(/usr/bin/xcrun --sdk "$sdk_name" --show-sdk-path 2>/dev/null)" || sdk_path=''
  if [[ ! -d "$sdk_path" ]]; then
    print -u2 -r -- "➤ 当前 Xcode 缺少 $sdk_name，开始准备 iOS 平台。"
    "$developer_bin" -downloadPlatform iOS || return $?
    sdk_path="$(/usr/bin/xcrun --sdk "$sdk_name" --show-sdk-path)" || return $?
    [[ -d "$sdk_path" ]] || { print -u2 -r -- "✖ $sdk_name 路径复检失败：$sdk_path"; return 1; }
    if (( ${+JOBS_XCODE_IOS_SDK_DOWNLOADED} )); then
      JOBS_XCODE_IOS_SDK_DOWNLOADED=1
    fi
  fi
}

jobs_session_list_ios_runtimes() {
  local runtimes
  runtimes="$(/usr/bin/xcrun simctl list runtimes)" || return $?
  print -r -- "$runtimes" | /usr/bin/awk '/^[[:space:]]*iOS[[:space:]]/ && tolower($0) !~ /unavailable/'
}

jobs_session_download_ios_runtime() {
  local download_log="$1"
  shift
  local retry_lib="${${(%):-%x}:A:h:h}/【MacOS】SDK获取重试.zsh/【MacOS】SDK获取重试.zsh"
  [[ -r "$retry_lib" ]] || { print -u2 -r -- "✖ 缺少随包 SDK 下载模块：$retry_lib"; return 1; }
  source "$retry_lib" || return $?
  jobs_sdk_retry 'iOS Simulator Runtime' "$download_log" jobs_session_run_runtime_download "$download_log" "$@"
}

jobs_session_run_runtime_download() {
  local download_log="$1" developer_bin="$2"
  shift 2
  local -a results
  "$developer_bin" -downloadPlatform iOS "$@" 2>&1 | /usr/bin/tee -a "$download_log"
  results=("${pipestatus[@]}")
  (( results[2] == 0 )) || return "$results[2]"
  return "$results[1]"
}
# 按完整路径启动 Xcode 27 Device Hub 或旧版 Simulator，并保留失败状态。
jobs_session_i_impl() {
  emulate -L zsh
  local simulator_app runtimes download_log
  local -x DEVELOPER_DIR="${DEVELOPER_DIR:-}"
  local launch_status=0 JOBS_XCODE_IOS_SDK_DOWNLOADED=0
  jobs_session_prepare_xcode_ios iphonesimulator || return $?
  simulator_app="$(jobs_session_simulator_app_for_developer_dir "$DEVELOPER_DIR")" || {
    print -u2 -r -- "✖ Xcode 中缺少 Device Hub / Simulator：$DEVELOPER_DIR"
    return 1
  }
  runtimes="$(jobs_session_list_ios_runtimes)" || return $?
  if [[ -z "$runtimes" ]] && (( ! JOBS_XCODE_IOS_SDK_DOWNLOADED )); then
    local developer_bin="$DEVELOPER_DIR/usr/bin/xcodebuild" help_text
    help_text="$("$developer_bin" -help 2>&1)" || :
    [[ "$help_text" == *-downloadPlatform* ]] || { print -u2 -r -- '✖ 此 Xcode 缺少自动下载 Runtime 的能力。'; return 1; }
    download_log="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-simulator-download.XXXXXXXX")" || return $?
    print -u2 -r -- "➤ 缺少可用 iOS Runtime，开始下载。日志：$download_log"
    jobs_session_download_ios_runtime "$download_log" "$developer_bin" || return $?
    runtimes="$(jobs_session_list_ios_runtimes)" || return $?
  fi
  [[ -n "$runtimes" ]] || { print -u2 -r -- '✖ simctl 未找到可用 iOS Runtime。'; return 1; }

  print -r -- "➤ 打开模拟器：$simulator_app"
  open -a "$simulator_app" "$@"
  launch_status=$?
  if (( launch_status != 0 )); then
    print -r -- "✖ 启动失败（退出码 $launch_status）：$simulator_app" | jobs_url_stream >&2
  fi
  return "$launch_status"
}
