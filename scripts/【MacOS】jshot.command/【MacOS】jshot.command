#!/bin/zsh
# shell: zsh
# 脚本自述：
# - 脚本名称：网页整页截图（jshot）。
# - 核心用途：打开浏览器地址或本地文件，将完整滚动页面保存为一张 PNG。
# - 影响范围：连接经许可的 Chrome 标签页或启动独立浏览器，写入所选输出路径。
# - 运行提示：保存位置回车使用系统桌面，交互保存后继续等待下一个目标，Ctrl+C 结束。
# >>> Jobs Homebrew regional downloads >>>
# 仅在已决定下载时查出口。响应只取地区码，不记录 IP。
jobs_brew_region() {
  local region="" trace=""
  trace="$(/usr/bin/curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
    https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || trace=""
  region="$(printf '%s\n' "$trace" | LC_ALL=C /usr/bin/awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) code=substr($0,5)} END{if (n==1) print code}')"
  case "$region" in XX|T1|'') printf '%s\n' unknown ;; *) printf '%s\n' "$region" ;; esac
}

# 保留用户环境和 brew.env 中的源、认证、代理与空值，不转发凭据。
jobs_brew_pinned() {
  local prefix="$1" cfg base="${XDG_CONFIG_HOME:-${HOMEBREW_XDG_CONFIG_HOME:-}}"
  local keys='HOMEBREW_(API_DOMAIN|BOTTLE_DOMAIN|ARTIFACT_DOMAIN(_NO_FALLBACK)?|BREW_GIT_REMOTE|CORE_GIT_REMOTE|NO_INSTALL_FROM_API|CURLRC|CURL_PATH|CURL_SPEED_(TIME|LIMIT)|DOCKER_REGISTRY_(BASIC_AUTH_)?TOKEN|GITHUB_PACKAGES_AUTH)'
  [ -z "${HOMEBREW_API_DOMAIN+x}\
${HOMEBREW_BOTTLE_DOMAIN+x}\
${HOMEBREW_ARTIFACT_DOMAIN+x}\
${HOMEBREW_ARTIFACT_DOMAIN_NO_FALLBACK+x}\
${HOMEBREW_CURLRC+x}\
${HOMEBREW_CURL_PATH+x}\
${HOMEBREW_DOCKER_REGISTRY_TOKEN+x}\
${HOMEBREW_DOCKER_REGISTRY_BASIC_AUTH_TOKEN+x}\
${HOMEBREW_GITHUB_PACKAGES_AUTH+x}\
${HOMEBREW_BREW_GIT_REMOTE+x}\
${HOMEBREW_CORE_GIT_REMOTE+x}\
${HOMEBREW_NO_INSTALL_FROM_API+x}\
${HOMEBREW_CURL_SPEED_TIME+x}\
${HOMEBREW_CURL_SPEED_LIMIT+x}" ] || return 0
  if [ -n "$base" ]; then base="$base/homebrew"; else base="$HOME/.homebrew"; fi
  for cfg in /etc/homebrew/brew.env "$prefix/etc/homebrew/brew.env" "$base/brew.env"; do
    [ -e "$cfg" ] || continue
    [ -r "$cfg" ] || return 0
    /usr/bin/grep -Eiq "^[[:space:]]*(export[[:space:]]+)?($keys|(http|https|all|no)_proxy)[[:space:]]*(=|$)" "$cfg" && return 0
  done
  return 1
}

# 只采信完整的首段与文件类型。探测样本不写入 Homebrew 缓存。
jobs_brew_sample() {
  local url="$1" family="$2" sample="$3" stats magic
  shift 3
  case "$url" in
    https://ghcr.io/v2/homebrew/core/*) set -- -H 'Authorization: Bearer QQ==' ;;
    *) set -- ;;
  esac
  stats="$(/usr/bin/curl -q -fsSL --proto '=https' --proto-redir '=https' "--$family" "$@" \
    --connect-timeout 2 --max-time 4 --range 0-65535 --max-filesize 65536 \
    -D "$sample.headers" -o "$sample" -w '%{http_code} %{size_download} %{speed_download}' "$url" 2>/dev/null)" || return 1
  case "$stats" in '206 65536 '*) ;; *) return 1 ;; esac
  LC_ALL=C /usr/bin/grep -Eiq '^content-range:[[:space:]]*bytes 0-65535/[0-9]+[[:space:]]*$' "$sample.headers" || return 1
  magic="$(/usr/bin/od -An -tx1 -N2 "$sample" | /usr/bin/tr -d '[:space:]')"
  case "$url/$magic" in *.json/7b*|*.json/5b*|*.tar.gz/1f8b|*/blobs/sha256:*/1f8b) ;; *) return 1 ;; esac
  stats="${stats##* }"
  printf '%s\n' "${stats%%.*}"
}

# 从当前 brew 解析的实际包名和摘要构造等价探测。未识别时仅验证 API。
jobs_brew_object() {
  local binary="$1" action="$2" item="" filename="" tag="" blob="" cached
  local cache="${HOMEBREW_CACHE:-$HOME/Library/Caches/Homebrew}"
  shift 2
  for cached in "$cache"/api/internal/packages.*.jws.json; do
    [ -f "$cached" ] || continue
    cached="${cached##*/}"
    case "$cached" in *[!a-zA-Z0-9._-]*) continue ;; esac
    mirror_path="api/internal/$cached"
    direct="https://formulae.brew.sh/$mirror_path"
    break
  done
  case "$action" in install|upgrade|reinstall|fetch) ;; *) return 0 ;; esac
  for item in "$@"; do
    case "$item" in --cask|--build-from-source|-s) return 0 ;; -*) item=""; continue ;; *) break ;; esac
  done
  if [ -z "$item" ] && [ "$action" = upgrade ]; then
    item="$("$binary" outdated --formula --quiet 2>/dev/null | /usr/bin/sed -n '1p')" || return 0
  fi
  item="${item#homebrew/core/}"
  case "$item" in ''|-*|*[!a-zA-Z0-9_.@-]*) return 0 ;; esac
  filename="$("$binary" --cache --formula "$item" 2>/dev/null)" || return 0
  filename="${filename##*/}"
  case "$filename" in *[!a-zA-Z0-9_.@-]*) return 0 ;; *--"$item"--*.bottle*.tar.gz) ;; *) return 0 ;; esac
  filename="${filename#*--}"
  tag="${filename%.bottle*}"
  tag="${tag##*.}"
  [ -x /usr/bin/jq ] || return 0
  blob="$("$binary" info --formula --json=v2 "$item" 2>/dev/null | /usr/bin/jq -er --arg tag "$tag" --arg name "$item" '
    .formulae[0] | select(.tap=="homebrew/core" and .name==$name) | .bottle.stable.files[$tag] |
    select(.sha256 | test("^[a-f0-9]{64}$")) | select(.url==("https://ghcr.io/v2/homebrew/core/"+($name | gsub("@";"/"))+"/blobs/sha256:"+ .sha256)) | .url' 2>/dev/null)" || return 0
  direct="$blob"
  mirror_path="${item//@/%40}-${filename#*--}"
}

# 同一组 IPv4/IPv6 并行试取。仅明确大陆出口时探测境内镜像，重试也遵守地区限制。
jobs_brew_routes() (
  [ -z "${ZSH_VERSION:-}" ] || setopt LOCAL_OPTIONS NO_NOMATCH
  local IFS=" " url=""
  local binary="$1" prefix region group groups root family work speed best=0 pid pids="" n=0
  local mirror_path=api/formula.jws.json direct=https://formulae.brew.sh/api/formula.jws.json
  local tuna=https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles ustc=https://mirrors.ustc.edu.cn/homebrew-bottles
  export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_API_AUTO_UPDATE_SECS=86400
  prefix="$("$binary" --prefix 2>/dev/null)" || return 1
  case "$prefix" in /*) ;; *) return 1 ;; esac
  if jobs_brew_pinned "$prefix"; then printf '%s\n' pinned; return 0; fi
  for url in "$@"; do
    case "$url" in
      "$binary"|homebrew/core/*|homebrew/cask/*) ;;
      */*|--dry-run|--help) printf '%s\n' pinned; return 0 ;;
    esac
  done
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  groups=direct
  case "$region" in
    CN|cn)
      groups="mirror direct"
      [ -z "${JOBS_BREW_AVOID:-}" ] && [ "${JOBS_BREW_RETRY_ROUND:-1}" = 1 ] || groups=all ;;
  esac
  jobs_brew_object "$@" || return 1
  work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-brew-probe.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$work"/probe*; /bin/rmdir "$work" 2>/dev/null || :' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  printf 'Homebrew 出口 %s，探测 %s\n' "$region" "$mirror_path" >&2
  : > "$work/probe0.ok" || return 1
  for group in $(printf '%s\n' "$groups"); do
    pids=""
    for root in official "$tuna" "$ustc"; do
      case "$group/$root" in direct/https:*|mirror/official) continue ;; esac
      [ "$groups" = direct ] || [ "$root" != "${JOBS_BREW_AVOID:-}" ] || continue
      url="$root/$mirror_path"
      [ "$root" != official ] || url="$direct"
      for family in ipv4 ipv6; do
        n=$((n+1))
        (
          speed="$(jobs_brew_sample "$url" "$family" "$work/probe$n")" || exit 0
          case "$speed" in ''|*[!0-9]*|0) exit 0 ;; esac
          printf '%s %s %s\n' "$speed" "$root" "$family" > "$work/probe$n.ok"
        ) &
        pids="$pids $!"
      done
    done
    for pid in $(printf '%s\n' "$pids"); do wait "$pid" || :; done
    best="$(/usr/bin/awk '($1>m){m=$1} END{printf "%.0f",m+0}' "$work"/probe*.ok 2>/dev/null)" || best=0
    [ "$best" -lt 131072 ] || break
    [ "$group" != mirror ] || printf 'Homebrew 首选线路不可用或低于 128 KiB/s，检测备用源。\n' >&2
  done
  [ "$best" -gt 0 ] || return 1
  LC_ALL=C /usr/bin/sort -nr "$work"/probe*.ok
)
# 下载配置仅在这次调用有效。原执行器留在当前 Shell，保留停止标记和安装归属。
jobs_brew_via_route() {
  local jobs_routes="" jobs_family="" jobs_source="" jobs_bps="" jobs_rc="" jobs_result=0
  local jobs_round="${JOBS_BREW_RETRY_ROUND:-1}" jobs_limit=32768 jobs_seconds=25
  local -a jobs_invocation
  jobs_invocation=("$@")
  while [ "$#" -gt 0 ]; do
    case "${1##*/}" in brew) break ;; esac
    shift
  done
  case "${2:-}" in
    update|upgrade|install|fetch|reinstall)
      jobs_routes="$(jobs_brew_routes "$@")" || {
        jobs_result=$?
        case "$jobs_result" in 129|130|143) return "$jobs_result" ;; esac
        printf '%s\n' 'Homebrew 未取得有效样本，沿用原下载配置。' >&2
      }
      ;;
  esac
  if [ -z "$jobs_routes" ] || [ "$jobs_routes" = pinned ]; then
    "${jobs_invocation[@]}"
    return $?
  fi
  case "$jobs_round" in ''|*[!0-9]*) jobs_round=1 ;; esac
  if [ "$jobs_round" -ge 3 ] && [ "$((jobs_round%3))" -eq 0 ]; then
    printf '%s\n' 'Homebrew 本轮使用原下载路径和默认速度限制。' >&2
    "${jobs_invocation[@]}"
    return $?
  fi
  if [ "$jobs_round" -gt 1 ]; then
    jobs_limit=8192
    jobs_seconds=45
    case "$jobs_routes" in *$'\n'*) jobs_routes="${jobs_routes#*$'\n'}" ;; esac
  fi
  IFS=' ' read -r jobs_bps jobs_source jobs_family <<< "${jobs_routes%%$'\n'*}"
  case "$jobs_source" in
    https://mirrors.*)
      local -x HOMEBREW_API_DOMAIN="$jobs_source/api"
      case " $* " in *' --cask '*|*' update '*) ;; *) local -x HOMEBREW_BOTTLE_DOMAIN="$jobs_source" ;; esac
      ;;
  esac
  printf 'Homebrew %s → %s (%s, %s KiB/s)\n' "$2" "$jobs_source" "$jobs_family" "$((jobs_bps/1024))" >&2
  jobs_rc="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-brew-curl.XXXXXXXX")" || return 1
  if ! printf '%s\n' "--$jobs_family" '--connect-timeout 10' "--speed-time $jobs_seconds" "--speed-limit $jobs_limit" > "$jobs_rc"; then
    /bin/rm -f -- "$jobs_rc"
    return 1
  fi
  local -x HOMEBREW_CURLRC="$jobs_rc"
  "${jobs_invocation[@]}" || jobs_result=$?
  /bin/rm -f -- "$jobs_rc"
  return "$jobs_result"
}
# 镜像安装器只在与独立官方内容逐字节一致后交给原安装路径。
jobs_brew_installer() (
  local download_status=0 dir official=https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh region
  dir="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-installer.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$dir/main" "$dir/mirror"; /bin/rmdir "$dir" 2>/dev/null || :' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  set -- -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 5 --max-time 15 --speed-limit 8192 --speed-time 6
  [ "$region" != cn ] || region=CN
  if [ "$region" != CN ]; then
    /usr/bin/curl "$@" "$official" -o "$dir/main" || {
      download_status=$?
      case "$download_status" in 129|130|143) return "$download_status" ;; esac
      /bin/rm -f -- "$dir/main"
    }
    if [ "$download_status" -eq 0 ] && [ ! -s "$dir/main" ]; then
      printf '%s\n' 'Homebrew 官方安装器响应为空，内容校验失败，未执行安装。' >&2
      return 65
    fi
  fi
  if [ ! -s "$dir/main" ]; then
    if [ "$region" = CN ]; then
      /usr/bin/curl "$@" https://mirrors.ustc.edu.cn/misc/brew-install.sh -o "$dir/mirror" || {
        download_status=$?
        case "$download_status" in 129|130|143) return "$download_status" ;; esac
        /bin/rm -f -- "$dir/mirror"
      }
    fi
    /usr/bin/curl "$@" -H 'Accept: application/vnd.github.raw+json' 'https://api.github.com/repos/Homebrew/install/contents/install.sh?ref=HEAD' -o "$dir/main" || {
      download_status=$?
      case "$download_status" in 129|130|143) return "$download_status" ;; esac
      /usr/bin/curl "$@" "$official" -o "$dir/main" || return $?
    }
    if [ -s "$dir/mirror" ] && /usr/bin/cmp -s "$dir/main" "$dir/mirror"; then
      /bin/mv "$dir/mirror" "$dir/main" || return 1
      printf '%s\n' 'Homebrew 中科大安装器已通过官方内容核对。' >&2
    fi
  fi
  if [ "$(/usr/bin/head -1 "$dir/main")" != '#!/bin/bash' ] || ! /bin/bash -n "$dir/main"; then
    printf '%s\n' 'Homebrew 官方安装器内容校验失败，未执行安装。' >&2
    return 65
  fi
  /bin/cat "$dir/main"
)
# 官方元数据只用于锁定标签。镜像只取对应对象，暂存仓的 origin 保持不变。
jobs_brew_release_route() {
  local version="$1" round="$2" revision="" region="" mirror=""
  [ -x /usr/bin/jq ] || return 0
  jobs_brew_pinned "${HOMEBREW_PREFIX:-/usr/local}" && return 0
  region="${JOBS_DOWNLOAD_REGION:-$(jobs_brew_region)}"
  case "$region" in CN|cn) ;; *) return 0 ;; esac
  case "$((round%3))" in
    1) mirror=https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git ;;
    2) mirror=https://mirrors.ustc.edu.cn/brew.git ;;
    *) return 0 ;;
  esac
  revision="$(/usr/bin/curl -q -fsS --max-time 5 --max-filesize 16384 "https://api.github.com/repos/Homebrew/brew/git/ref/tags/$version" 2>/dev/null |
    /usr/bin/jq -er --arg tag "$version" 'select(.ref=="refs/tags/"+$tag) | .object.sha | select(test("^[0-9a-f]{40}$"))' 2>/dev/null)" || return 0
  release_remote="$mirror"
  release_ref="$revision"
}
# <<< Jobs Homebrew regional downloads <<<

# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_original_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 完整颜色帧有界重发；设置核验与退出恢复容忍帧外回车和明确方向键。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        jobs_style_reply=''
        jobs_style_query_buffer=''
        jobs_style_query_target_reply=''
        jobs_style_query_target_normalized=''
        jobs_style_query_target_rgb=''
        jobs_style_query_st="${jobs_style_esc}\\"
        jobs_style_query_stale_count=0
        jobs_style_query_phase=${2:-strict}
        jobs_style_query_cr=$(printf '\r')
        jobs_style_query_lf=$(printf '\n.')
        jobs_style_query_lf=${jobs_style_query_lf%.}
        jobs_style_query_failure='未收到目标颜色的完整答复（最多 3 次查询，每次约 2 秒）'
        for jobs_style_query_round in 1 2 3; do
            printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || {
                jobs_style_query_failure='无法向原终端发送配色查询'
                return 1
            }
            for jobs_style_attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
                # 哨兵保留末尾换行，不能把只有回车的键盘输入误当成无答复。
                jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty; printf '.')
                jobs_style_piece=${jobs_style_piece%.}
                jobs_style_query_buffer=$jobs_style_query_buffer$jobs_style_piece
                while [ -n "$jobs_style_query_buffer" ]; do
                    # 设置核验与退出恢复阶段允许帧外的明确控制键，普通文字仍然失败。
                    if [ "$jobs_style_query_phase" = cleanup ] || [ "$jobs_style_query_phase" = applied ]; then
                        jobs_style_query_control_sequence=''
                        jobs_style_query_control_partial=0
                        case $jobs_style_query_buffer in
                            "$jobs_style_query_cr"*) jobs_style_query_control_sequence=$jobs_style_query_cr ;;
                            "$jobs_style_query_lf"*) jobs_style_query_control_sequence=$jobs_style_query_lf ;;
                        esac
                        if [ -z "$jobs_style_query_control_sequence" ]; then
                            for jobs_style_query_direction in A B C D; do
                                for jobs_style_query_control_candidate in \
                                    "${jobs_style_esc}[${jobs_style_query_direction}" \
                                    "${jobs_style_esc}O${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;2${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;3${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;4${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;5${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;6${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;7${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;8${jobs_style_query_direction}"; do
                                    case $jobs_style_query_buffer in
                                        "$jobs_style_query_control_candidate"*)
                                            jobs_style_query_control_sequence=$jobs_style_query_control_candidate
                                            break 2
                                            ;;
                                    esac
                                    case $jobs_style_query_control_candidate in
                                        "$jobs_style_query_buffer"*) jobs_style_query_control_partial=1 ;;
                                    esac
                                done
                            done
                        fi
                        if [ -n "$jobs_style_query_control_sequence" ]; then
                            jobs_style_phase_control_keys=$(( ${jobs_style_phase_control_keys:-0} + 1 ))
                            if [ "$jobs_style_phase_control_keys" -gt 64 ]; then
                                jobs_style_query_failure='本阶段已识别控制键超过 64 个，已停止自动恢复'
                                return 1
                            fi
                            jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_control_sequence"}
                            continue
                        fi
                        if [ "$jobs_style_query_control_partial" = 1 ]; then
                            break
                        fi
                    fi
                    case $jobs_style_query_buffer in
                        "$jobs_style_esc"|"$jobs_style_esc]") break ;;
                        "$jobs_style_esc]"*) ;;
                        *) jobs_style_query_failure='收到非配色查询输入，已停止读取'; return 1 ;;
                    esac
                    jobs_style_query_head=''
                    jobs_style_query_terminator=''
                    case $jobs_style_query_buffer in
                        *"$jobs_style_bel"*)
                            jobs_style_query_head=${jobs_style_query_buffer%%"$jobs_style_bel"*}
                            jobs_style_query_terminator=$jobs_style_bel
                            ;;
                    esac
                    case $jobs_style_query_buffer in
                        *"$jobs_style_query_st"*)
                            jobs_style_query_st_head=${jobs_style_query_buffer%%"$jobs_style_query_st"*}
                            if [ -z "$jobs_style_query_terminator" ] ||
                               [ "${#jobs_style_query_st_head}" -lt "${#jobs_style_query_head}" ]; then
                                jobs_style_query_head=$jobs_style_query_st_head
                                jobs_style_query_terminator=$jobs_style_query_st
                            fi
                            ;;
                    esac
                    [ -n "$jobs_style_query_terminator" ] || break
                    jobs_style_query_frame=$jobs_style_query_head$jobs_style_query_terminator
                    jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_frame"}
                    jobs_style_query_body=${jobs_style_query_head#"$jobs_style_esc]"}
                    case $jobs_style_query_body in
                        *';rgb:'*) ;;
                        *) jobs_style_query_failure='配色答复格式或 RGB 数据无效'; return 1 ;;
                    esac
                    jobs_style_query_frame_key=${jobs_style_query_body%%';rgb:'*}
                    case $jobs_style_query_frame_key in
                        10|11|12|'4;'[0-9]|'4;1'[0-5]) ;;
                        *) jobs_style_query_failure='收到不属于本次颜色协议的答复'; return 1 ;;
                    esac
                    jobs_style_query_frame_rgb=${jobs_style_query_body#"$jobs_style_query_frame_key;rgb:"}
                    jobs_style_query_frame_normalized=$(printf '%s\n' "$jobs_style_query_frame_rgb" | LC_ALL=C awk -F/ '
                        BEGIN { valid = 1 }
                        NR != 1 || NF != 3 { valid = 0; exit }
                        {
                            for (i = 1; i <= 3; i++) {
                                h = tolower($i)
                                if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) {
                                    valid = 0
                                    exit
                                }
                                n = 0
                                for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                                value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                            }
                        }
                        END {
                            if (!valid || NR != 1) exit 1
                            printf "%d/%d/%d", value[1], value[2], value[3]
                        }
                    ')
                    if [ -z "$jobs_style_query_frame_normalized" ]; then
                        jobs_style_query_failure='配色答复格式或 RGB 数据无效'
                        return 1
                    fi
                    if [ "$jobs_style_query_frame_key" = "$jobs_style_query_key" ]; then
                        if [ -n "$jobs_style_query_target_reply" ] &&
                           [ "$jobs_style_query_target_normalized" != "$jobs_style_query_frame_normalized" ]; then
                            jobs_style_query_failure='同一颜色的重复答复不一致，已停止自动恢复'
                            return 1
                        fi
                        jobs_style_query_target_reply=$jobs_style_query_frame
                        jobs_style_query_target_normalized=$jobs_style_query_frame_normalized
                        jobs_style_query_target_rgb=$jobs_style_query_frame_rgb
                    else
                        jobs_style_query_stale_count=$((jobs_style_query_stale_count + 1))
                        if [ "$jobs_style_query_stale_count" -gt 128 ]; then
                            jobs_style_query_failure='收到过多旧颜色答复，已停止读取'
                            return 1
                        fi
                    fi
                done
                if [ -n "$jobs_style_query_target_reply" ] && [ -z "$jobs_style_query_buffer" ]; then
                    jobs_style_reply=$jobs_style_query_target_reply
                    jobs_style_normalized=$jobs_style_query_target_normalized
                    jobs_style_rgb=$jobs_style_query_target_rgb
                    return 0
                fi
            done
            # 残缺帧不能通过重发拼成另一个答复，更不能被当成键盘空输入。
            if [ -n "$jobs_style_query_buffer" ]; then
                jobs_style_query_failure='配色答复帧不完整，已停止自动恢复'
                return 1
            fi
        done
        return 1
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 核验中断时重新读取当前值，只撤回仍等于本轮目标值的颜色。
    jobs_terminal_style_rollback() {
        jobs_style_rollback_issue='无法读取或设置原终端输入模式'
        jobs_style_rollback_safe=''
        jobs_style_rollback_conflicts=''
        jobs_style_phase_control_keys=0
        jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
        if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
            jobs_style_query_active=1
            jobs_style_rollback_ok=1
            while IFS='|' read -r jobs_style_key jobs_style_original_normalized jobs_style_original; do
                [ -n "$jobs_style_key" ] || continue
                if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                    jobs_style_rollback_ok=0
                    jobs_style_rollback_issue="回退颜色项 $jobs_style_key：$jobs_style_query_failure"
                    break
                fi
                if [ "$jobs_style_normalized" = "$jobs_style_original_normalized" ]; then
                    continue
                elif jobs_terminal_style_accepts_target "$jobs_style_key"; then
                    jobs_style_rollback_safe=$jobs_style_rollback_safe$jobs_style_original
                else
                    jobs_style_rollback_conflicts="$jobs_style_rollback_conflicts $jobs_style_key"
                fi
            done <<JOBS_STYLE_ROLLBACK
$jobs_style_original_rows
JOBS_STYLE_ROLLBACK
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_rollback_ok=0; jobs_style_rollback_issue='无法恢复原终端输入模式'; }
            jobs_style_query_active=0
            if [ "$jobs_style_rollback_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_rollback_safe" > /dev/tty; then
                if [ -z "$jobs_style_rollback_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                    return 0
                fi
                printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_rollback_conflicts" >&2
                jobs_style_rollback_issue="核验中断后检测到其它配色变更：$jobs_style_rollback_conflicts"
            fi
        fi
        printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_rollback_issue" "$jobs_style_recovery" >&2
        return 1
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ] && [ "$jobs_style_applied_complete" != 1 ]; then
            if jobs_terminal_style_rollback; then
                jobs_style_changed=0
            else
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
            if [ "${2:-}" = continue ]; then
                jobs_style_cleanup_status=$jobs_style_result
                return 0
            fi
            exit "$jobs_style_result"
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_cleanup_issue='无法读取或设置原终端输入模式，或临时配色未完成核验'
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            jobs_style_phase_control_keys=0
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                            jobs_style_cleanup_ok=0
                            jobs_style_cleanup_issue="颜色项 $jobs_style_key：$jobs_style_query_failure"
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_cleanup_ok=0; jobs_style_cleanup_issue='无法恢复原终端输入模式'; }
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_cleanup_issue" "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
    trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
    trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_original_rows="$jobs_style_original_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_reply
"
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入 YES：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    jobs_style_phase_control_keys=0
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key" applied; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '临时配色核验失败（颜色项 %s：%s），正在核对原色恢复。\n' "$jobs_style_key" "$jobs_style_query_failure" >&2
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_applied_complete=1
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    # Apple 终端支持 ANSI 文字颜色，跳过可能失答并吞掉按键的调色板查询。
    [ "${TERM_PROGRAM:-}" = Apple_Terminal ] && return 0
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/zsh "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

typeset LOG_FILE='' NODE_BIN='' NPM_BIN=''
typeset NODE_VERSION='' NPM_VERSION=''
typeset CAPTURE_MODE='' EXPAND_DETAILS=0 INTERACTIVE_BROWSER=0 CURRENT_TAB=0
typeset JSHOT_FZF_BIN=''

# 终端文字着色无需占用或切换调色板。
jobs_jshot_color_ready() {
  [[ -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
     "${PLAIN_OUTPUT:-0}" != 1 && "${JOBS_PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
    ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null
}
print_styled() {
  local style="$1" message="$2" end=$'\n'
  (( $# < 3 )) || end="$3"
  if [[ -t 1 ]] && jobs_jshot_color_ready; then
    local visible="$message"
    if [[ "$message" =~ '退出码[：: ]+(-?[0-9]+)' ]]; then
      local number="$match[1]" shade=$'\033[1;31m' label="$MATCH"
      [[ "$number" != 0 ]] || shade=$'\033[1;32m'
      local restore_style=$'\033['"${style}m"
      visible="${message/$label/${label%$number}$shade$number$restore_style}"
    fi
    printf '\033[%sm%s\033[0m%s' "$style" "$visible" "$end"
  else
    printf '%s%s' "$message" "$end"
  fi
}

log_message() {
  local style="$1" message="$2"
  print_styled "$style" "$message"
  if [[ -n "$LOG_FILE" ]]; then
    print -r -- "$message" >> "$LOG_FILE"
  fi
}

# read 的提示写到 stderr，读取前复位，重定向时只保留原文。
jobs_prompt_render() {
  if [[ -t 0 && -t 2 ]] && jobs_jshot_color_ready; then
    printf '\033[1;31m%s\033[0m' "$1"
  else
    printf '%s' "$1"
  fi
}
# >>> Jobs Homebrew install choice >>>
jobs_brew_note() {
  log_message '0;34' "$*" >&2
}
# 验证候选能够执行；共享安装只读不代表未安装。
jobs_brew_candidate_ok() {
  local candidate="$1" prefix
  [[ -n "$candidate" && -x "$candidate" ]] || return 1
  HOMEBREW_NO_AUTO_UPDATE=1 "$candidate" --version >/dev/null 2>&1 || return 1
  prefix="$("$candidate" --prefix 2>/dev/null)" || return 1
  [[ "$prefix" == /* && -d "$prefix" ]]
}
# 发现既有健康安装，不以目录可写性决定是否重新安装。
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
# 计算官方系统目录；实际支持范围和授权交由官方安装器处理。
jobs_brew_system_prefix() {
  case "$(/usr/bin/uname -m)" in
    arm64) print -r -- /opt/homebrew ;;
    *) print -r -- /usr/local ;;
  esac
}
# 缺失时强提示选择安装路径；YES 只表示选择系统目录，不验证密码或权限。
jobs_brew_choose_installation() {
  local answer="" system_prefix="$(jobs_brew_system_prefix)"
  if [[ ! -t 0 || ! -t 2 || "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]]; then
    jobs_brew_note "缺少 Homebrew，需要人工选择安装路径；请在可交互终端重新运行，未执行安装。"
    return 1
  fi
  print -u2 -r -- "⚠ Homebrew 尚未就绪，必须先选择安装路径："
  print -u2 -r -- "1、输入精确大写 YES：选择系统标准目录 $system_prefix（Apple Silicon：/opt/homebrew；Intel：/usr/local）。"
  print -u2 -r -- "   这表示你准备向系统目录安装；官方安装器可能随后要求管理员密码，并自行验证权限。"
  print -u2 -r -- "2、其它输入或直接回车：选择用户目录 ${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}，不使用 sudo；有管理员权限也可选此路径。"
  print -u2 -r -- "本步骤只选择路径，不收集或验证密码；选定路径失败就停止，不自动切换。按 Ctrl+C 取消整个任务。"
  print -u2 -n -r -- "$(jobs_prompt_render '➤ 安装路径选择：')"
  if ! IFS= read -r answer; then
    jobs_brew_note "输入已取消或结束，停止安装。"
    return 1
  fi
  if [[ "$answer" == YES ]]; then
    typeset -g JOBS_HOMEBREW_INSTALL_MODE=system
  else
    typeset -g JOBS_HOMEBREW_INSTALL_MODE=user
  fi
}
# 将官方系统安装器下载到临时文件后执行，失败不自动改装到用户目录。
# 共用原生依赖获取：jobs_brew_download_file。
jobs_brew_download_file() {
  local destination="$1" description="$2" download_url attempt download_result=1 http_code
  local retry_round=0 retry_delay=1 round_has_retryable=0
  local -a request_headers download_urls
  local -A blocked_urls
  shift 2
  download_urls=("$@")
  (( ${#download_urls} > 0 )) || { jobs_brew_note '没有已声明的官方获取地址。'; return 2; }
  while true; do
    (( retry_round += 1 ))
    round_has_retryable=0
    for download_url in "${download_urls[@]}"; do
      [[ -z "${blocked_urls[$download_url]:-}" ]] || continue
      request_headers=()
      if [[ "$download_url" == https://api.github.com/repos/Homebrew/install/contents/install.sh\?ref=HEAD ]]; then
        request_headers=(-H 'Accept: application/vnd.github.raw+json')
      fi
      for attempt in 1 2 3; do
        jobs_brew_note "下载${description}（第 $retry_round 轮，第 $attempt 次）：$download_url"
        download_result=0
        http_code="$(curl -q -fsSL --proto '=https' --proto-redir '=https' \
          --connect-timeout 10 --max-time 30 --speed-time 8 --speed-limit 4096 "${request_headers[@]}" \
          --write-out '%{http_code}' "$download_url" -o "$destination" \
          2> >(tee -a "${LOG_FILE:-/dev/null}" >&2))" || download_result=$?
        if (( download_result == 0 )); then
          return 0
        fi
        rm -f -- "$destination" || return 1
        jobs_brew_note "${description}下载失败：curl 退出码 $download_result，HTTP ${http_code:-未知}。"
        case "$download_result" in
          129|130|143) return "$download_result" ;;
          5|6|7|18|28|35|52|55|56) ;;
          22)
            if [[ "$http_code" != 408 && "$http_code" != 429 && "$http_code" != 5[0-9][0-9] ]]; then
              blocked_urls[$download_url]=1
              break
            fi
            ;;
          *) blocked_urls[$download_url]=1; break ;;
        esac
        if (( attempt < 3 )); then
          jobs_brew_note '临时连接失败，1 秒后重试同一官方地址；Ctrl+C 可取消。'
          sleep 1 || return $?
        fi
      done
      if [[ -z "${blocked_urls[$download_url]:-}" ]]; then
        round_has_retryable=1
      fi
      jobs_brew_note '当前地址尚未取得可用响应；如有下一已声明官方地址，将按原顺序尝试，安装目录不变。'
    done
    if (( round_has_retryable == 0 )); then
      jobs_brew_note "获取${description}遇到确定错误，停止；未执行安装。日志：${LOG_FILE:-终端输出}。"
      return "$download_result"
    fi
    jobs_brew_note "官方来源暂时不可用，${retry_delay} 秒后继续下一轮；不设总次数或总时长上限，按 Ctrl+C 取消。"
    sleep "$retry_delay" || return $?
    if (( retry_delay < 30 )); then
      retry_delay=$(( retry_delay * 2 ))
      (( retry_delay <= 30 )) || retry_delay=30
    fi
  done
}

# 共用原生依赖获取：jobs_brew_stop_acquisition_tree。
jobs_brew_stop_acquisition_tree() {
  local root="$1" child=""
  for child in $(/usr/bin/pgrep -P "$root" 2>/dev/null); do
    jobs_brew_stop_acquisition_tree "$child"
  done
  /bin/kill -TERM "$root" 2>/dev/null || true
  /bin/kill -KILL "$root" 2>/dev/null || true
}

# 共用原生依赖获取：jobs_brew_fetch_release。
jobs_brew_fetch_release() {
  setopt LOCAL_OPTIONS LOCAL_TRAPS NO_ERREXIT
  local git_bin="$1" release_tag="$2" stage="$3" target="${3}/brew"
  local attempt_log="${3}/git-fetch-attempt.log" history="${3}/git-fetch-history.log"
  local attempt=1 result=0 delay=1 task_pid="" interrupted=0 failure=""
  [[ "$release_tag" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' && "$stage" == /* &&
     "${stage:t}" == .jobs-homebrew.* && -d "$stage" && ! -L "$stage" && ! -e "$target" && ! -L "$target" ]] || {
    jobs_brew_note 'Homebrew 获取版本或私有暂存路径无效，未执行 Git 获取。'
    return 2
  }
  "$git_bin" init --quiet "$target" || { result=$?; jobs_brew_note "Homebrew 暂存仓初始化失败（$result）：$target"; return "$result"; }
  "$git_bin" -C "$target" remote add origin https://github.com/Homebrew/brew.git || return $?
  trap 'interrupted=130; [[ -z "$task_pid" ]] || jobs_brew_stop_acquisition_tree "$task_pid"' INT
  trap 'interrupted=143; [[ -z "$task_pid" ]] || jobs_brew_stop_acquisition_tree "$task_pid"' TERM
  trap 'interrupted=129; [[ -z "$task_pid" ]] || jobs_brew_stop_acquisition_tree "$task_pid"' HUP
  while true; do
    local release_remote=origin release_ref="refs/tags/$release_tag"
    jobs_brew_release_route "$release_tag" "$attempt"
    jobs_brew_note "获取 Homebrew 官方版本 $release_tag（第 $attempt 次）：$release_remote → $target；失败自动重试，Ctrl+C 取消。"
    : > "$attempt_log" || return 1
    print -r -- "━━ Homebrew $release_tag：第 $attempt 次 ━━" >> "$history" || return 1
    (
      local -a acquisition_statuses
      LC_ALL=C GIT_TERMINAL_PROMPT=0 "$git_bin" -C "$target" -c color.ui=false \
        -c http.lowSpeedLimit=32768 -c http.lowSpeedTime=25 fetch --progress --depth 1 "$release_remote" "$release_ref" 2>&1 |
        /usr/bin/tee -a "$history" "${LOG_FILE:-/dev/null}" "$attempt_log" >&2
      acquisition_statuses=("${pipestatus[@]}")
      (( acquisition_statuses[2] == 0 )) || exit 74
      exit "${acquisition_statuses[1]}"
    ) <&0 &
    task_pid=$!
    result=0
    wait "$task_pid" || result=$?
    task_pid=""
    (( interrupted == 0 )) || return "$interrupted"
    jobs_brew_note "Homebrew $release_tag 获取第 $attempt 次退出码：$result。"
    if (( result == 0 )); then
      "$git_bin" -C "$target" checkout --quiet --detach FETCH_HEAD || return $?
      return 0
    fi
    case "$result" in
      74) jobs_brew_note "Homebrew 获取日志写入失败，停止；请检查磁盘空间、路径和权限。"; return 74 ;;
      129|130|131|137|143|126|127) return "$result" ;;
    esac
    failure="$(/usr/bin/tail -c 65536 "$attempt_log")" || return 1
    if [[ "$release_remote" != origin ]] && print -r -- "$failure" | /usr/bin/grep -Eqi "not our ref|couldn.t find remote ref|repository .* not found|returned error: (403|404)"; then
      jobs_brew_note '镜像未同步该版本，改用下一条来源。'
      (( attempt += 1 ))
      continue
    fi
    if print -r -- "$failure" | /usr/bin/grep -Eqi \
      'Permission denied|Operation not permitted|No space left on device|Read-only file system|File exists|already exists and is not an empty directory|Bad CPU type|Exec format error|unknown option|unrecognized option|invalid argument|couldn.t find remote ref|Remote branch .* not found|repository .* not found|Authentication failed|could not read Username|terminal prompts disabled|HTTP[^[:cntrl:]]*(401|403|404)|returned error: (401|403|404)|SSL certificate problem|certificate verify failed|unable to get local issuer certificate'; then
      jobs_brew_note "Homebrew 官方版本获取遇到本地、认证、证书或版本确定错误（$result），已停止；请核对日志：${LOG_FILE:-$history}。"
      return "$result"
    fi
    jobs_brew_note "Homebrew 网络获取尚未完成，保留本轮已收对象，${delay} 秒后继续；不设总次数或总时长上限，Ctrl+C 取消。"
    sleep "$delay" &
    task_pid=$!
    wait "$task_pid" || { result=$?; (( interrupted == 0 )) || return "$interrupted"; return "$result"; }
    task_pid=""
    (( interrupted == 0 )) || return "$interrupted"
    (( attempt += 1 ))
    (( delay >= 30 )) || delay=$(( delay * 2 ))
    (( delay <= 30 )) || delay=30
  done
}

# 共用原生依赖获取：jobs_brew_stop_failed_install。
jobs_brew_stop_failed_install() {
  case "$1" in
    129|130|143) exit "$1" ;;
    *) exit 1 ;;
  esac
}

jobs_brew_install_system() {
  local installer system_prefix="$(jobs_brew_system_prefix)" installer_result=0
  command -v curl >/dev/null 2>&1 || { jobs_brew_note "缺少 curl，无法获取官方安装器。"; return 1; }
  installer="$(mktemp "${TMPDIR:-/tmp}/jobs-homebrew-install.XXXXXX")" || return 1
  if jobs_brew_installer > "$installer" || {
    installer_result=$?
    case "$installer_result" in 65|129|130|143) /bin/rm -f -- "$installer"; return "$installer_result" ;; esac
    installer_result=0
    jobs_brew_download_file "$installer" 'Homebrew 官方安装器' \
      https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh \
      'https://api.github.com/repos/Homebrew/install/contents/install.sh?ref=HEAD'
  }; then
    if [[ ! -s "$installer" || "$(head -n 1 "$installer")" != '#!/bin/bash' ]] || ! /bin/bash -n "$installer"; then
      rm -f -- "$installer"
      jobs_brew_note '官方安装器响应为空或内容校验失败（可能是 HTML / JSON 错误页）；未执行安装。'
      return 1
    fi
  else
    installer_result=$?
    rm -f -- "$installer"
    jobs_brew_note "系统目录安装器下载失败（curl 退出码 $installer_result）；尚未执行安装，不自动切换安装路径。"
    return "$installer_result"
  fi
  /bin/bash "$installer" || installer_result=$?
  rm -- "$installer"
  if (( installer_result != 0 )); then
    jobs_brew_note "系统目录安装失败（退出码 $installer_result）；停止，不自动切换安装路径。"
    return "$installer_result"
  fi
  typeset -g JOBS_HOMEBREW_BIN="$system_prefix/bin/brew"
  jobs_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || { jobs_brew_note "官方安装器结束后未找到健康 Homebrew：$JOBS_HOMEBREW_BIN"; return 1; }
}
# 克隆官方稳定版本到用户目录；不覆盖非空目录，不调用 sudo。
jobs_brew_install_user() {
  local prefix="${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}" stage release_tag git_bin release_result=0
  [[ "$prefix" == /* && "$prefix" != / && "$prefix" != *[[:space:]:]* ]] || {
    jobs_brew_note "Homebrew 用户前缀须为不含空白或冒号的绝对目录：$prefix"
    return 1
  }
  if [[ -L "$prefix" || ( -e "$prefix" && ! -d "$prefix" ) || ( -d "$prefix" && -n "$(ls -A "$prefix" 2>/dev/null)" ) ]]; then
    jobs_brew_note "用户安装目标非空或不是普通目录，不覆盖：$prefix"
    return 1
  fi
  local git_health=1 locate_result=0 git_candidate="" selected_developer="" clt_result=0 clt_diagnostic=""
  git_bin="$(command -v git 2>/dev/null)"
  # /usr/bin/git 可能只是CLT占位器；先查询真实工具，避免健康检查自行弹出安装窗口。
  if [[ "$git_bin" == /usr/bin/git || -z "$git_bin" ]]; then
    git_bin="$(/usr/bin/xcrun --find git 2>/dev/null)" || locate_result=$?
    case "$locate_result" in 129|130|131|137|143) return "$locate_result" ;; esac
  fi
  if [[ -n "$git_bin" && -x "$git_bin" ]]; then
    git_health=0;"$git_bin" --version >/dev/null 2>&1 || git_health=$?
    case "$git_health" in 129|130|131|137|143) return "$git_health" ;; esac
  fi
  if (( git_health != 0 )); then
    [[ -z "${DEVELOPER_DIR:-}" ]] || { jobs_brew_note '显式DEVELOPER_DIR没有健康Git，保留用户开发目录，未自动改全局选择。'; return 1; }
    locate_result=0
    selected_developer="$(/usr/bin/xcode-select -p 2>/dev/null)" || locate_result=$?
    case "$locate_result" in 129|130|131|137|143) return "$locate_result" ;; esac
    if [[ -n "$selected_developer" && -d "$selected_developer" ]]; then
      jobs_brew_note "既有开发目录未提供健康Git：$selected_developer；可能是许可、版本或本地文件阻塞，未反复安装或改全局xcode-select。"
      return 1
    fi
    if [[ "${DRY_RUN:-0}" == 1 || "${CHECK_ONLY:-0}" == 1 || ! -t 0 || ! -t 2 || "${IS_SOURCETREE_RUNTIME:-0}" == 1 ]] ||
       env | LC_ALL=C /usr/bin/grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
      jobs_brew_note '用户目录Homebrew需要健康Git；当前为只读或非交互入口，未打开CLT安装窗口或写安装目标。'
      return 1
    fi
    jobs_brew_note '当前已选用户目录Homebrew安装需要Apple Command Line Tools的Git；只打开一次原生安装窗口，许可由本人处理，当前流程持续复检，Ctrl+C停止。' || return $?
    clt_diagnostic="$(/usr/bin/xcode-select --install 2>&1)" || clt_result=$?
    jobs_brew_note "$clt_diagnostic" || return $?
    if (( clt_result != 0 )) && [[ "$clt_diagnostic" != *'already being installed'* && "$clt_diagnostic" != *'正在安装'* ]]; then return "$clt_result"; fi
    while true; do
      locate_result=0
      git_candidate="$(/usr/bin/xcrun --find git 2>/dev/null)" || locate_result=$?
      case "$locate_result" in 129|130|131|137|143) return "$locate_result" ;; esac
      if [[ -n "$git_candidate" && -x "$git_candidate" ]]; then
        git_health=0;"$git_candidate" --version >/dev/null 2>&1 || git_health=$?
        case "$git_health" in 129|130|131|137|143) return "$git_health" ;; esac
        if (( git_health == 0 )); then git_bin="$git_candidate";break;fi
      fi
      jobs_brew_note '等待Apple CLT提供健康Git；不会重复打开窗口，Ctrl+C停止。' || return $?
      /bin/sleep 3 || return $?
    done
  fi
  command -v curl >/dev/null 2>&1 || { jobs_brew_note "缺少 curl，无法获取官方稳定版本。"; return 1; }
  export HOMEBREW_NO_SUDO=1
  mkdir -p "${prefix:h}" || return 1
  stage="$(mktemp -d "${prefix:h}/.jobs-homebrew.XXXXXX")" || return 1
  if jobs_brew_download_file "$stage/release.json" 'Homebrew 官方稳定版本' \
      https://api.github.com/repos/Homebrew/brew/releases/latest; then
    release_result=0
  else
    release_result=$?
    rm -r -- "$stage"
    jobs_brew_note "获取官方稳定版本已停止（退出码 $release_result），未执行安装。"
    return "$release_result"
  fi
  release_tag="$(sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([0-9][0-9.]*\)".*/\1/p' "$stage/release.json" | head -n 1)"
  if [[ ! "$release_tag" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]]; then
    rm -r -- "$stage"
    jobs_brew_note '官方版本响应无有效 tag，停止；不重试版本解析或执行安装。'
    return 1
  fi
  if jobs_brew_fetch_release "$git_bin" "$release_tag" "$stage"; then
    release_result=0
  else
    release_result=$?
    rm -r -- "$stage"
    jobs_brew_note "Homebrew 官方版本获取已停止（退出码 $release_result），未执行安装。"
    return "$release_result"
  fi
  if ! "$git_bin" -C "$stage/brew" checkout -b stable ||
     ! "$git_bin" -C "$stage/brew" config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' ||
     ! mkdir -p "$stage/brew/Cellar" "$stage/brew/Caskroom" "$stage/brew/etc" "$stage/brew/var"; then
    rm -r -- "$stage"
    jobs_brew_note "Homebrew 用户目录初始化失败，停止安装。"
    return 1
  fi
  # 空目录也只在下载成功后移除，避免提前改动用户的目标目录。
  if [[ -d "$prefix" ]] && ! rmdir -- "$prefix"; then
    rm -r -- "$stage"
    return 1
  fi
  if ! mv "$stage/brew" "$prefix"; then
    rm -r -- "$stage"
    return 1
  fi
  rm -r -- "$stage"
  typeset -g JOBS_HOMEBREW_BIN="$prefix/bin/brew"
  jobs_brew_candidate_ok "$JOBS_HOMEBREW_BIN" || { jobs_brew_note "用户目录安装后复检失败：$prefix"; return 1; }
}
# 只更新本模块的 shellenv 配置块，并保留配置文件的符号链接和权限。
jobs_brew_save_shellenv() {
  local profile_file="$HOME/.zprofile" profile_stage shellenv_line current_shell="${SHELL:-/bin/zsh}"
  [[ "${current_shell##*/}" != bash ]] || profile_file="$HOME/.bash_profile"
  shellenv_line='eval "$('"${(q)JOBS_HOMEBREW_BIN}"' shellenv)"'
  profile_stage="$(mktemp "${TMPDIR:-/tmp}/jobs-homebrew-profile.XXXXXX")" || return 1
  if [[ -e "$profile_file" || -L "$profile_file" ]]; then
    awk '
      $0 == "# >>> Jobs Homebrew shellenv >>>" { inside = 1; block = $0 ORS; next }
      inside {
        block = block $0 ORS
        if ($0 == "# <<< Jobs Homebrew shellenv <<<") { inside = 0; block = "" }
        next
      }
      { print }
      END { if (inside) printf "%s", block }
    ' "$profile_file" > "$profile_stage" || { rm -- "$profile_stage"; return 1; }
  fi
  {
    print -r -- '# >>> Jobs Homebrew shellenv >>>'
    print -rl -- "$shellenv_line" '# <<< Jobs Homebrew shellenv <<<'
  } >> "$profile_stage"
  if ! cmp -s "$profile_stage" "$profile_file"; then
    cat "$profile_stage" > "$profile_file" || { rm -- "$profile_stage"; jobs_brew_note "无法写入用户配置：$profile_file"; return 1; }
  fi
  rm -- "$profile_stage"
}
# 激活当前进程并验证 Ruby 命令层；只有新安装才持久化 shellenv。
jobs_brew_activate() {
  local brew_env
  brew_env="$("$JOBS_HOMEBREW_BIN" shellenv)" || return 1
  eval "$brew_env" || return 1
  typeset -g JOBS_HOMEBREW_PREFIX="$("$JOBS_HOMEBREW_BIN" --prefix)"
  export PATH="$JOBS_HOMEBREW_PREFIX/bin:$JOBS_HOMEBREW_PREFIX/sbin:$PATH"
  rehash
  HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" config >/dev/null || { jobs_brew_note "Homebrew 命令层复检失败，停止后续业务。"; return 1; }
  if [[ "${1:-}" == installed ]]; then
    if [[ "${JOBS_HOMEBREW_INSTALL_MODE:-}" == user && -z "${HOMEBREW_CASK_OPTS:-}" ]]; then
      export HOMEBREW_CASK_OPTS="--appdir=$HOME/Applications"
    fi
    jobs_brew_save_shellenv || return 1
  fi
}
# 在原版安装位置复用或安装 Homebrew，安装失败必须终止外层业务。
jobs_brew_install_or_exit() {
  local installed=""
  if [[ "${DRY_RUN:-0}" == 1 ]]; then
    jobs_brew_note "演练：Homebrew 系统路径 $(jobs_brew_system_prefix)；用户路径 ${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}；未询问或执行安装。"
    return 0
  fi
  if ! JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
    jobs_brew_choose_installation || exit 1
    case "$JOBS_HOMEBREW_INSTALL_MODE" in
      system) jobs_brew_install_system || jobs_brew_stop_failed_install $? ;;
      user) jobs_brew_install_user || jobs_brew_stop_failed_install $? ;;
      *) jobs_brew_note "安装路径选择无效，停止。"; exit 1 ;;
    esac
    installed=installed
  fi
  jobs_brew_activate "$installed" || exit 1
}
# <<< Jobs Homebrew install choice <<<

show_script_intro() {
  print_styled '1;32' '网页整页截图（jshot）'
  print_styled '0;32' '将网址或本地文件的完整页面保存为 PNG，默认保存到桌面。'
  print_styled '0;32' '可选 Chrome 标签页或独立浏览器。按需补齐 Node.js、Playwright 和浏览器。'
  print_styled '0;32' '交互时保存后继续输入下一页，Ctrl+C 结束。日志在系统临时目录的 jshot.log.*。'
}

parse_arguments() {
  local option
  for option in "$@"; do
    case "$option" in
      -h|--help)
        print -r -- '用法：jshot [--interactive | --current-tab] [--expand-details]'
        print -r -- '--interactive 在独立浏览器中打开或调整页面，返回终端按回车截图。可输入 about:blank 手动打开。'
        print -r -- '--current-tab 使用现有 Chrome 会话截图。交互终端可选择标签页，需要在 Chrome 中允许连接。'
        print -r -- '--expand-details 展开原生 HTML 折叠内容，可与 --current-tab 同时使用。显式指定模式时跳过 fzf。'
        exit 0
        ;;
      --interactive)
        CAPTURE_MODE=explicit
        INTERACTIVE_BROWSER=1
        ;;
      --expand-details)
        CAPTURE_MODE=explicit
        EXPAND_DETAILS=1
        ;;
      --current-tab)
        CAPTURE_MODE=explicit
        CURRENT_TAB=1
        ;;
      *)
        log_message '1;31' '✖ 无效参数。运行 jshot --help 查看用法。'
        return 64
        ;;
    esac
  done
  if (( INTERACTIVE_BROWSER && CURRENT_TAB )); then
    log_message '1;31' '✖ 请在 --interactive 和 --current-tab 中选择一种模式。'
    return 64
  fi
  if (( INTERACTIVE_BROWSER )) && [[ ! -t 0 || ! -t 2 ]]; then
    log_message '1;31' '✖ 浏览器确认模式需要交互终端。'
    return 64
  fi
  return 0
}

find_node_runtime() {
  local node npm prefix node_version npm_version
  local -a node_candidates=("${(@f)$(whence -pa node)}") npm_candidates
  for prefix in "${JOBS_HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}"; do
    [[ -n "$prefix" ]] || continue
    node_candidates+=("$prefix/bin/node" "$prefix/opt/node/bin/node")
  done
  for node in "${node_candidates[@]}"; do
    [[ -x "$node" ]] || continue
    node_version="$("$node" -e '
      if (Number(process.versions.node.split(".")[0]) < 20) process.exit(1);
      console.log(process.versions.node);
    ' 2>/dev/null)" || continue
    npm_candidates=("${node:h}/npm" "${(@f)$(whence -pa npm)}")
    for npm in "${npm_candidates[@]}"; do
      [[ -x "$npm" ]] || continue
      npm_version="$(PATH="${node:h}:$PATH" "$npm" --no-update-notifier --version </dev/null 2>/dev/null)" || continue
      NODE_BIN="$node"
      NPM_BIN="$npm"
      NODE_VERSION="$node_version"
      NPM_VERSION="$npm_version"
      return 0
    done
  done
  return 1
}

check_environment() {
  local action=install
  find_node_runtime && return 0
  if [[ ! -t 0 || ! -t 2 ]]; then
    log_message '1;31' '✖ Node.js 20+ / npm 未就绪。请在交互终端输入目标以准备本轮工具。'
    return 69
  fi
  jobs_brew_install_or_exit || return $?
  find_node_runtime && return 0
  if HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" list --formula node >/dev/null 2>&1; then
    action=reinstall
  fi
  log_message '0;34' "Node.js 20+ / npm 未就绪，执行 brew $action --formula node。"
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 \
    jobs_brew_via_route "$JOBS_HOMEBREW_BIN" "$action" --formula node 2>&1 | /usr/bin/tee -a "$LOG_FILE" || return $?
  rehash
  find_node_runtime && return 0
  log_message '1;31' '✖ Node.js / npm 安装或修复后复检失败。'
  return 69
}

normalize_target() {
  local raw="${1%$'\r'}" candidate=''
  local -a words
  if [[ -e "$raw" || "$raw" == '~/'* && -e "$HOME/${raw#\~/}" ]]; then
    candidate="$raw"
  elif [[ "$raw" != [[:alpha:]]*:* ]]; then
    # Finder may insert one quoted or escaped shell word. Decode it without evaluation.
    words=( ${(z)raw} )
    if (( ${#words} == 1 )); then
      candidate="${(Q)words[1]}"
    else
      candidate="$raw"
    fi
  fi
  case "$candidate" in
    '~') candidate="$HOME" ;;
    '~/'*) candidate="$HOME/${candidate#\~/}" ;;
  esac

  "$NODE_BIN" -e '
    const { existsSync } = require("node:fs");
    const { pathToFileURL } = require("node:url");
    const [raw, localPath] = process.argv.slice(1);
    const input = raw.trim();
    if (!input || /[\u0000-\u001f\u007f]/u.test(raw)) process.exit(1);

    if (localPath && (existsSync(localPath) || /^(?:\/|\.{1,2}\/)/.test(localPath))) {
      console.log(pathToFileURL(localPath).href);
      process.exit(0);
    }

    try {
      // A bare host with a port can otherwise be mistaken for a custom URL scheme.
      const hasPort = /^(?:[\p{L}\p{N}._-]+|\[[\da-f:.]+\]):\d+(?:[/?#]|$)/iu.test(input);
      const hasScheme = /^[a-z][a-z\d+.-]*:/i.test(input);
      const url = new URL(hasScheme && !hasPort ? input : "https://" + input);
      if (!hasScheme && !hasPort && !/^(?:localhost\.?|\[.*\]|.*\..*)$/i.test(url.hostname)) process.exit(1);
      console.log(url.href);
    } catch {
      process.exit(1);
    }
  ' -- "$raw" "$candidate"
}

choose_url() {
  local input='' target_hint="$1"
  while true; do
    print_styled '1;31' "$target_hint" ''
    if ! IFS= read -r input; then
      log_message '0;34' '已取消截图。'
      return 130
    fi
    [[ -n "$input" ]] || { log_message '1;33' '⚠ 请输入浏览器地址，或输入／拖入本地文件。'; continue; }
    if [[ -z "$NODE_BIN" ]]; then
      initialize_log || return $?
      check_environment || return $?
    fi
    if TARGET_URL="$(normalize_target "$input")"; then
      return 0
    fi
    log_message '1;33' '⚠ 未识别该地址或路径。普通域名省略协议时使用 HTTPS。'
  done
}

# 消费退页键后仍排队的按键，避免旧回车选中上一页。
jobs_config_drain_input() {
  local pending_key='' started=$SECONDS
  while IFS= read -r -s -k 1 -t 0.15 pending_key 2>/dev/null; do
    [[ "$pending_key" != $'\003' && "$pending_key" != $'\004' ]] || return 130
    (( SECONDS - started < 2 )) || return 130
  done
  return 0
}
# 使用与同仓录屏入口一致的左键序列。
jobs_config_bind_left() {
  local keymap="$1" widget="$2" modifier
  bindkey -M "$keymap" $'\e[D' "$widget" &&
    bindkey -M "$keymap" $'\eOD' "$widget" &&
    bindkey -M "$keymap" $'\e\e[D' "$widget" &&
    bindkey -M "$keymap" $'\e\eOD' "$widget" || return 1
  for modifier in {2..8}; do
    bindkey -M "$keymap" $'\e[1;'"$modifier"D "$widget" || return 1
  done
}
# 将左键转换为独立的配置返回结果。
jobs_config_back_widget() {
  config_back_requested=1
  BUFFER=''
  zle accept-line
}
# 支持路径编辑和拖入。仅在真实终端启用左键返回。
jobs_read_config_answer() {
  local prompt="${1//\%/%%}" keymap=jobs-jshot-config
  local config_back_requested=0 result_code=0 KEYTIMEOUT=30
  if [[ ! -t 0 || ! -t 2 ]]; then
    print_styled '1;31' "$1" ''
    IFS= read -r answer
    return $?
  fi
  if jobs_jshot_color_ready; then
    prompt=$'%{\033[1;31m%}'"$prompt"$'%{\033[0m%}'
  fi
  zle -N jobs_config_back_widget || return 1
  bindkey -N "$keymap" emacs || return 1
  jobs_config_bind_left "$keymap" jobs_config_back_widget &&
    bindkey -M "$keymap" '^I' self-insert &&
    vared -e -M "$keymap" -m "$keymap" -p "$prompt" answer || result_code=$?
  bindkey -D "$keymap"
  zle -D jobs_config_back_widget
  if (( config_back_requested )); then
    jobs_config_drain_input || return $?
    return 10
  fi
  [[ "$answer" != *$'\e'* ]] || return 130
  return "$result_code"
}
# 用 fzf 单选。显式返回、取消及工具故障分别传递。
find_jshot_fzf() {
  local candidate
  local -a clean_env=(/usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND)
  for candidate in "$(whence -p fzf)" /opt/homebrew/bin/fzf /usr/local/bin/fzf "$HOME/.local/homebrew/bin/fzf"; do
    [[ -x "$candidate" ]] || continue
    "${clean_env[@]}" "$candidate" --version >/dev/null 2>&1 || continue
    if print -r -- 'jshot' | "${clean_env[@]}" "$candidate" "$@" --filter 'jshot' >/dev/null 2>&1; then
      JSHOT_FZF_BIN="$candidate"
      return 0
    fi
  done
  return 1
}

choose_capture_mode() {
  local result='' result_code=0 pressed_key=''
  local keep='不展开（保留网页原样）' expand='展开折叠内容（使用已打开的 Chrome 标签页）'
  local interactive='在浏览器登录或调整页面后截图'
  local isolated_expand='在独立浏览器中展开折叠内容'
  local -a clean_env=(/usr/bin/env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND)
  local -a options=(--height=~10 --layout=reverse --sync --no-sort --no-multi
    --expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-alt-left,ctrl-shift-left,ctrl-alt-shift-left
    --bind=up:up,down:down,esc:abort,ctrl-c:abort
    '--header=↑/↓ 选择 · 回车确认 · ← 返回目标 · Esc / Ctrl+C 取消'
    '--prompt=折叠内容 > ')

  if ! find_jshot_fzf "${options[@]}"; then
    log_message '1;31' '✖ 缺少可用的 fzf。请通过 brew install fzf 安装或修复。'
    return 69
  fi
  if (( INTERACTIVE_BROWSER )); then
    options+=(--bind=start:down+down)
  elif (( CURRENT_TAB )); then
    options+=(--bind=start:down)
  elif (( EXPAND_DETAILS )); then
    options+=(--bind=start:down+down+down)
  fi
  result="$(printf '%s\n' "$keep" "$expand" "$interactive" "$isolated_expand" |
    "${clean_env[@]}" "$JSHOT_FZF_BIN" "${options[@]}")" || result_code=$?
  pressed_key="${result%%$'\n'*}"
  if [[ "$result_code" == [01] && ( "$pressed_key" == left || "$pressed_key" == *-left ) ]]; then
    jobs_config_drain_input || return $?
    return 10
  fi
  case "$result_code" in
    0) ;;
    1)
      log_message '1;33' '⚠ 没有选中截图模式。'
      return 1
      ;;
    130)
      log_message '0;34' '已取消截图。'
      return 130
      ;;
    *)
      log_message '1;31' "✖ fzf 选择失败（退出码 $result_code）。"
      return "$result_code"
      ;;
  esac
  case "${result##*$'\n'}" in
    "$keep") EXPAND_DETAILS=0 INTERACTIVE_BROWSER=0 CURRENT_TAB=0 ;;
    "$expand") EXPAND_DETAILS=1 INTERACTIVE_BROWSER=0 CURRENT_TAB=1 ;;
    "$interactive") EXPAND_DETAILS=0 INTERACTIVE_BROWSER=1 CURRENT_TAB=0 ;;
    "$isolated_expand") EXPAND_DETAILS=1 INTERACTIVE_BROWSER=0 CURRENT_TAB=0 ;;
    *)
      log_message '1;31' '✖ 未识别 fzf 返回的截图模式。'
      return 1
      ;;
  esac
}

normalize_output_path() {
  local raw="${1%$'\r'}" candidate=''
  local -a words
  if [[ -d "$raw" ]]; then
    candidate="$raw"
  else
    words=( ${(z)raw} )
    if (( ${#words} == 1 )); then
      candidate="${(Q)words[1]}"
    else
      candidate="$raw"
    fi
    case "$candidate" in
      '~') candidate="$HOME" ;;
      '~/'*) candidate="$HOME/${candidate#\~/}" ;;
    esac
  fi

  if [[ -d "$candidate" ]]; then
    candidate="${candidate%/}/网页整页截图-$(/bin/date '+%Y%m%d-%H%M%S')-$$.png"
  fi
  [[ "$candidate" == *.[pP][nN][gG] && -d "${candidate:h}" && -w "${candidate:h}" && -x "${candidate:h}" ]] || return 1
  [[ ! -e "$candidate" && ! -L "$candidate" ]] || return 1
  OUTPUT_PATH="${candidate:a}"
}

choose_output_path() {
  local desktop='' answer='' result_code=0
  local hint='保存位置（输入或拖入目录，也可指定新 .png；回车使用系统桌面）'
  desktop="$(/usr/bin/osascript -e 'POSIX path of (path to desktop folder)' 2>/dev/null)"
  [[ "$desktop" == /* ]] || desktop="$HOME/Desktop"
  if [[ -t 0 && -t 2 ]]; then
    if [[ -n "$CAPTURE_MODE" ]]; then
      hint+=' · ← 返回目标'
    else
      hint+=' · ← 返回截图模式'
    fi
  fi

  while true; do
    answer=''
    result_code=0
    jobs_read_config_answer "$hint > " || result_code=$?
    case "$result_code" in
      0) ;;
      10) return 10 ;;
      *)
        log_message '0;34' '已取消截图。'
        return 130
        ;;
    esac
    if normalize_output_path "${answer:-$desktop}"; then
      return 0
    fi
    log_message '1;33' '⚠ 请选择可写的现有目录，或该目录下尚未存在的 .png 文件。'
  done
}

initialize_log() {
  setopt NO_NOMATCH PIPE_FAIL
  LOG_FILE="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jshot.log.XXXXXXXX")" || {
    log_message '1;31' '✖ 无法创建本轮日志。'
    return 1
  }
  log_message '0;34' "日志：$LOG_FILE"
}

# 仅解析公网出口地区，不输出或保存 IP。
jobs_download_region() {
  local trace code=0
  JOBS_ROUTE_REGION="${JOBS_DOWNLOAD_REGION:-}"
  if [ -z "$JOBS_ROUTE_REGION" ]; then
    trace="$(curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
      https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    if [ "$code" -eq 0 ]; then
      JOBS_ROUTE_REGION="$(printf '%s\n' "$trace" | LC_ALL=C awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
    fi
  fi
  case "$JOBS_ROUTE_REGION" in
    CN|cn) JOBS_ROUTE_REGION=CN ;;
    XX|T1|'') JOBS_ROUTE_REGION=unknown ;;
    [A-Z][A-Z]|overseas|OVERSEAS) JOBS_ROUTE_REGION=overseas ;;
    *) JOBS_ROUTE_REGION=unknown ;;
  esac
}
# 只查询公网出口地区。包索引做小流量传输探测，失败不重放安装命令。
jobs_package_source() {
  local official="$1" mirror="$2" probe="$3" region
  local origin rate best=0 code
  JOBS_PACKAGE_SOURCE=''
  command -v curl >/dev/null 2>&1 || return 0
  jobs_download_region || return $?
  region="$JOBS_ROUTE_REGION"
  case "$region" in CN) set -- "$mirror" "$official" ;; *) set -- "$official" ;; esac
  for origin in "$@"; do
    code=0
    rate="$( { curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
      --max-filesize 1048576 --speed-limit 32768 --speed-time 3 \
      --write-out '\n%{http_code} %{size_download} %{speed_download} %{time_starttransfer}\n' \
      "$origin/$probe" 2>/dev/null || printf '\nFAILED %s\n' "$?"; } | LC_ALL=C awk '
        /"name"[[:space:]]*:/ || /<a [^>]*href=.*(whl|tar\.gz)/ || /^v[0-9]+\.[0-9]+\.[0-9]+/ {valid=1}
        END{if ($1=="FAILED") exit $2; if (valid && $1==200 && $2>0 && $3>0) print int(($2<16384 && $4<1) ? 65536 : $3)}')" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    [ "$code" -eq 0 ] || continue
    case "$rate" in ''|*[!0-9]*) continue ;; esac
    if [ "$rate" -gt "$best" ]; then best="$rate"; JOBS_PACKAGE_SOURCE="$origin"; fi
    if [ "$rate" -ge 32768 ]; then break; fi
  done
  if [ -n "$JOBS_PACKAGE_SOURCE" ] && [ -t 2 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-dumb}" != dumb ] &&
     [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
     ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$region" "$JOBS_PACKAGE_SOURCE" >&2
  else
    printf '下载出口 %s · %s\n' "$region" "${JOBS_PACKAGE_SOURCE:-未取得有效样本，沿用原配置}" >&2
  fi
}
# 显式源、认证和离线设置留给包管理器处理。当前进程只传递已验证的公开源。
jobs_npm_source() {
  local package="$1" npm_cli="${2:-npm}" settings
  JOBS_PACKAGE_SOURCE=''
  [ -z "${npm_config_registry+x}${NPM_CONFIG_REGISTRY+x}${YARN_NPM_REGISTRY_SERVER+x}${COREPACK_NPM_REGISTRY+x}${NPM_TOKEN+x}${NODE_AUTH_TOKEN+x}" ] || return 0
  [ ! -f .yarnrc.yml ] && [ ! -f .yarnrc ] || return 0
  settings="$("$npm_cli" config list 2>/dev/null)" || return 0
  if printf '%s\n' "$settings" | LC_ALL=C grep -Ei '^[^;]*(registry|_auth|token|offline|proxy)[[:space:]]*=' >/dev/null; then return 0; fi
  jobs_package_source https://registry.npmjs.org https://registry.npmmirror.com "$package/latest"
}
jobs_npm_run() (
  local package="$1" npm_cli="${2:-npm}"
  shift
  case "$npm_cli" in sudo|*pnpm|*corepack|*npx) npm_cli=npm ;; esac
  jobs_npm_source "$package" "$npm_cli" || return $?
  if [ -n "$JOBS_PACKAGE_SOURCE" ]; then
    if [ "$1" = sudo ]; then "$@" --registry="$JOBS_PACKAGE_SOURCE/"; return $?; fi
    export npm_config_registry="$JOBS_PACKAGE_SOURCE/"
    case "$1" in *corepack) export COREPACK_NPM_REGISTRY="$JOBS_PACKAGE_SOURCE" ;; esac
  fi
  "$@"
)

# 浏览器输出先由 tee 写入纯文本日志，只在终端显示时强调实际提问。
jobs_jshot_display() (
  (( CURRENT_TAB )) && trap '' INT
  if [[ ! -t 1 ]] || ! jobs_jshot_color_ready; then
    exec /bin/cat
  fi
  local line=''
  while IFS= read -r line; do
    case "$line" in
      *按回车*Ctrl+C*取消。) printf '\033[1;31m%s\033[0m\n' "$line" || return 1 ;;
      *退出码*) print_styled '0' "$line" || return 1 ;;
      *) print -r -- "$line" || return 1 ;;
    esac
  done
  [[ -z "$line" ]] || print -rn -- "$line"
)
capture_page() {
  local cache_dir="$HOME/Library/Caches/JobsMacEnv/jshot"
  local chrome='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
  local program='' terminal_confirmation=0
  local -a stage_codes tee_options=(-a)

  [[ -t 0 && -t 2 ]] && terminal_confirmation=1
  # Keep the log pipe open while the existing tab restores after Ctrl+C.
  (( CURRENT_TAB )) && tee_options=(-ai)
  if (( CURRENT_TAB && terminal_confirmation )) && [[ -z "$JSHOT_FZF_BIN" ]]; then
    find_jshot_fzf || :
  fi
  [[ -x "$chrome" ]] || chrome="$HOME$chrome"
  [[ -x "$chrome" ]] || chrome=''
  /bin/mkdir -p "$cache_dir" || return 1

  program="$(/bin/cat <<'NODE'
const { spawnSync } = require('node:child_process');
const { closeSync, existsSync, openSync, readFileSync, readSync, realpathSync } = require('node:fs');
const { constants, copyFile, link, mkdtemp, rm, writeFile } = require('node:fs/promises');
const { homedir } = require('node:os');
const path = require('node:path');
const { setTimeout: pause } = require('node:timers/promises');
const { ReadStream } = require('node:tty');

const [cli, chrome, destination, expandDetails, interactive, terminalConfirmation, currentTab, fzf] = process.argv.slice(1);
const showBrowser = interactive === '1';
const url = readFileSync(0, 'utf8').trimEnd();
const timeout = 45000;
let failure = '无法加载 Playwright 截图组件。';

// Wait for API responses and a short render window without tracking long-lived sockets.
function trackPageRequests(page) {
  const pending = new Set();
  let lastChange = Date.now();
  page.on('request', request => {
    if (!['document', 'fetch', 'xhr'].includes(request.resourceType())) return;
    pending.add(request);
    lastChange = Date.now();
  });
  const finish = request => {
    if (pending.delete(request)) lastChange = Date.now();
  };
  page.on('requestfinished', finish);
  page.on('requestfailed', finish);
  return () => !pending.size && Date.now() - lastChange >= 750;
}

// Let scrolling start while isolated regions are busy so lazy content can enter the viewport.
async function waitForPageReady(page, requestsSettled, waitForRegions = false) {
  const loading = page.locator(
    '[aria-busy="true"]:visible, [role="progressbar"]:not([aria-valuenow]):visible, ' +
    'progress:not([value]):visible, [role="status"]:visible'
  );
  const deadline = Date.now() + 12000;
  let pageBusy = true;
  let regionBusy = false;
  do {
    try {
      const state = await loading.evaluateAll(elements => {
        const state = { pageBusy: false, regionBusy: false };
        for (const element of elements) {
          if (element.getAttribute('role') === 'status' && element.getAttribute('aria-busy') !== 'true' &&
              !/^(?:loading|processing|please wait|加载中|載入中|正在加载|处理中|處理中|请稍候|請稍候)[\s.…。]*$/i
                .test(element.textContent.trim())) continue;
          if (element.closest('[role="region"]')) state.regionBusy = true;
          else state.pageBusy = true;
        }
        return state;
      });
      ({ pageBusy, regionBusy } = state);
      if (!pageBusy && (!waitForRegions || !regionBusy) && requestsSettled()) return true;
    } catch (error) {
      // A login may still be navigating when the user confirms.
      if (!/Execution context was destroyed|Cannot find context with specified id/i.test(error.message)) throw error;
      pageBusy = true;
    }
    await pause(150);
  } while (Date.now() < deadline);
  if (pageBusy) return false;
  if (waitForRegions && regionBusy) {
    console.log('⚠ 部分页面区域仍在加载，截图将使用当前已显示的内容。');
  }
  if (!requestsSettled()) {
    console.log('⚠ 部分网页请求仍在运行，截图将使用当前已加载的内容。');
  }
  return true;
}

// Discard input queued before the prompt without changing the terminal mode.
function discardPendingTerminalInput() {
  const descriptor = openSync('/dev/tty', constants.O_RDONLY | constants.O_NONBLOCK);
  const pending = Buffer.alloc(1024);
  try {
    for (let attempt = 0; attempt < 64; attempt++) {
      if (readSync(descriptor, pending) === 0) return false;
    }
    return false;
  } catch (error) {
    if (error.code === 'EAGAIN' || error.code === 'EWOULDBLOCK') return true;
    throw error;
  } finally {
    closeSync(descriptor);
  }
}

// Read a fresh Enter from the terminal independently of the URL input pipe.
async function waitForTerminalEnter(page, prompt) {
  if (!discardPendingTerminalInput()) return false;
  const input = new ReadStream(openSync('/dev/tty', 'r'));
  input.setEncoding('utf8');
  let answer = '';
  let cancel;
  try {
    return await new Promise(resolve => {
      cancel = () => resolve(false);
      input.on('data', chunk => {
        answer += chunk;
        const newline = answer.indexOf('\n');
        if (newline !== -1) resolve(answer.slice(0, newline).replace(/\r$/, '') === '');
      });
      input.once('end', cancel);
      input.once('close', cancel);
      input.once('error', cancel);
      page?.once('close', cancel);
      if (page?.isClosed()) {
        cancel();
        return;
      }
      console.log(prompt);
    });
  } finally {
    page?.off('close', cancel);
    input.destroy();
  }
}

// Playwright includes the target URL in errors. Extract only its navigation error code.
function navigationErrorCode(error) {
  return /^page\.goto: net::(ERR_[A-Z0-9_]+)\b/.exec(error.message)?.[1];
}

async function loadScrollableContent(page, expand, state = null) {
  return page.evaluate(async ({ expand, state }) => {
    const pause = ms => new Promise(resolve => setTimeout(resolve, ms));
    const root = document.scrollingElement || document.documentElement;
    const deadline = performance.now() + 12000;
    const openDetails = () => {
      const details = document.querySelectorAll('details');
      for (const element of details) {
        const group = element.getAttribute('name');
        if (state && !state.details.has(element) && (group || !element.open)) {
          state.details.set(element, { group, open: element.getAttribute('open') });
        }
        // Named groups close siblings automatically. Allow them all to open for this capture.
        if (group) element.removeAttribute('name');
        if (!element.open) element.open = true;
      }
      return details.length;
    };
    try {
      let bottom = -1;
      while (performance.now() < deadline) {
        if (expand) openDetails();
        const next = Math.max(0, root.scrollHeight - innerHeight);
        if (scrollY >= next && bottom === next) break;
        if (scrollY >= next) bottom = next;
        window.scrollTo({ top: scrollY + Math.max(1, innerHeight * 0.8), behavior: 'instant' });
        await pause(scrollY >= next ? 350 : 80);
      }
      if (expand) openDetails();
      await Promise.race([
        Promise.all([...document.images].map(image => image.decode().catch(() => {}))),
        pause(2500),
      ]);
      return expand ? openDetails() : 0;
    } finally {
      window.scrollTo({ top: 0, behavior: 'instant' });
    }
  }, { expand, state });
}

// Some app shells scroll a viewport-sized main region instead of the document.
async function expandMainScrollArea(page, state = null) {
  return page.evaluate(state => {
    const root = document.scrollingElement;
    if (!root || root.scrollHeight > root.clientHeight + 1) return false;

    const mainAreas = [...document.querySelectorAll('main, [role="main"]')];
    const scrollAreas = new Set();
    const isScrollable = area => /^(auto|scroll|overlay)$/.test(getComputedStyle(area).overflowY) &&
      area.scrollHeight > area.clientHeight + 1;
    for (const main of mainAreas) {
      for (let area = main; area && area !== document.body; area = area.parentElement) {
        const bounds = area.getBoundingClientRect();
        const fillsViewport = bounds.width >= innerWidth * 0.8 && bounds.height >= innerHeight * 0.75;
        if (fillsViewport && isScrollable(area)) {
          scrollAreas.add(area);
          break;
        }
      }
    }
    // A desktop workspace can have a scrolling main panel alongside a fixed sidebar.
    if (state && !scrollAreas.size && mainAreas.length === 1) {
      const [main] = mainAreas;
      const candidates = new Set([main, ...main.children, ...main.querySelectorAll('[role="region"]')]);
      for (const area of candidates) {
        if (area.clientWidth >= main.clientWidth * 0.8 && area.clientHeight >= main.clientHeight * 0.7 &&
            area.clientHeight >= innerHeight * 0.5 && isScrollable(area)) scrollAreas.add(area);
      }
    }
    if (scrollAreas.size !== 1) return false;
    const [area] = scrollAreas;
    const resize = (element, properties) => {
      if (state) {
        const originalStyle = element.getAttribute('style');
        const originalCssText = element.style.cssText;
        const previous = Object.keys(properties).map(property =>
          [property, element.style.getPropertyValue(property), element.style.getPropertyPriority(property)]);
        state.areas.push({
          element, previous, originalStyle, originalCssText,
          top: element.scrollTop, left: element.scrollLeft,
        });
      }
      for (const [property, value] of Object.entries(properties)) {
        element.style.setProperty(property, value, 'important');
      }
    };
    const size = { height: 'auto', 'max-height': 'none', 'overflow-x': 'visible', 'overflow-y': 'visible' };
    resize(area, state ? { ...size, 'flex-grow': '0', 'flex-shrink': '0', 'flex-basis': 'auto' } : size);
    area.scrollTop = 0;
    if (state) {
      for (let parent = area.parentElement; parent && parent !== root; parent = parent.parentElement) {
        if (parent.scrollHeight > parent.clientHeight + 1 &&
            /^(hidden|clip|auto|scroll|overlay)$/.test(getComputedStyle(parent).overflowY)) resize(parent, size);
      }
    }
    return root.scrollHeight > root.clientHeight + 1;
  }, state);
}

const pdfViewerOrigin = 'chrome-extension://mhjfbmdgcfjbbpaeojofohoefgiehjai/';

function findPdfViewer(page) {
  return page.mainFrame().childFrames().find(frame => frame.url().startsWith(pdfViewerOrigin));
}

async function measurePdfViewer(page) {
  const viewer = findPdfViewer(page);
  for (const frame of viewer?.childFrames() || []) {
    const geometry = await frame.evaluate(() => {
      const sizer = document.querySelector('#sizer:has(~ embed[type="application/x-google-chrome-pdf"])');
      if (!sizer?.offsetHeight) return null;
      return {
        width: Math.max(0, sizer.offsetWidth - innerWidth),
        height: Math.max(0, sizer.offsetHeight - innerHeight),
      };
    });
    if (geometry) return geometry;
  }
  return null;
}

async function fitBrowserViewport(page, measure, geometry) {
  for (let attempt = 0; geometry && attempt < 3; attempt++) {
    const { width, height } = page.viewportSize();
    if (geometry.width === 0 && geometry.height === 0) return true;
    await page.setViewportSize({ width: width + geometry.width, height: height + geometry.height });
    await pause(350);
    geometry = await measure(page);
  }
  return Boolean(geometry && !geometry.width && !geometry.height);
}

// Chrome's PDF viewer scrolls in a native frame. Give that frame room to paint all pages.
async function fitPdfViewer(page) {
  const deadline = Date.now() + 10000;
  do {
    const geometry = await measurePdfViewer(page);
    if (geometry) return fitBrowserViewport(page, measurePdfViewer, geometry);
    await pause(150);
  } while (Date.now() < deadline);
  return false;
}

async function measureBrowserScrollArea(page) {
  return page.evaluate(() => {
    const root = document.scrollingElement;
    if (!root || root.scrollHeight > root.clientHeight + 1) return { width: 0, height: 0 };
    const scopes = [document];
    let largestArea = 0;
    let height = 0;
    for (const scope of scopes) {
      for (const element of scope.querySelectorAll('*')) {
        if (element.shadowRoot) scopes.push(element.shadowRoot);
        if (element.clientWidth < innerWidth * 0.8 || element.clientHeight < innerHeight * 0.5 ||
            element.scrollHeight <= element.clientHeight + 1) continue;
        const style = getComputedStyle(element);
        const area = element.clientWidth * element.clientHeight;
        if (area > largestArea && style.visibility === 'visible' && /^(auto|scroll|overlay)$/.test(style.overflowY)) {
          largestArea = area;
          height = element.scrollHeight - element.clientHeight;
        }
      }
    }
    return { width: 0, height };
  });
}

async function screenshotFullPage(page) {
  try {
    return await page.screenshot({ type: 'png', fullPage: true, scale: 'css', timeout });
  } catch (error) {
    if (!/Unable to capture screenshot|Timeout/i.test(error.message)) throw error;
    const session = await page.context().newCDPSession(page);
    try {
      const { cssContentSize, cssLayoutViewport } = await session.send('Page.getLayoutMetrics');
      const viewport = page.viewportSize() || { width: cssLayoutViewport.clientWidth, height: cssLayoutViewport.clientHeight };
      const width = Math.max(viewport.width, cssContentSize.width);
      const height = Math.max(viewport.height, cssContentSize.height);
      const scale = Math.min(22000 / Math.max(width, height), Math.sqrt(50000000 / (width * height)));
      if (scale >= 1) throw error;
      const capture = async ratio => {
        const { data } = await session.send('Page.captureScreenshot', {
          format: 'png',
          captureBeyondViewport: true,
          clip: { x: 0, y: 0, width, height, scale: ratio },
        });
        console.log(`浏览器无法按原尺寸输出，整页已按 ${Math.round(ratio * 100)}% 比例截图。`);
        return Buffer.from(data, 'base64');
      };
      try {
        return await capture(scale);
      } catch (captureError) {
        if (!/Unable to capture screenshot/i.test(captureError.message)) throw captureError;
        return await capture(scale * 0.75);
      }
    } finally {
      await session.detach();
    }
  }
}

async function savePng(image) {
  const staging = await mkdtemp(path.join(path.dirname(destination), '.jshot-'));
  try {
    const temp = path.join(staging, 'screenshot.png');
    await writeFile(temp, image);
    try {
      await link(temp, destination);
    } catch (error) {
      if (!['ENOTSUP', 'EOPNOTSUPP', 'EPERM'].includes(error.code)) throw error;
      await copyFile(temp, destination, constants.COPYFILE_EXCL);
    }
  } finally {
    await rm(staging, { recursive: true, force: true });
  }
}

async function prepareScrollableContent(page, state = null) {
  let mainExpanded = await expandMainScrollArea(page, state);
  const shouldExpand = expandDetails === '1';
  let detailsCount = await loadScrollableContent(page, shouldExpand, state);
  if (state && detailsCount && !mainExpanded && await expandMainScrollArea(page, state)) {
    mainExpanded = true;
    detailsCount = await loadScrollableContent(page, shouldExpand, state);
  }
  if (mainExpanded) console.log('已展开网页的主滚动区域。');
  if (shouldExpand) {
    console.log(detailsCount > 0
      ? `已展开 ${detailsCount} 项原生 HTML 折叠内容。`
      : '未找到可展开的原生 HTML 折叠内容。');
  }
}

async function restoreCurrentTab(state) {
  await state.evaluate(state => {
    for (const [element, { open }] of state.details) {
      if (element.getAttribute('open') === open) continue;
      if (open === null) element.removeAttribute('open');
      else element.setAttribute('open', open);
    }
    for (const [element, { group }] of state.details) {
      if (group) element.setAttribute('name', group);
    }
    for (const { element, previous } of state.areas.toReversed()) {
      for (const [property, value, priority] of previous) {
        if (value) element.style.setProperty(property, value, priority);
        else element.style.removeProperty(property);
      }
    }
    for (const { element, left, top } of state.areas) {
      element.scrollTo({ left, top, behavior: 'instant' });
    }
    window.scrollTo({ left: state.x, top: state.y, behavior: 'instant' });
    for (const { element, originalStyle, originalCssText } of state.areas) {
      const restoredStyle = element.getAttribute('style');
      if (restoredStyle === originalStyle || element.style.cssText !== originalCssText) continue;
      if (originalStyle === null) element.removeAttribute('style');
      else element.setAttribute('style', originalStyle);
    }
  });
}

async function connectCurrentChrome(chromium) {
  const debuggingPage = 'chrome://inspect/#remote-debugging';
  const metadata = path.join(homedir(), 'Library/Application Support/Google/Chrome/DevToolsActivePort');
  const canRetry = terminalConfirmation === '1';
  let settingsRequested = false;

  while (true) {
    if (!existsSync(metadata)) {
      failure = `Chrome 远程调试尚未就绪。请在 ${debuggingPage} 启用远程调试。已开启时，请检查终端是否获准访问 Chrome 应用数据。`;
      if (!canRetry) throw new Error('Chrome debugging metadata unavailable');
    } else {
      failure = '未能连接现有 Chrome。请确认远程调试已开启，重试时在 Chrome 弹窗允许本次连接。';
      console.log('正在连接现有 Chrome。请在 Chrome 弹出的提示中允许本次连接。');
      try {
        return await chromium.connectOverCDP('chrome', { noDefaults: true, isLocal: true, timeout });
      } catch (error) {
        if (!canRetry) throw error;
      }
    }
    if (!settingsRequested) {
      settingsRequested = true;
      const result = spawnSync('/usr/bin/open', ['-b', 'com.google.Chrome', debuggingPage], {
        stdio: 'ignore',
        timeout: 5000,
      });
      console.log(result.status === 0
        ? `已在 Chrome 打开远程调试设置 ${debuggingPage}。`
        : `无法自动打开远程调试设置。请在 Chrome 地址栏打开 ${debuggingPage}。`);
    }
    if (!(await waitForTerminalEnter(null, `${failure} 按回车重新检查或连接，Ctrl+C 取消。`))) {
      return null;
    }
  }
}

function collectChromeTabs(browser) {
  return browser.contexts().flatMap(context => context.pages()).flatMap(page => {
    if (page.isClosed()) return [];
    const currentAddress = page.url();
    try {
      return [{ page, address: new URL(currentAddress), currentAddress }];
    } catch {
      return [];
    }
  });
}

async function chromeTabLabel({ page, address }, index) {
  const title = await page.locator('title').textContent({ timeout: 400 }).catch(() => '');
  const cleanTitle = (title || '').replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g, ' ').trim().slice(0, 55);
  const location = `${address.protocol}//${address.host}${address.pathname}`.slice(0, 115);
  const suffix = [address.search && '含查询参数', address.hash && '含片段'].filter(Boolean).join('、');
  return `标签页 ${index + 1}  ${location}${suffix ? `（${suffix}）` : ''}${cleanTitle ? `  ${cleanTitle}` : ''}`;
}

function chooseChromeTab(rows, hint, backLabel) {
  const env = { ...process.env };
  for (const option of ['FZF_DEFAULT_OPTS', 'FZF_DEFAULT_OPTS_FILE', 'FZF_DEFAULT_COMMAND']) delete env[option];
  const tty = openSync('/dev/tty', constants.O_WRONLY);
  try {
    // fzf draws the labels on the terminal. Only its selected ID is used by the script.
    const result = spawnSync(fzf, [
      '--height=~14', '--layout=reverse', '--no-sort', '--no-multi', '--sync',
      '--delimiter=\t', '--with-nth=2..', '--bind=esc:abort,ctrl-c:abort',
      '--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-alt-left,ctrl-shift-left,ctrl-alt-shift-left',
      '--prompt=选择 Chrome 标签页 > ',
      `--header=${hint} · ↑/↓ 选择 · 回车确认 · ← ${backLabel} · Esc / Ctrl+C 取消`,
    ], {
      env,
      input: rows.map(row => row.join('\t')).join('\n') + '\n',
      encoding: 'utf8',
      stdio: ['pipe', 'pipe', tty],
    });
    if (result.status === 130 || result.signal === 'SIGINT') return null;
    if (result.error || ![0, 1].includes(result.status)) throw new Error('Chrome tab selection failed');
    const [key, row] = result.stdout.trimEnd().split('\n');
    if (key === 'left' || key.endsWith('-left')) return 'back';
    return row?.split('\t', 1)[0] || 'scan';
  } finally {
    closeSync(tty);
  }
}

async function openInCurrentChrome(context) {
  failure = '无法在当前 Chrome 打开目标标签页。';
  const page = await context.newPage();
  try {
    const response = await page.goto(url, { waitUntil: 'domcontentloaded', timeout });
    if (response && response.status() >= 400) {
      console.log(`⚠ Chrome 打开的页面返回 HTTP ${response.status()}，请核对浏览器实际显示的内容。`);
    }
  } catch (error) {
    const code = navigationErrorCode(error);
    console.log(`⚠ Chrome 打开地址时遇到问题${code ? `（${code}）` : ''}，可在新打开的原会话标签页中调整。`);
  }
  const prompt = '请在 Chrome 新打开的标签页确认页面内容。跳转或登录完成后回终端按回车截图，Ctrl+C 取消。';
  while (await waitForTerminalEnter(page, prompt)) {
    if (page.url() && page.url() !== 'about:blank' && !page.url().startsWith('chrome-error:')) return page;
    console.log('⚠ 标签页尚未显示目标内容。');
  }
  return null;
}

async function selectCurrentTab(browser) {
  const requested = new URL(url);
  let showOtherTabs = false;
  while (browser.isConnected()) {
    const tabs = collectChromeTabs(browser);
    const exact = tabs.filter(tab => tab.address.href === url);
    if (!showOtherTabs && exact.length === 1) return exact[0].page;

    const matchHint = exact.length ? '找到多个同地址标签页' : '没有完全匹配的标签页';
    const hint = showOtherTabs ? '其他已授权的 Chrome 网页' : matchHint;
    failure = `现有 Chrome ${matchHint}。请在已授权的 Chrome 打开并核对目标地址。`;
    if (terminalConfirmation !== '1') throw new Error('Could not select a unique existing tab');
    if (!fzf) {
      if (!(await waitForTerminalEnter(null, `${failure} 按回车重新查找，Ctrl+C 取消。`))) return null;
      continue;
    }

    const context = browser.contexts()[0];
    const webTabs = tabs.filter(({ address }) => /^https?:$/.test(address.protocol));
    const sameHostTabs = webTabs.filter(({ address }) => address.hostname === requested.hostname);
    const otherTabs = webTabs.filter(({ address }) => address.hostname !== requested.hostname);
    const candidates = showOtherTabs ? otherTabs : (exact.length ? exact : sameHostTabs);
    const rows = showOtherTabs ? [['related', '返回同主机标签页']] : [['scan', '重新查找标签页']];
    if (!showOtherTabs && !exact.length && context && ['http:', 'https:', 'file:'].includes(requested.protocol)) {
      rows.push(['open', '在当前 Chrome 打开输入地址']);
    }
    rows.push(...await Promise.all(candidates.map(async (tab, index) =>
      [String(index), await chromeTabLabel(tab, index)])));
    if (!showOtherTabs && !exact.length && otherTabs.length) rows.push(['other', '从其他已打开的网页选择']);
    const selection = chooseChromeTab(rows, hint, showOtherTabs ? '返回同主机列表' : '返回保存位置');
    if (selection === null) return null;
    // Allow Chrome's events for new or navigated tabs to reach Playwright after fzf exits.
    await pause(100);
    if (selection === 'related' || (selection === 'back' && showOtherTabs)) {
      showOtherTabs = false;
      continue;
    }
    if (selection === 'other') {
      showOtherTabs = true;
      continue;
    }
    if (selection === 'back') {
      process.exitCode = 10;
      return null;
    }
    if (selection === 'open') return openInCurrentChrome(context);
    if (selection === 'scan') continue;
    const selected = candidates[Number(selection)];
    if (selected && !selected.page.isClosed() && selected.page.url() === selected.currentAddress) return selected.page;
    console.log('⚠ 标签页已关闭或地址已改变，正在重新查找。');
  }
  failure = '现有 Chrome 已断开连接，请保持浏览器打开后重试。';
  throw new Error('Current Chrome disconnected');
}

async function captureCurrentTab(chromium) {
  const browser = await connectCurrentChrome(chromium);
  if (!browser) return null;
  try {
    const page = await selectCurrentTab(browser);
    if (!page) return null;
    const selectedAddress = page.url();
    failure = '当前 Chrome 标签页截图失败。请保持目标页面打开并重试。';
    console.log('已匹配现有 Chrome 标签页，按当前页面状态截图。');
    const state = await page.evaluateHandle(() => ({
      x: window.scrollX, y: window.scrollY, details: new Map(), areas: [],
    }));
    let interrupted = false;
    const interrupt = () => { interrupted = true; };
    process.on('SIGINT', interrupt);
    let image;
    try {
      await prepareScrollableContent(page, state);
      if (interrupted) return null;
      image = await screenshotFullPage(page);
      if (page.url() !== selectedAddress) throw new Error('Current tab navigated during capture');
    } finally {
      // Keep the user's tab and restore the temporary expansion before disconnecting.
      try {
        await restoreCurrentTab(state);
      } catch (error) {
        if (!page.isClosed()) {
          failure = '原标签页的临时截图调整无法恢复，请检查页面是否已切换。';
          throw error;
        }
      } finally {
        process.off('SIGINT', interrupt);
        await state.dispose();
      }
    }
    return interrupted ? null : image;
  } finally {
    await browser.close();
  }
}

async function saveScreenshot(image) {
  failure = '保存 PNG 失败，请检查目录权限或文件是否已存在。';
  await savePng(image);
  console.log(`图片尺寸为 ${image.readUInt32BE(16)} × ${image.readUInt32BE(20)} 像素。`);
}

async function main() {
  const packageCli = realpathSync(cli);
  const packageRoot = path.dirname(packageCli);
  const { name, version } = require(path.join(packageRoot, 'package.json'));
  if (name !== 'playwright-core' || typeof version !== 'string') {
    throw new Error('Unexpected Playwright package');
  }
  const { chromium } = require(packageRoot);
  console.log(`本次使用 Playwright ${version}。`);
  if (currentTab === '1') {
    const image = await captureCurrentTab(chromium);
    if (image) await saveScreenshot(image);
    else if (!process.exitCode) {
      console.log('已取消截图。');
      process.exitCode = 130;
    }
    return;
  }
  let executablePath = chrome || undefined;
  let browser;
  // A temporary regular profile also lets Chromium open its native pages.
  const launch = (ignoreHTTPSErrors = false) => chromium.launchPersistentContext('', {
    headless: !showBrowser,
    chromiumSandbox: true,
    executablePath,
    channel: executablePath ? undefined : 'chromium',
    viewport: { width: 1440, height: 900 },
    // Keep Chrome's native viewer frames and screenshot viewport in the same pixels on Retina.
    args: ['--force-device-scale-factor=1'],
    acceptDownloads: false,
    ignoreHTTPSErrors,
    timeout,
  });
  let image;
  try {
    failure = '无法启动截图浏览器。';
    if (executablePath) {
      try {
        browser = await launch();
      } catch {
        executablePath = undefined;
        console.log('Chrome 启动检查未通过，改用 Playwright Chromium。');
      }
    }
    if (!browser) {
      console.log('正在检查 Playwright Chromium，缺失时下载完整浏览器。');
      failure = 'Chromium 准备失败，请检查网络与可用磁盘空间。';
      const setup = spawnSync(process.execPath, [packageCli, 'install', 'chromium', '--no-shell'], { stdio: 'inherit' });
      if (setup.status !== 0) throw new Error('Chromium setup failed');
      failure = '无法启动截图浏览器。';
      browser = await launch();
    }

    let page;
    let requestsSettled;
    const openPage = async () => {
      page = browser.pages()[0] || await browser.newPage();
      requestsSettled = trackPageRequests(page);
      return page.goto(url, { waitUntil: 'domcontentloaded', timeout });
    };
    failure = '浏览器未能打开目标页面。请检查地址、文件或网络。';
    console.log('正在用浏览器打开目标…');
    let response;
    try {
      response = await openPage();
    } catch (error) {
      const code = navigationErrorCode(error);
      if (code?.startsWith('ERR_CERT_') && terminalConfirmation === '1') {
        console.log(`⚠ ${new URL(url).host} 的网页导航遇到 HTTPS 证书错误（${code}）。`);
        console.log('继续后，仅本次独立浏览器会话会忽略 HTTPS 证书错误。请先确认目标站点可信。');
        failure = '无法在终端等待证书异常确认。';
        if (!(await waitForTerminalEnter(page, '按回车继续截图，按 Ctrl+C 取消。'))) {
          console.log('已取消截图。');
          process.exitCode = 130;
          return;
        }

        failure = '确认后浏览器仍无法打开目标，请检查地址和网络。';
        console.log('已确认忽略本次截图会话的证书错误，正在重新打开网页…');
        await browser.close();
        browser = await launch(true);
        response = await openPage();
      } else {
        if (url.startsWith('blob:')) {
          failure = '浏览器无法读取此 Blob。请使用浏览器确认模式，在本次会话中打开生成它的页面。';
        } else if (/Download is starting|net::ERR_ABORTED|net::ERR_UNKNOWN_URL_SCHEME/i.test(error.message)) {
          failure = '浏览器没有打开可截图的页面。可选浏览器确认模式，从 about:blank 手动打开目标。';
        }
        throw error;
      }
    }
    if (response && response.status() >= 400) {
      console.log(`⚠ 网页返回 HTTP ${response.status()}，本次截图将记录实际返回的页面。`);
    }
    await page.waitForLoadState('load', { timeout: 10000 }).catch(error => {
      if (error.name !== 'TimeoutError') throw error;
    });

    if (showBrowser) {
      failure = '无法在终端等待截图确认。';
      const prompt = '请在打开的浏览器标签页中打开或调整目标。页面就绪后回终端按回车截图，Ctrl+C 或关闭标签页取消。';
      if (!(await waitForTerminalEnter(page, prompt))) {
        console.log('已取消截图。');
        process.exitCode = 130;
        return;
      }
    }
    failure = '网页仍显示加载状态。可选择在浏览器中确认数据加载后截图。';
    if (!(await waitForPageReady(page, requestsSettled))) throw new Error('Page still loading');
    if ((!showBrowser && /^application\/pdf\b/i.test(response?.headers()['content-type'] || '')) ||
        findPdfViewer(page)) {
      failure = '浏览器的 PDF 阅读器未能展开全部页面。';
      if (!(await fitPdfViewer(page))) throw new Error('PDF viewer did not fit');
    } else if (page.url().startsWith('chrome://')) {
      failure = '未能展开浏览器内置页面的完整滚动区域。';
      const geometry = await measureBrowserScrollArea(page);
      if (!(await fitBrowserViewport(page, measureBrowserScrollArea, geometry))) throw new Error('Browser page did not fit');
    }
    await prepareScrollableContent(page);
    if (!(await waitForPageReady(page, requestsSettled, true))) throw new Error('Page still loading');
    failure = '网页渲染失败或超时。';
    image = await screenshotFullPage(page);
  } finally {
    await browser?.close();
  }

  await saveScreenshot(image);
}

main().catch(error => {
  const navigationCode = navigationErrorCode(error);
  const code = navigationCode || (error.name === 'TimeoutError' ? 'TIMEOUT' : error.code);
  if (navigationCode?.startsWith('ERR_CERT_')) {
    failure = '网页 HTTPS 证书校验失败。可从交互终端运行并确认继续本次截图。';
  }
  const detail = /^[A-Z][A-Z0-9_]+$/.test(code || '') ? `（${code}）` : '';
  console.error(`✖ ${failure}${detail}`);
  process.exitCode = 1;
});
NODE
  )"

  log_message '0;34' "本次使用 Node.js $NODE_VERSION、npm $NPM_VERSION。"
  log_message '0;34' '正在从 npm 缓存或当前配置的源解析兼容的 Playwright，首次运行需要网络。'
  (
    local cli=''
    cd "$cache_dir" || exit 1
    export PLAYWRIGHT_BROWSERS_PATH="$cache_dir/browsers"
    export PATH="${NODE_BIN:h}:$PATH"
    # npm resolves the bare package name against the active Node.js and npm versions.
    cli="$(jobs_npm_run playwright-core "$NPM_BIN" --cache "$cache_dir/npm" --loglevel error --no-update-notifier exec \
      --prefer-offline --engine-strict --ignore-scripts --no-audit --yes --package playwright-core -- \
      /bin/zsh -fc 'whence -p playwright-core' </dev/null)" || {
      local npm_status=$?
      print -r -- "✖ Playwright 准备失败（npm 退出码 $npm_status）。"
      exit "$npm_status"
    }
    print -r -- "$TARGET_URL" | "$NODE_BIN" -e "$program" -- \
      "$cli" "$chrome" "$OUTPUT_PATH" "$EXPAND_DETAILS" "$INTERACTIVE_BROWSER" "$terminal_confirmation" "$CURRENT_TAB" "$JSHOT_FZF_BIN"
  ) 2>&1 | /usr/bin/tee "${tee_options[@]}" "$LOG_FILE" | jobs_jshot_display
  stage_codes=("${pipestatus[@]}")
  if (( stage_codes[1] == 10 )); then
    jobs_config_drain_input || return $?
    return 10
  fi
  if (( stage_codes[1] == 130 )); then
    return 130
  fi
  if (( stage_codes[1] || stage_codes[2] || stage_codes[3] )); then
    log_message '1;31' "✖ 截图失败。详见 $LOG_FILE"
    return 1
  fi
  log_message '1;32' "✔ 已保存：$OUTPUT_PATH"
}

run_capture_task() {
  local config_step=url result_code=0 use_menu=0
  local TARGET_URL='' OUTPUT_PATH=''
  if [[ -t 0 && -t 2 && -z "$CAPTURE_MODE" ]]; then
    use_menu=1
    # 菜单选择只对当前页面有效，显式命令行选项则贯穿整个会话。
    local EXPAND_DETAILS=0 INTERACTIVE_BROWSER=0 CURRENT_TAB=0
  fi
  while true; do
    result_code=0
    case "$config_step" in
      url)
        choose_url "$1" || return $?
        if (( use_menu )); then
          config_step=mode
        else
          config_step=output
        fi
        ;;
      mode)
        choose_capture_mode || result_code=$?
        case "$result_code" in
          0) config_step=output ;;
          10) config_step=url ;;
          *) return "$result_code" ;;
        esac
        ;;
      output)
        choose_output_path || result_code=$?
        case "$result_code" in
          0)
            capture_page || result_code=$?
            if (( result_code != 10 )); then
              return "$result_code"
            fi
            ;;
          10)
            if (( use_menu )); then
              config_step=mode
            else
              config_step=url
            fi
            ;;
          *) return "$result_code" ;;
        esac
        ;;
    esac
  done
}

main() {
  local jobs_intro_answer='' target_hint='浏览器地址或本地文件 > '
  show_script_intro
  parse_arguments "$@" || return $?
  if [[ -t 0 ]]; then
    while true; do
      IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || return 130
      [[ -z "$jobs_intro_answer" ]] && break
    done
  fi
  while true; do
    run_capture_task "$target_hint" || return $?
    [[ -t 0 && -t 2 ]] || return 0
    target_hint='下一个浏览器地址或本地文件（Ctrl+C 结束） > '
  done
}

main "$@"
