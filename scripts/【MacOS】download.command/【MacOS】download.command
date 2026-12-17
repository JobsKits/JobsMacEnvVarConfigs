#!/bin/zsh
# shell: zsh
# 脚本自述：
# - 脚本名称：【MacOS】download.command
# - 核心用途：传入网页或媒体地址，识别静态和动态视频。单个直接保存，多个按页面归档。
# - 优先复用已获授权的同网址标签页；--current-tab 限定原页，--no-browser-scan 禁用浏览器扫描。
# - 影响范围：会在当前目录写入下载文件，并通过网络访问目标媒体站点或已配置的 cobalt API。
# - 运行提示：按回车确认。每轮结束直接粘贴下一个网址。网址为空或无效时重新询问，Ctrl+C 停止。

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

# >>> Jobs list parent confirmation >>>
# 只读确认键；返回码20仅交给实际启动本功能的list父菜单。
jobs_list_confirm_start() {
  emulate -L zsh
  local jobs_list_key='' jobs_list_prefix='' jobs_list_direction='' jobs_list_position
  local -F jobs_list_drain_until
  [[ -t 0 ]] || return 130
  print -u2 -n -r -- "$(jobs_prompt_render '按回车继续；← 返回功能菜单；Esc / Ctrl+C 取消：')"
  while true; do
    IFS= read -rsk1 jobs_list_key || return 130
    case "$jobs_list_key" in
      $'\r'|$'\n') print -u2; return 0 ;;
      $'\e')
        jobs_list_prefix=''
        IFS= read -rsk1 -t 0.5 jobs_list_prefix || { print -u2; return 130; }
        case "$jobs_list_prefix" in
          '['|'O')
            for jobs_list_position in {1..12}; do
              IFS= read -rsk1 -t 0.5 jobs_list_direction || { print -u2; return 130; }
              case "$jobs_list_direction" in
                [0-9]|';'|':') continue ;;
                [[:alpha:]]|'~') break ;;
                *) print -u2; return 130 ;;
              esac
            done
            if [[ "$jobs_list_direction" == D ]]; then
              # 返回前丢弃重复左键和排队回车，避免父菜单自动选中。
              zmodload zsh/datetime || return 130
              jobs_list_drain_until=$(( EPOCHREALTIME + 0.5 ))
              while (( EPOCHREALTIME < jobs_list_drain_until )); do
                IFS= read -rsk1 -t 0.08 jobs_list_key || break
              done
              print -u2
              return 20
            fi
            ;;
          *) print -u2; return 130 ;;
        esac
        ;;
      $'\003') print -u2; return 130 ;;
    esac
  done
}
# 独立启动保留原read参数；list来源的返回/取消立即结束子脚本而不执行业务。
jobs_list_intro_read() {
  if [[ "${JOBS_LIST_PARENT_MENU:-}" != list ]]; then
    builtin read "$@"
    return $?
  fi
  local jobs_list_confirm_status=0
  jobs_list_confirm_start || jobs_list_confirm_status=$?
  (( jobs_list_confirm_status == 0 )) || exit "$jobs_list_confirm_status"
}
# <<< Jobs list parent confirmation <<<


# ---------- 基础路径 ----------
# 仅渲染自述：标题红色加粗，编号正文蓝色常规字重；非彩色终端输出纯文本。
# JOBS_INPUT_CHOICE_STYLE_BEGIN
# 只展示提示选项；不读取答案、不改变默认值、返回码或业务环境。
# URL仅供显示；纯文本日志传color=0。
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
# URL仅供显示；纯文本日志传color=0。
jobs_url_stream() {
  local url_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then url_color=1; fi
  jobs_url_format "$url_color" "${1:-1}"
}
jobs_prompt_color_ready() {
  env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null && return 1
  [ -z "${NO_COLOR+x}" ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
    [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]
}
# 使用原生 awk 按实际输出类型显示提示与普通文本。
jobs_prompt_format() {
  # 中文字符类按UTF-8字符处理，仅约束此awk进程，保留调用者locale。
  LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="${1:-0}" -v lines="${2:-0}" -v question="${3:-0}" '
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
    # 明确等待输入的提示覆盖原样式，普通输出保留原样式和 URL 高亮。
    function render(value) {
      if (!question) return urlRender(value)
      value = urlClean(value, 0)
      return color && value != "" ? esc "[1;31m" value esc "[0m" : value
    }
    BEGIN { esc = sprintf("%c", 27); first = 1; urlInit() }
    {
      if (lines == 2) {
        if (!first) printf "%s\n", render(pending)
        pending = $0
        first = 0
        next
      }
      if (!lines && !first) printf "\n"
      printf "%s", render($0)
      if (lines) printf "\n"
      first = 0
    }
    END {
      if (lines == 2 && !first) {
        sub(sprintf("%c", 1) "$", "", pending)
        printf "%s", render(pending)
      }
    }
  '
}
# read 的命令替换会使 stdout 成为管道，按输入与提示所在 stderr 判断终端。
jobs_prompt_render() {
  local jobs_prompt_color=0
  if [ -t 0 ] && [ -t 2 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  printf "%s" "$1" | jobs_prompt_format "$jobs_prompt_color" 0 1
}
# 仅放在显示链末端；tee 在此函数之前接收纯文本，不把 ANSI 写入日志。
jobs_prompt_stream() {
  local jobs_prompt_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  jobs_prompt_format "$jobs_prompt_color" 1
}
# 显示管道保留原末尾换行；只删除本轮追加的最后一个结束标记。
jobs_prompt_filter() {
  local jobs_prompt_color=0 jobs_prompt_question=0
  case "${1:-0}" in 1|2|--question) jobs_prompt_question=1 ;; esac
  if [ "${1:-0}" != 2 ] && [ -t 1 ] && jobs_prompt_color_ready; then jobs_prompt_color=1; fi
  { /bin/cat; printf '\001'; } | jobs_prompt_format "$jobs_prompt_color" 2 "$jobs_prompt_question"
}
# 仅包装原 printf/echo/print 展示，原参数、尾换行与显示命令退出码保持不变。
jobs_prompt_output() {
  local jobs_prompt_status=0 jobs_prompt_stderr=0 jobs_prompt_arg="" jobs_prompt_previous="" jobs_prompt_question=0
  if [ "${1:-}" = --question ]; then
    jobs_prompt_question=1
    if [ ! -t 0 ]; then jobs_prompt_question=2; fi
    shift
  fi
  if [ "${1:-}" = print ]; then
    for jobs_prompt_arg in "$@"; do
      case "$jobs_prompt_arg" in -?*u2*|-u2) jobs_prompt_stderr=1 ;; esac
      if [ "$jobs_prompt_previous" = -u ] && [ "$jobs_prompt_arg" = 2 ]; then jobs_prompt_stderr=1; fi
      jobs_prompt_previous="$jobs_prompt_arg"
      [ "$jobs_prompt_arg" != -- ] || break
    done
  fi
  if [ -n "${ZSH_VERSION:-}" ]; then
    if [ "$jobs_prompt_stderr" = 1 ]; then
      "$@" 2>&1 | jobs_prompt_filter "$jobs_prompt_question" >&2
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    else
      "$@" | jobs_prompt_filter "$jobs_prompt_question"
      jobs_prompt_status=$(( ${pipestatus[1]} != 0 ? ${pipestatus[1]} : ${pipestatus[2]} ))
    fi
  elif [ -n "${BASH_VERSION:-}" ]; then
    "$@" | jobs_prompt_filter "$jobs_prompt_question"
    jobs_prompt_status=$(( ${PIPESTATUS[0]} != 0 ? ${PIPESTATUS[0]} : ${PIPESTATUS[1]} ))
  else
    "$@" | jobs_prompt_filter "$jobs_prompt_question"
    jobs_prompt_status=$?
  fi
  return "$jobs_prompt_status"
}
# 仅替换日志 primitive 的 tee：磁盘同步追加纯文，终端保留非选项原色。
jobs_prompt_tee() {
  local jobs_prompt_log="$1" jobs_prompt_line="" jobs_prompt_newline=0
  while :; do
    jobs_prompt_line=""
    if IFS= read -r jobs_prompt_line; then jobs_prompt_newline=1; else jobs_prompt_newline=0; [ -n "$jobs_prompt_line" ] || break; fi
    if [ "$jobs_prompt_newline" = 1 ]; then
      { printf '%s\n' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
      printf '%s\n' "$jobs_prompt_line" | jobs_prompt_filter || return $?
    else
      { printf '%s' "$jobs_prompt_line"; printf '\001'; } | jobs_prompt_format 0 2 >> "$jobs_prompt_log" || return $?
      printf '%s' "$jobs_prompt_line" | jobs_prompt_filter || return $?
    fi
  done
}
# JOBS_INPUT_CHOICE_STYLE_END

jobs_intro_style() {
  local intro_color=0
  if [ -t 1 ] && [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
     [ -z "${NO_COLOR+x}" ] && [ "${PLAIN_OUTPUT:-0}" != 1 ] &&
     [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]; then
    intro_color=1
  fi
  /usr/bin/awk -v color="$intro_color" -v role="${1:-body}" '
    BEGIN { esc = sprintf("%c", 27) }
    {
      gsub(esc "\\[[0-9;]*m", "")
      gsub(/\\(033|e|x1[bB])\[[0-9;]*m/, "")
      if (!color || $0 ~ /^[[:space:]]*$/) { print; next }
      numbered = ($0 ~ /^[[:space:]➤ℹ🔹✔⚠]*([0-9]+[、.)）]|[0-9]+️⃣|[-•])/)
      heading = ($0 ~ /^[[:space:]]*#{1,6}[[:space:]]/ || $0 ~ /[：:][[:space:]]*$/ || $0 ~ /^[[:space:]]*[=━─-]{3}/)
      title = (!numbered && (role == "title" || heading))
      if (role == "auto" && !seen && !numbered) title = 1
      if ($0 !~ /^[[:space:]]*[=━─-]+[[:space:]]*$/) seen = 1
      printf "%s%s%s\n", esc (title ? "[1;31m" : "[0;34m"), $0, esc "[0m"
    }
  ' | jobs_prompt_filter
}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-${(%):-%x}}")" && pwd)"
SCRIPT_PATH="${SCRIPT_DIR}/$(basename -- "$0")"
SCRIPT_BASENAME=$(basename "$0" | sed 's/\.[^.]*$//')
LOG_FILE="/tmp/${SCRIPT_BASENAME}.log"

# ---------- 彩色日志 ----------
log()            { echo -e "$1" | jobs_prompt_tee "$LOG_FILE"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
color_echo()     { log "\033[1;32m$1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
info_echo()      { log "\033[1;34mℹ $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
success_echo()   { log "\033[1;32m✔ $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
warn_echo()      { log "\033[1;33m⚠ $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
warm_echo()      { log "\033[1;33m$1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
note_echo()      { log "\033[1;35m➤ $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
error_echo()     { log "\033[1;31m✖ $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
err_echo()       { log "\033[1;31m$1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
debug_echo()     { log "\033[1;35m🐞 $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
highlight_echo() { log "\033[1;36m🔹 $1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
gray_echo()      { log "\033[0;90m$1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
bold_echo()      { log "\033[1m$1\033[0m"; }
# 按当前输出级别记录终端信息，并同步写入脚本日志。
underline_echo() { log "\033[4m$1\033[0m"; }

# >>> Jobs Homebrew install choice >>>
jobs_brew_note() {
  jobs_prompt_output print -u2 -r -- "ℹ $*"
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
  jobs_prompt_output print -u2 -r -- "2、其它输入或直接回车：选择用户目录 ${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}，不使用 sudo；有管理员权限也可选此路径。"
  print -u2 -r -- "本步骤只选择路径，不收集或验证密码；选定路径失败就停止，不自动切换。按 Ctrl+C 取消整个任务。"
  print -u2 -n -r -- "$(jobs_prompt_render "➤ 安装路径选择：")"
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
        jobs_prompt_tee "$history" | jobs_prompt_tee "${LOG_FILE:-/dev/null}" | jobs_prompt_tee "$attempt_log" >&2
      acquisition_statuses=("${pipestatus[@]}")
      (( acquisition_statuses[2] == 0 && acquisition_statuses[3] == 0 && acquisition_statuses[4] == 0 )) || exit 74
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
# 只准备当前操作所需的包。每次尝试前后复检，遇到网络故障或同包安装锁时再试。
jobs_brew_install_required_package() (
  local brew_bin="$1" package_kind="$2" package="$3" probe="$4"
  local action result delay=1 attempt_log
  local -a results
  attempt_log="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/jobs-brew-package.XXXXXXXX")" || return 1
  trap '/bin/rm -f -- "$attempt_log"' EXIT
  trap 'exit 130' INT
  trap 'exit 129' HUP
  trap 'exit 143' TERM
  export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1

  while ! "$probe" "$package" >/dev/null; do
    action=install
    if "$brew_bin" list "$package_kind" "$package" >/dev/null 2>&1; then
      action=reinstall
    fi
    jobs_brew_note "正在执行 brew $action $package_kind $package。"
    LC_ALL=C jobs_brew_via_route "$brew_bin" "$action" "$package_kind" "$package" 2>&1 | /usr/bin/tee "$attempt_log" >&2
    results=("${pipestatus[@]}")
    result="${results[1]}"
    (( results[2] == 0 )) || return "${results[2]}"
    case "$result" in
      129|130|131|137|143) return "$result" ;;
    esac
    rehash
    "$probe" "$package" >/dev/null && return 0
    if (( result == 0 )); then
      jobs_brew_note "$package 安装后仍未通过可用性复检。"
      return 1
    fi
    if /usr/bin/grep -Eqi 'Permission denied|Operation not permitted|No space left|Read-only file system|Authentication failed|checksum mismatch|certificate verify failed|HTTP(/[0-9.]+)? (401|403|404)|returned error: (401|403|404)' "$attempt_log"; then
      return "$result"
    fi
    /usr/bin/grep -Eqi 'curl: \((5|6|7|18|28|35|52|55|56)\)|Could not resolve host|Connection timed out|Operation timed out|Connection reset by peer|is already locked|has already locked' "$attempt_log" || return "$result"
    jobs_brew_note "$package 获取暂未完成，${delay} 秒后复检并重试。按 Ctrl+C 取消。"
    /bin/sleep "$delay" || return $?
    (( delay >= 30 )) || delay=$(( delay * 2 ))
    (( delay <= 30 )) || delay=30
  done
)


# ---------- 参数状态 ----------
typeset -ga JOBS_DOWNLOAD_FORWARD_ARGS=()
typeset -g JOBS_DOWNLOAD_BACKEND_EFFECTIVE=""
typeset -g JOBS_DOWNLOAD_SOURCE_URL=""
typeset -g JOBS_DOWNLOAD_SHOW_HELP="0"
typeset -g JOBS_DOWNLOAD_COBALT_API_EFFECTIVE=""
typeset -g JOBS_DOWNLOAD_COBALT_KEY_EFFECTIVE=""
typeset -g JOBS_DOWNLOAD_COBALT_MODE_EFFECTIVE=""
typeset -g JOBS_DOWNLOAD_COBALT_QUALITY_EFFECTIVE=""
typeset -g JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT_EFFECTIVE=""
typeset -g JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING_EFFECTIVE=""

# 打印脚本内置自述，并等待终端用户确认后再继续。
show_script_intro_and_wait() {
  if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != "dumb" ]]; then
    clear 2>/dev/null || true
  fi
  print -r -- "============================== 脚本内置自述 ==============================" | jobs_intro_style title
  print -r -- "脚本名称：【MacOS】download.command" | jobs_intro_style title
  print -r -- "核心用途：输入网页或媒体地址，单个视频直接保存，多个视频归入同一文件夹。" | jobs_intro_style body
  print -r -- "连续下载：每轮结束后直接粘贴下一个网址，沿用首次选项。网址为空或无效时重新询问，按 Ctrl+C 退出。" | jobs_intro_style body
  print -r -- "网页识别：优先只读复用已授权的同网址标签页。--current-tab 只用原页，--no-browser-scan 关闭扫描。" | jobs_intro_style body
  print -r -- "网页视频：HLS 默认由 FFmpeg 封装成 MP4。同页有可用视频流时，跳过疑似播放器测试用的微型无声片段。" | jobs_intro_style body
  print -r -- "登录状态：原标签页不刷新、不另开登录窗口。Chrome 可在 chrome://inspect/#remote-debugging 授权连接。" | jobs_intro_style body
  print -r -- "其他网页：自动模式可用临时浏览器静音扫描。yt-dlp 默认可读日常浏览器 Cookie，--no-cookies-from-browser 禁止导入。" | jobs_intro_style body
  print -r -- "运行策略：download URL 保持原 yt-dlp 体验；download --cobalt URL 可强制 cobalt。" | jobs_intro_style body
  print -r -- "依赖准备：使用 yt-dlp 路线时复用健康 CLI，缺失或损坏时通过 Homebrew 补齐；cobalt 路线使用系统 curl。" | jobs_intro_style body
  print -r -- "影响范围：会在当前目录写入下载文件，并访问目标站点或配置的 API。" | jobs_intro_style body
  print -r -- 'yt-dlp 路线按需补齐必要工具，复检成功后再下载。' | jobs_intro_style body
  print -r -- "cobalt API：默认不调用公开托管 API；请通过 JOBS_DOWNLOAD_COBALT_API 指向自建实例。" | jobs_intro_style body
  print -r -- "日志文件：${LOG_FILE}" | jobs_intro_style body
  print -r -- "取消方式：确认前按 Ctrl+C 终止，不会继续执行下载业务。" | jobs_intro_style body
  print -r -- "停止下载：下载中按 Ctrl+C。本轮未完成的文件会自动删除，已完成的文件会保留。" | jobs_intro_style body
  print -r -- "==========================================================================" | jobs_intro_style title
  echo "" | jobs_intro_style body
  if [[ ! -t 0 ]]; then
    print -u2 -r -- "当前没有可交互输入，请在终端中重新运行。"
    exit 1
  fi
  jobs_list_intro_read -r "?$(jobs_prompt_render "👉 已了解脚本用途与影响，按回车继续；按 Ctrl+C 取消：")" _ || exit 1
}
# 输出 download 命令用法，说明 yt-dlp 与 cobalt 两种后端。
jobs_download_print_usage() {
  cat <<'EOFUSAGE' | jobs_prompt_filter
usage:
  download <url> [yt-dlp 参数...]
  download --current-tab <url>         只读复用已授权、完整网址唯一匹配的标签页，兼容 --browser-login
  download --new-browser-login <url>   明确选择独立登录窗口，最多等待 180 秒
  download --no-browser-scan <url>     仅使用网页源码和 yt-dlp 原生解析
  download --backend auto <url>
  download --backend yt-dlp <url> [yt-dlp 参数...]
  download --backend cobalt <url>
  download --cobalt <url>

可直接输入网页 URL。单视频直接保存，多视频按页放进一个文件夹，-P 可指定保存根目录。
交互下载单个网址时，每轮结束直接粘贴下一条 URL 并回车，沿用首次选项。首次和后续输入为空或无效时都会重新询问。
自定义 -o 模板按原样执行。动态页面需 Chrome、Edge 或 Chromium，可用 JOBS_DOWNLOAD_BROWSER 指定可执行文件。
下载中按 Ctrl+C 停止。本轮未完成的文件会自动删除，已完成的文件会保留。

backend:
  auto      默认模式；先跑 yt-dlp，失败后在已配置 cobalt API 时自动兜底
  yt-dlp    只使用 yt-dlp，并自动带上默认浏览器 cookies
  cobalt    只使用 cobalt API；需要配置 JOBS_DOWNLOAD_COBALT_API

cobalt env:
  JOBS_DOWNLOAD_COBALT_API="https://your-cobalt-api.example/"
  JOBS_DOWNLOAD_COBALT_KEY="可选 Api-Key"
  JOBS_DOWNLOAD_COBALT_AUTHORIZATION="可选完整 Authorization 值"

cobalt options:
  --cobalt-api <url>                 临时指定 cobalt API
  --cobalt-key <key>                 临时指定 cobalt Api-Key
  --audio                            cobalt 下载音频
  --mute                             cobalt 下载静音视频
  --cobalt-quality <max|1080|720|...>       cobalt 视频质量，默认 max
  --cobalt-audio-format <best|mp3|opus|...> cobalt 音频格式，默认 best
EOFUSAGE
}
# 检测 macOS 默认浏览器，并转换为 yt-dlp 支持的 cookies 名称。
jobs_detect_default_browser_for_ytdlp() {
  emulate -L zsh

  local bundle_id
  bundle_id="$(osascript 2>/dev/null <<'EOF'
try
  id of application (path to default application for URL "https://www.youtube.com")
on error
  return ""
end try
EOF
)"

  case "$bundle_id" in
    com.google.Chrome|com.google.Chrome.canary)
      echo "chrome"
      ;;
    com.microsoft.edgemac)
      echo "edge"
      ;;
    org.mozilla.firefox)
      echo "firefox"
      ;;
    com.apple.Safari)
      echo "safari"
      ;;
    *)
      echo ""
      ;;
  esac
}
# 解析 download 自身参数，并保留 yt-dlp 原生命令参数。
jobs_download_parse_args() {
  emulate -L zsh

  JOBS_DOWNLOAD_FORWARD_ARGS=()
  JOBS_DOWNLOAD_SCAN="${JOBS_DOWNLOAD_SCAN:-auto}"
  JOBS_DOWNLOAD_BACKEND_EFFECTIVE="${JOBS_DOWNLOAD_BACKEND:-auto}"
  JOBS_DOWNLOAD_SOURCE_URL=""
  JOBS_DOWNLOAD_SHOW_HELP="0"
  JOBS_DOWNLOAD_COBALT_API_EFFECTIVE="${JOBS_DOWNLOAD_COBALT_API:-}"
  JOBS_DOWNLOAD_COBALT_KEY_EFFECTIVE="${JOBS_DOWNLOAD_COBALT_KEY:-}"
  JOBS_DOWNLOAD_COBALT_MODE_EFFECTIVE="${JOBS_DOWNLOAD_COBALT_MODE:-auto}"
  JOBS_DOWNLOAD_COBALT_QUALITY_EFFECTIVE="${JOBS_DOWNLOAD_COBALT_QUALITY:-max}"
  JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT_EFFECTIVE="${JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT:-best}"
  JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING_EFFECTIVE="${JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING:-disabled}"

  local arg
  while (( $# > 0 )); do
    arg="$1"
    case "$arg" in
      --no-browser-scan)
        JOBS_DOWNLOAD_SCAN=off
        shift
        ;;
      --current-tab|--browser-login)
        JOBS_DOWNLOAD_SCAN=tab
        shift
        ;;
      --new-browser-login)
        JOBS_DOWNLOAD_SCAN=fresh
        shift
        ;;
      -h|--help)
        JOBS_DOWNLOAD_SHOW_HELP="1"
        shift
        ;;
      --backend|--download-backend)
        shift
        if (( $# == 0 )); then
          error_echo "download: --backend 需要跟 auto / yt-dlp / cobalt"
          return 2
        fi
        JOBS_DOWNLOAD_BACKEND_EFFECTIVE="$1"
        shift
        ;;
      --backend=*|--download-backend=*)
        JOBS_DOWNLOAD_BACKEND_EFFECTIVE="${arg#*=}"
        shift
        ;;
      --yt-dlp)
        JOBS_DOWNLOAD_BACKEND_EFFECTIVE="yt-dlp"
        shift
        ;;
      --cobalt)
        JOBS_DOWNLOAD_BACKEND_EFFECTIVE="cobalt"
        shift
        ;;
      --cobalt-api)
        shift
        if (( $# == 0 )); then
          error_echo "download: --cobalt-api 需要跟 API 地址"
          return 2
        fi
        JOBS_DOWNLOAD_COBALT_API_EFFECTIVE="$1"
        shift
        ;;
      --cobalt-api=*)
        JOBS_DOWNLOAD_COBALT_API_EFFECTIVE="${arg#*=}"
        shift
        ;;
      --cobalt-key)
        shift
        if (( $# == 0 )); then
          error_echo "download: --cobalt-key 需要跟 Api-Key"
          return 2
        fi
        JOBS_DOWNLOAD_COBALT_KEY_EFFECTIVE="$1"
        shift
        ;;
      --cobalt-key=*)
        JOBS_DOWNLOAD_COBALT_KEY_EFFECTIVE="${arg#*=}"
        shift
        ;;
      --audio)
        JOBS_DOWNLOAD_COBALT_MODE_EFFECTIVE="audio"
        shift
        ;;
      --mute)
        JOBS_DOWNLOAD_COBALT_MODE_EFFECTIVE="mute"
        shift
        ;;
      --cobalt-quality|--cobalt-video-quality)
        shift
        if (( $# == 0 )); then
          error_echo "download: --cobalt-quality 需要跟质量值，例如 max / 1080 / 720"
          return 2
        fi
        JOBS_DOWNLOAD_COBALT_QUALITY_EFFECTIVE="$1"
        shift
        ;;
      --cobalt-quality=*|--cobalt-video-quality=*)
        JOBS_DOWNLOAD_COBALT_QUALITY_EFFECTIVE="${arg#*=}"
        shift
        ;;
      --cobalt-audio-format)
        shift
        if (( $# == 0 )); then
          error_echo "download: --cobalt-audio-format 需要跟格式值，例如 best / mp3 / opus"
          return 2
        fi
        JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT_EFFECTIVE="$1"
        shift
        ;;
      --cobalt-audio-format=*)
        JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT_EFFECTIVE="${arg#*=}"
        shift
        ;;
      --cobalt-local-processing)
        shift
        if (( $# == 0 )); then
          error_echo "download: --cobalt-local-processing 需要跟 disabled / preferred / forced"
          return 2
        fi
        JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING_EFFECTIVE="$1"
        shift
        ;;
      --cobalt-local-processing=*)
        JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING_EFFECTIVE="${arg#*=}"
        shift
        ;;
      --)
        shift
        while (( $# > 0 )); do
          JOBS_DOWNLOAD_FORWARD_ARGS+=("$1")
          shift
        done
        ;;
      *)
        JOBS_DOWNLOAD_FORWARD_ARGS+=("$arg")
        shift
        ;;
    esac
  done

  jobs_download_pick_source_url
  jobs_download_normalize_backend || return $?
  [[ "$JOBS_DOWNLOAD_SCAN" == login ]] && JOBS_DOWNLOAD_SCAN=tab
  if [[ "$JOBS_DOWNLOAD_SCAN" != (auto|off|tab|fresh) ]]; then
    error_echo 'download: JOBS_DOWNLOAD_SCAN 仅支持 auto、off、tab、fresh，兼容 login。'
    return 2
  fi
  if [[ "$JOBS_DOWNLOAD_SCAN" == (tab|fresh) && "$JOBS_DOWNLOAD_BACKEND_EFFECTIVE" == cobalt ]]; then
    error_echo 'download: 复用标签页或独立登录需要 yt-dlp，不能与 --cobalt 一起使用。'
    return 2
  fi
  return 0
}
# 只把唯一明确的 HTTP(S) 地址交给 cobalt，避免混入 Referer 等参数值。
jobs_download_pick_source_url() {
  emulate -L zsh

  local item
  for item in "${JOBS_DOWNLOAD_FORWARD_ARGS[@]}"; do
    case "$item" in
      http://*|https://*)
        if [[ -n "$JOBS_DOWNLOAD_SOURCE_URL" ]]; then
          JOBS_DOWNLOAD_SOURCE_URL=""
          return 0
        fi
        JOBS_DOWNLOAD_SOURCE_URL="$item"
        ;;
    esac
  done
  return 0
}
# 归一化后端名称，避免用户输入大小写或别名导致分支走偏。
jobs_download_normalize_backend() {
  emulate -L zsh

  JOBS_DOWNLOAD_BACKEND_EFFECTIVE="$(print -r -- "$JOBS_DOWNLOAD_BACKEND_EFFECTIVE" | tr '[:upper:]' '[:lower:]')"
  case "$JOBS_DOWNLOAD_BACKEND_EFFECTIVE" in
    auto|yt-dlp|ytdlp|cobalt)
      [[ "$JOBS_DOWNLOAD_BACKEND_EFFECTIVE" == "ytdlp" ]] && JOBS_DOWNLOAD_BACKEND_EFFECTIVE="yt-dlp"
      return 0
      ;;
    *)
      error_echo "download: 未支持的后端：${JOBS_DOWNLOAD_BACKEND_EFFECTIVE}"
      warn_echo "可用后端：auto / yt-dlp / cobalt"
      return 2
      ;;
  esac
}
# 判断当前是否已经配置可调用的 cobalt API。
jobs_download_has_cobalt_api() {
  emulate -L zsh

  [[ -n "${JOBS_DOWNLOAD_COBALT_API_EFFECTIVE:-}" ]] && return 0
  [[ "${JOBS_DOWNLOAD_ALLOW_PUBLIC_COBALT:-}" == "1" ]] && return 0
  return 1
}
# 输出本次 cobalt API 地址，并补齐结尾斜杠。
jobs_download_cobalt_api_url() {
  emulate -L zsh

  local api="${JOBS_DOWNLOAD_COBALT_API_EFFECTIVE:-}"
  if [[ -z "$api" && "${JOBS_DOWNLOAD_ALLOW_PUBLIC_COBALT:-}" == "1" ]]; then
    api="https://api.cobalt.tools/"
    warn_echo "已按 JOBS_DOWNLOAD_ALLOW_PUBLIC_COBALT=1 使用公开 cobalt API；官方不建议把公开实例作为项目默认后端。" >&2
  fi
  [[ -z "$api" ]] && return 1
  [[ "$api" != */ ]] && api="${api}/"
  print -r -- "$api"
}
# 按 cobalt 配置生成 Authorization 头内容。
jobs_download_cobalt_auth_header() {
  emulate -L zsh

  if [[ -n "${JOBS_DOWNLOAD_COBALT_AUTHORIZATION:-}" ]]; then
    print -r -- "$JOBS_DOWNLOAD_COBALT_AUTHORIZATION"
    return 0
  fi
  if [[ -n "${JOBS_DOWNLOAD_COBALT_KEY_EFFECTIVE:-}" ]]; then
    print -r -- "Api-Key ${JOBS_DOWNLOAD_COBALT_KEY_EFFECTIVE}"
    return 0
  fi
  return 1
}
# 对 JSON 字符串做最小必要转义，避免 URL 中特殊字符破坏请求体。
jobs_download_json_escape() {
  emulate -L zsh

  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//$'\r'/\\r}"
  value="${value//$'\n'/\\n}"
  value="${value//$'\t'/\\t}"
  print -r -- "\"${value}\""
}
# 生成 cobalt API 请求体，默认取最高视频质量并禁用本地处理分支。
jobs_download_make_cobalt_payload() {
  emulate -L zsh

  local url_json mode_json quality_json audio_format_json local_processing_json
  url_json="$(jobs_download_json_escape "$JOBS_DOWNLOAD_SOURCE_URL")"
  mode_json="$(jobs_download_json_escape "$JOBS_DOWNLOAD_COBALT_MODE_EFFECTIVE")"
  quality_json="$(jobs_download_json_escape "$JOBS_DOWNLOAD_COBALT_QUALITY_EFFECTIVE")"
  audio_format_json="$(jobs_download_json_escape "$JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT_EFFECTIVE")"
  local_processing_json="$(jobs_download_json_escape "$JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING_EFFECTIVE")"
  print -r -- "{\"url\":${url_json},\"downloadMode\":${mode_json},\"videoQuality\":${quality_json},\"audioFormat\":${audio_format_json},\"filenameStyle\":\"pretty\",\"localProcessing\":${local_processing_json}}"
}
# 从 cobalt JSON 响应文件里读取指定 key path。
jobs_download_json_get() {
  emulate -L zsh

  local json_file="$1"
  local key_path="$2"
  plutil -extract "$key_path" raw -o - "$json_file" 2>/dev/null
}
# 清理下载文件名，避免 API 返回值携带路径分隔符。
jobs_download_sanitize_filename() {
  emulate -L zsh

  local filename="$1"
  filename="${filename//$'\r'/ }"
  filename="${filename//$'\n'/ }"
  filename="${filename//\//_}"
  filename="${filename//:/_}"
  filename="${filename## }"
  filename="${filename%% }"
  [[ -z "$filename" ]] && return 1
  print -r -- "$filename"
}
# 生成不覆盖已有文件的目标路径。
jobs_download_unique_path() {
  emulate -L zsh

  local target_path="$1"
  [[ ! -e "$target_path" && ! -L "$target_path" ]] && print -r -- "$target_path" && return 0

  local stem ext index candidate
  if [[ "${target_path:t}" == *.* ]]; then
    stem="${target_path%.*}"
    ext=".${target_path##*.}"
  else
    stem="$target_path"
    ext=""
  fi
  index=1
  while true; do
    candidate="${stem} (${index})${ext}"
    [[ ! -e "$candidate" && ! -L "$candidate" ]] && print -r -- "$candidate" && return 0
    index=$((index + 1))
  done
}
# 从 URL 或 cobalt picker 类型推断文件扩展名。
jobs_download_extension_from_url() {
  emulate -L zsh

  local url="$1"
  local media_type="$2"
  local clean_url filename ext
  clean_url="${url%%#*}"
  clean_url="${clean_url%%\?*}"
  filename="${clean_url:t}"
  if [[ "$filename" == *.* ]]; then
    ext="${filename##*.}"
    if [[ -n "$ext" && "$ext" != "$filename" && ${#ext} -le 6 ]]; then
      print -r -- ".${ext}"
      return 0
    fi
  fi
  case "$media_type" in
    photo)
      print -r -- ".jpg"
      ;;
    gif)
      print -r -- ".gif"
      ;;
    video)
      print -r -- ".mp4"
      ;;
    *)
      print -r -- ".bin"
      ;;
  esac
}
# 为不支持硬链接的卷独占目标名，再把已下载媒体移到本卷目标路径。
jobs_download_move_without_link() (
  emulate -L zsh

  local staged_file="$1" target_path="$2" target_identity="" target_fd
  zmodload zsh/system || return 1
  trap '
    if [[ -n "$target_identity" && ! -L "$target_path" && "$(stat -f "%d:%i" "$target_path" 2>/dev/null)" == "$target_identity" ]]; then
      command rm -f -- "$target_path"
    fi
  ' EXIT
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  sysopen -o creat,excl,nofollow -w -u target_fd -- "$target_path" 2>/dev/null || return 1
  target_identity="$(stat -f '%d:%i' "$target_path")" || return 1
  exec {target_fd}>&-
  command mv -fh -- "$staged_file" "$target_path"
)
# 下载到本轮私有目录，传输成功后再发布 cobalt 媒体文件。
jobs_download_fetch_url() {
  emulate -L zsh

  local url="$1"
  local filename="${2:-}"
  local safe_filename item_dir staged_file target_path
  local -a files

  item_dir="$(mktemp -d "$cobalt_stage/media.XXXXXXXX")" || return 1

  if [[ -n "$filename" ]]; then
    safe_filename="$(jobs_download_sanitize_filename "$filename")" || safe_filename=""
  fi
  if [[ -n "$safe_filename" ]]; then
    info_echo "cobalt: 正在下载 ${safe_filename}"
    /usr/bin/curl -fL --retry 2 --connect-timeout 15 -o "$item_dir/media" -- "$url" || return $?
    staged_file="$item_dir/media"
  else
    info_echo "cobalt: 下载远端文件名"
    /usr/bin/curl -fL --retry 2 --connect-timeout 15 --output-dir "$item_dir" -OJ -- "$url" || return $?
    files=( "$item_dir"/*(DN.) )
    if (( ${#files} != 1 )); then
      error_echo "cobalt: 无法确定下载完成的文件"
      return 1
    fi
    staged_file="${files[1]}"
    safe_filename="${staged_file:t}"
  fi

  while true; do
    target_path="$(jobs_download_unique_path "${cobalt_output:-$PWD}/$safe_filename")"
    if /bin/link "$staged_file" "$target_path" 2>/dev/null ||
       jobs_download_move_without_link "$staged_file" "$target_path"; then
      success_echo "cobalt: 已保存 ${target_path}"
      return 0
    fi
    [[ -e "$target_path" || -L "$target_path" ]] || return 1
  done
}
# 处理 cobalt redirect / tunnel 响应。
jobs_download_handle_cobalt_single() {
  emulate -L zsh

  local response_file="$1"
  local url filename
  url="$(jobs_download_json_get "$response_file" "url" || true)"
  filename="$(jobs_download_json_get "$response_file" "filename" || true)"
  if [[ -z "$url" ]]; then
    error_echo "cobalt: 响应缺少下载 URL"
    return 1
  fi
  jobs_download_fetch_url "$url" "$filename"
}
# 处理 cobalt picker 响应，默认把多图、多视频和可选音频全部下载下来。
jobs_download_handle_cobalt_picker() {
  emulate -L zsh

  local response_file="$1"
  local index=0 failed=0 total=0 transfer_status
  local item_url item_type ext filename audio_url audio_filename
  local cobalt_output="$PWD"
  if [[ -n "$(jobs_download_json_get "$response_file" picker.1.url || true)" ||
        ( -n "$(jobs_download_json_get "$response_file" picker.0.url || true)" &&
          -n "$(jobs_download_json_get "$response_file" audio || true)" ) ]]; then
    cobalt_output="$(mktemp -d "$PWD/cobalt-picker.XXXXXXXX")" || return 1
    info_echo "cobalt: 多项保存到 $cobalt_output"
  fi

  while item_url="$(jobs_download_json_get "$response_file" "picker.${index}.url" || true)"; [[ -n "$item_url" ]]; do
    item_type="$(jobs_download_json_get "$response_file" "picker.${index}.type" || true)"
    [[ -z "$item_type" ]] && item_type="item"
    ext="$(jobs_download_extension_from_url "$item_url" "$item_type")"
    filename="$(printf 'cobalt-picker-%02d%s' "$((index + 1))" "$ext")"
    transfer_status=0
    jobs_download_fetch_url "$item_url" "$filename" || transfer_status=$?
    case "$transfer_status" in
      0) ;;
      129|130|143) return "$transfer_status" ;;
      *) failed=1 ;;
    esac
    total=$((total + 1))
    index=$((index + 1))
  done

  audio_url="$(jobs_download_json_get "$response_file" "audio" || true)"
  if [[ -n "$audio_url" ]]; then
    audio_filename="$(jobs_download_json_get "$response_file" "audioFilename" || true)"
    [[ -z "$audio_filename" ]] && audio_filename="cobalt-picker-audio$(jobs_download_extension_from_url "$audio_url" "audio")"
    transfer_status=0
    jobs_download_fetch_url "$audio_url" "$audio_filename" || transfer_status=$?
    case "$transfer_status" in
      0) ;;
      129|130|143) return "$transfer_status" ;;
      *) failed=1 ;;
    esac
    total=$((total + 1))
  fi

  if (( total == 0 )); then
    error_echo "cobalt: picker 响应没有可下载项目"
    return 1
  fi
  return $failed
}
# 解释 cobalt API 响应状态，并分派到对应下载流程。
jobs_download_handle_cobalt_response() {
  emulate -L zsh

  local response_file="$1"
  local response_status error_code service
  response_status="$(jobs_download_json_get "$response_file" "status" || true)"
  case "$response_status" in
    redirect|tunnel)
      jobs_download_handle_cobalt_single "$response_file"
      ;;
    picker)
      jobs_download_handle_cobalt_picker "$response_file"
      ;;
    local-processing)
      service="$(jobs_download_json_get "$response_file" "service" || true)"
      error_echo "cobalt: 当前实例要求本地处理 local-processing，download 暂不在这里接管 ffmpeg 合并。"
      warn_echo "建议改用 yt-dlp，或把 cobalt 实例的 localProcessing 保持为 disabled。服务：${service:-unknown}"
      return 3
      ;;
    error)
      error_code="$(jobs_download_json_get "$response_file" "error.code" || true)"
      service="$(jobs_download_json_get "$response_file" "error.context.service" || true)"
      error_echo "cobalt: API 返回错误：${error_code:-unknown}"
      [[ -n "$service" ]] && warn_echo "cobalt: 关联服务：${service}"
      return 1
      ;;
    *)
      error_echo "cobalt: 未识别响应状态：${response_status:-empty}"
      return 1
      ;;
  esac
}
# 让 yt-dlp 按原参数解析最终路径，媒体和合并文件始终在目标卷内暂存。
jobs_download_prepare_ytdlp_plugin() {
  local plugin_dir="$download_work/plugins/jobs-download/yt_dlp_plugins/postprocessor"
  command mkdir -p -- "$plugin_dir" || return 1
  command cat > "$plugin_dir/jobs_download_staging.py" <<'EOFPLUGIN' || return 1
import atexit
import hashlib
import os
import re
import shutil
import signal
import tempfile
from pathlib import Path

from yt_dlp.postprocessor.common import PostProcessor
from yt_dlp.postprocessor.ffmpeg import FFmpegPostProcessor
from yt_dlp.utils import DEFAULT_OUTTMPL, ExtractorError, sanitize_filename


class JobsDownloadStagingPP(PostProcessor):
    def __init__(self, downloader):
        super().__init__(downloader)
        self.output_path = downloader.get_output_path
        self.stages = {}
        self.work = Path(os.environ['JOBS_DOWNLOAD_WORK'])
        self.filename = downloader._prepare_filename
        downloader._prepare_filename = self.group_filename
        self.groups = {}
        for method in ('to_screen', 'to_stderr'):
            setattr(downloader, method, self.redacted(getattr(downloader, method)))
        self.registry = self.work / 'stages'
        downloader.get_output_path = self.staged_output_path
        signal.signal(signal.SIGINT, self.interrupt)

    @staticmethod
    def redacted(write):
        def display(message, *args, **kwargs):
            message = re.sub(r'(https?://)[^/\s]+@', r'\1', message)
            return write(re.sub(r'(https?://[^\s?#]+)[?#]\S+', r'\1', message), *args, **kwargs)
        return display

    def group_filename(self, info, *, outtmpl=None, tmpl_type=None):
        name = self.filename(info, outtmpl=outtmpl, tmpl_type=tmpl_type)
        if not name or name == '-' or outtmpl is not None or not info.get('playlist_index'):
            return name
        count = info.get('n_entries') or info.get('playlist_count')
        if count == 1:
            return name
        if not self.groups:
            (self.work / 'grouped').touch()
        # Custom templates (including absolute paths) own their complete location.
        default = DEFAULT_OUTTMPL['default']
        if self.get_param('outtmpl')['default'] not in (default, default.replace(' ', '-')):
            return name
        if tmpl_type and self.get_param('outtmpl').get(tmpl_type):
            return name
        title = info.get('playlist_title') or info.get('playlist') or 'Videos'
        source = info.get('playlist_webpage_url') or info.get('playlist_id') or title
        if source not in self.groups:
            label = sanitize_filename(str(title), restricted=self.get_param('restrictfilenames')).strip(' .') or 'Videos'
            key = hashlib.sha256(str(source).encode()).hexdigest()[:8]
            folder = f'{label[:48]} [{key}]'
            target = self.output_path(filename=folder)
            if os.path.islink(target) or (os.path.lexists(target) and not os.path.isdir(target)):
                raise OSError('媒体目录已被文件或符号链接占用')
            self.groups[source] = folder
            self.to_screen(f'同页多项保存到 {target}')
        return os.path.join(self.groups[source], f"{info['playlist_index']:03d} - {name}")

    @staticmethod
    def remove_stage(stage, identity):
        try:
            if not os.path.islink(stage) and os.path.samestat(os.stat(stage), identity):
                shutil.rmtree(stage)
        except FileNotFoundError:
            pass

    @staticmethod
    def interrupt(signum, _frame):
        # yt-dlp catches KeyboardInterrupt during live streams and saves the clip.
        raise SystemExit(128 + signum)

    def staged_output_path(self, dir_type='', filename=None):
        if dir_type != 'temp' or not filename or self.get_param('simulate'):
            return self.output_path(dir_type, filename)

        # yt-dlp normally ignores its temp path for absolute output templates.
        destination = os.path.abspath(self.output_path(filename=filename))
        directory, name = os.path.split(destination)
        if directory not in self.stages:
            os.makedirs(directory, exist_ok=True)
            temp_dir = os.path.dirname(os.path.abspath(self.output_path('temp', filename)))
            if temp_dir != directory:
                os.makedirs(temp_dir, exist_ok=True)
                if os.stat(temp_dir).st_dev != os.stat(directory).st_dev:
                    temp_dir = directory
            stage = tempfile.mkdtemp(prefix='.jobs-download.', dir=temp_dir)
            try:
                identity = os.stat(stage)
                atexit.register(self.remove_stage, stage, identity)
                record = os.fsencode(stage) + f'\0{identity.st_dev}:{identity.st_ino}\0'.encode()
                with open(self.registry, 'ab', buffering=0) as registry:
                    registry.write(record)
            except BaseException:
                os.rmdir(stage)
                raise
            self.stages[directory] = stage
        return os.path.join(self.stages[directory], name)

    def run(self, info):
        # 自定义参数可以指定另一套工具。缺少转封装能力时，在下载前停止。
        if ((info.get('protocol') or '').startswith('m3u8') and info.get('ext') in ('mp4', 'm4a')
                and not any(self.get_param(key) for key in ('simulate', 'skip_download', 'hls_use_mpegts'))
                and self.get_param('fixup') not in ('never', 'ignore', 'warn')):
            tools = FFmpegPostProcessor(self._downloader)
            if not tools.available or not tools.probe_available:
                raise ExtractorError('HLS 转封装需要 FFmpeg 和 ffprobe，请检查 --ffmpeg-location。', expected=True)
        return [], info
EOFPLUGIN
  local extractor_dir="${plugin_dir:h}/extractor"
  command mkdir -p -- "$extractor_dir" || return 1
  command cat > "$extractor_dir/jobs_web.py" <<'EOFEXTRACTOR'
"""Extend only yt-dlp's generic HTML extractor. Site extractors and direct media stay native."""
import contextlib
import hashlib
import html
import inspect
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse as urlparse
from html.parser import HTMLParser
from pathlib import Path

from yt_dlp.extractor.generic import GenericIE
from yt_dlp.networking import Request
from yt_dlp.networking.exceptions import RequestError
from yt_dlp.postprocessor.ffmpeg import FFmpegPostProcessor
from yt_dlp.utils import ExtractorError, determine_ext, mimetype2ext, unsmuggle_url

VIDEO = {'mp4', 'm4v', 'webm', 'mov', 'mkv', 'flv', 'avi', 'ogv', '3gp'}
STREAM = {'m3u8', 'mpd'}
MIME = {'application/vnd.apple.mpegurl': 'm3u8', 'application/x-mpegurl': 'm3u8',
        'application/dash+xml': 'mpd', 'audio/mpegurl': 'm3u8'}
SIGNATURE = re.compile(r'(?i)^(?:token|signature|sig|expires?|e|x-amz-.+|x-goog-.+|policy|key-pair-id)=')


def media_key(url):
    # Keep content selectors (e.g. ?id=2) intact. Only compare without expiring credentials.
    url, _ = unsmuggle_url(url, {})
    parts = urlparse.urlsplit(url)
    query = '&'.join(item for item in parts.query.split('&') if not SIGNATURE.match(item))
    return parts._replace(fragment='', query=query).geturl()


class PageMedia(HTMLParser):
    def __init__(self, url):
        super().__init__()
        self.url = self.base = url
        self.items = {}
        self.declared = set()
        self.video = None
        self.script = False
        self.dynamic = False
        self.login = False

    def add(self, value, referer=None, mime='', *, player=False, declared=False, group=None):
        if not isinstance(value, str) or not value.strip() or len(value) > 32768:
            return
        try:
            url = urlparse.urljoin(self.base, value.strip()).split('#', 1)[0]
            parts = urlparse.urlsplit(url)
            if parts.scheme not in ('http', 'https') or not parts.hostname or parts.username:
                return
            if url == self.url or re.search(r'[\x00-\x1f<>\\{}]', url):
                return
            ext = determine_ext(url, None)
            mime = mime.partition(';')[0].lower()
            if ext in ('ts', 'm4s', 'cmfv', 'cmfa', 'm4a', 'vtt') or re.search(
                    r'(?i)/(?:seg(?:ment)?|chunk|frag(?:ment)?|init)[-_\d.][^/]*\.mp4$', parts.path):
                return
            if ext not in VIDEO | STREAM:
                ext = MIME.get(mime) or (mimetype2ext(mime) if mime.startswith('video/') else None)
                if not ext and player and '.' not in parts.path.split('/')[-1]:
                    ext = 'mp4'
            if ext not in VIDEO | STREAM:
                return
            key = media_key(url)
        except ValueError:
            return
        if player or declared:
            self.declared.add(key)
        target = group if group is not None else self.items.setdefault(key, {})
        target[key] = (url, referer or self.url, ext)

    def handle_starttag(self, tag, attrs):
        data = {k: v for k, v in attrs if v}
        if tag == 'base' and 'href' in data:
            with contextlib.suppress(ValueError):
                self.base = urlparse.urljoin(self.url, data['href'])
        if tag in ('script', 'iframe') or any(attr.startswith('on') for attr in data):
            self.dynamic = True
        if tag == 'script':
            self.script = True
        if tag == 'video':
            self.video = {}
        if tag == 'video' or (tag == 'source' and self.video is not None):
            self.add(data.get('src'), mime=data.get('type', ''), player=True, group=self.video)
        elif tag == 'meta' and data.get('property', data.get('name', '')).lower() in (
                'og:video', 'og:video:url', 'og:video:secure_url', 'twitter:player:stream'):
            self.add(data.get('content'), declared=True)
        elif tag in ('a', 'embed', 'object', 'iframe', 'link'):
            self.add(data.get({'a': 'href', 'link': 'href', 'object': 'data'}.get(tag, 'src')), declared=True)
        for attr, value in data.items():
            if attr.startswith('data-'):
                if value.startswith(('{', '[')):
                    self.script_urls(value)
                else:
                    self.add(value, declared=tag in ('video', 'source'),
                             group=self.video if tag in ('video', 'source') else None)

    def handle_endtag(self, tag):
        if tag == 'video':
            if self.video:
                self.items[next(iter(self.video))] = self.video
            self.video = None
        if tag == 'script':
            self.script = False

    def handle_data(self, text):
        if self.script:
            self.script_urls(text)

    def script_urls(self, text):
        # Read quoted player configuration, including escaped JSON. Never execute it here.
        text = re.sub(r'\\(?:u00|x)(2f|3a|3f|3d|26)', lambda m: chr(int(m[1], 16)),
                      text.replace(r'\/', '/'), flags=re.I)
        for match in re.finditer(r"""["'`]([^"'`<>\s\\]{1,32768})["'`]""", text):
            value = match[1]
            if '.' in value and not re.match(r'^(?:[?#]|\.[a-z0-9]+$)', value, re.I):
                self.add(html.unescape(value))


def browser_path():
    override = os.environ.get('JOBS_DOWNLOAD_BROWSER')
    if override:
        return override if os.path.isabs(override) and os.path.isfile(override) else None
    if os.name == 'nt':
        for location in ('PROGRAMFILES', 'PROGRAMFILES(X86)', 'LOCALAPPDATA'):
            if location not in os.environ:
                continue
            for program in ('Microsoft/Edge/Application/msedge.exe', 'Google/Chrome/Application/chrome.exe',
                            'Chromium/Application/chrome.exe'):
                path = Path(os.environ[location]) / program
                if path.is_file():
                    return str(path)
    else:
        for name in ('Google Chrome', 'Microsoft Edge', 'Chromium'):
            for root in (Path('/Applications'), Path.home() / 'Applications'):
                path = root / f'{name}.app/Contents/MacOS/{name}'
                if path.is_file():
                    return str(path)
        return shutil.which('chromium') or shutil.which('google-chrome')


# Inspect the live DOM in each frame, including open shadow roots. Do not click page controls.
SNAPSHOT = r"""(() => {
  const media = [], roots = [document];
  for (const root of roots) {
    for (const node of root.querySelectorAll('*')) {
      if (node.shadowRoot) roots.push(node.shadowRoot);
      if (node.tagName === 'IFRAME') node.loading = 'eager';
      if (node.tagName !== 'VIDEO') continue;
      if (node.loading === 'lazy') node.loading = 'eager';
      media.push([node.currentSrc, node.src, ...Array.from(node.querySelectorAll('source'), s => s.src)]);
      if (node.paused && !node.ended) {
        node.muted = true;
        node.play().catch(() => {});
      }
    }
  }
  return {url: location.href, media,
    login: /登录后开始学习|学习页需要登录|sign in to (watch|continue)/i.test(document.body?.innerText || '')};
})()"""


def observe(ws, page, login):
    """Watch only this new browser's page and its frame targets, never an existing profile."""
    serial = 0
    contexts, pending, responses = set(), set(), {}
    targets, referrers = {}, {}
    started = last_match = next_poll = time.monotonic()
    deadline = started + (180 if login else 16)
    root = None
    ready = False
    scroll_step = 0

    def send(method, session=None, **params):
        nonlocal serial
        serial += 1
        msg = {'id': serial, 'method': method, 'params': params}
        if session:
            msg['sessionId'] = session
        ws.send(json.dumps(msg))
        return serial

    def watch(session):
        send('Network.enable', session)
        send('Runtime.enable', session)
        send('Target.setAutoAttach', session, autoAttach=True, waitForDebuggerOnStart=False, flatten=True)

    send('Browser.setDownloadBehavior', behavior='deny')
    listing = send('Target.getTargets')
    attach = None
    while time.monotonic() < deadline:
        now = time.monotonic()
        if now >= next_poll:
            next_poll = now + 0.6
            # Traverse one page height in auto mode for IntersectionObserver-based players.
            if root and ready and not login and scroll_step < 5:
                scroll_step += 1
                send('Runtime.evaluate', root, expression=(
                    f'window.scrollTo(0, (document.documentElement.scrollHeight - innerHeight) * {scroll_step}/5)'))
            for session, context in list(contexts):
                pending.add(send('Runtime.evaluate', session, contextId=context, expression=SNAPSHOT,
                                 returnByValue=True, timeout=1500))
            if (ready and not page.login and (responses or targets) and (login or scroll_step == 5)
                    and now - last_match > 3 and now - started > 5):
                break
            if page.login and not login and now - started > 5:
                break
        try:
            msg = json.loads(ws.recv(timeout=0.4))
        except TimeoutError:
            continue
        event, params = msg.get('method'), msg.get('params', {})
        session, mid, result = msg.get('sessionId'), msg.get('id'), msg.get('result', {})
        if mid == listing:
            target = next((t for t in result['targetInfos'] if t['type'] == 'page'), None)
            if not target:
                time.sleep(0.1)
                listing = send('Target.getTargets')
                continue
            attach = send('Target.attachToTarget', targetId=target['targetId'], flatten=True)
        elif mid is not None and mid == attach:
            root = result['sessionId']
            watch(root)
            send('Page.enable', root)
            send('Page.navigate', root, url=page.url)
        elif event == 'Target.attachedToTarget' and params['targetInfo']['type'] == 'iframe':
            watch(params['sessionId'])
        elif event == 'Page.loadEventFired' and session == root:
            ready = True
        elif event == 'Runtime.executionContextCreated':
            ctx = params['context']
            if ctx.get('auxData', {}).get('isDefault'):
                contexts.add((session, ctx['id']))
        elif event == 'Runtime.executionContextsCleared' or event == 'Target.detachedFromTarget':
            closed = params.get('sessionId', session)
            contexts = {pair for pair in contexts if pair[0] != closed}
            if event == 'Target.detachedFromTarget' and closed == root and login:
                raise SystemExit(130)
        elif event == 'Runtime.executionContextDestroyed':
            contexts.discard((session, params['executionContextId']))
        elif event == 'Network.requestWillBeSent':
            req = params['request']
            if req.get('method') == 'GET':
                referrers[session, params['requestId']] = (
                    req.get('headers', {}).get('Referer') or params.get('documentURL'))
        elif event == 'Network.responseReceived':
            response = params['response']
            ref = referrers.pop((session, params['requestId']), None)
            if not ref or not 200 <= response['status'] < 300:
                continue
            mime = response['mimeType'].lower()
            if mime.startswith(('text/html', 'application/json', 'image/')):
                continue
            if mime in MIME or (params['type'] in ('Media', 'Fetch', 'XHR', 'Other')
                                and (mime.startswith('video/') or determine_ext(response['url']) in VIDEO | STREAM)):
                before = len(responses)
                page.add(response['url'], ref, mime, group=responses)
                if len(responses) > before:
                    last_match = now
        elif mid in pending:
            pending.discard(mid)
            snap = result.get('result', {}).get('value')
            if not snap or not snap['url'].startswith(('http://', 'https://')):
                continue
            if session == root:
                page.login = snap['login']
            for values in snap['media']:
                group = {}
                for value in values:
                    page.add(value, snap['url'], player=True, group=group)
                if group:
                    key = next(iter(group))
                    if key not in targets:
                        last_match = now
                    targets[key] = group
    if login and page.login:
        raise ExtractorError('登录或播放等待超时，请重新运行。', expected=True)
    for key, group in targets.items():
        for item in group:
            if item in responses:
                group[item] = responses[item]
        page.items[key] = group
    for key, value in responses.items():
        page.items.setdefault(key, {key: value})


def render(ie, page, login):
    program = browser_path()
    if not program:
        if login:
            raise ExtractorError('请先安装 Chrome、Edge 或 Chromium，或设置 JOBS_DOWNLOAD_BROWSER。', expected=True)
        ie.report_warning('找不到 Chrome、Edge 或 Chromium，已跳过动态扫描。可设置 JOBS_DOWNLOAD_BROWSER 指向浏览器可执行文件。')
        return
    try:
        from websockets.sync.client import connect
        from websockets.exceptions import ConnectionClosed
    except ImportError:
        if login:
            raise ExtractorError('登录窗口需要包含 websockets.sync 的完整版 yt-dlp。', expected=True)
        ie.report_warning('当前 yt-dlp 缺少 websockets.sync，动态扫描需要完整版 yt-dlp。')
        return
    profile = Path(tempfile.mkdtemp(prefix='browser-', dir=os.environ['JOBS_DOWNLOAD_WORK']))
    args = [program, f'--user-data-dir={profile}', '--remote-debugging-port=0', '--no-first-run',
            '--no-default-browser-check', '--disable-background-networking', '--mute-audio', 'about:blank']
    if login:
        ie.to_screen('请在临时浏览器窗口登录并播放目标视频，最多等待 180 秒。关闭窗口或 Ctrl+C 取消。')
    else:
        args.insert(1, '--headless=new')
        if sys.platform == 'darwin':
            # The disposable public-page scanner has no need for the user's keychain.
            args.insert(1, '--use-mock-keychain')
        ie.to_screen('正在用临时浏览器检查播放器、内嵌页面和媒体请求…')
    proc = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        port_file = profile / 'DevToolsActivePort'
        for _ in range(100):
            if port_file.is_file() or proc.poll() is not None:
                break
            time.sleep(0.1)
        port, path = port_file.read_text().splitlines()[:2]
        opts = {'proxy': None} if 'proxy' in inspect.signature(connect).parameters else {}
        with connect(f'ws://127.0.0.1:{int(port)}{path}', open_timeout=4, close_timeout=1, **opts) as ws:
            try:
                observe(ws, page, login)
            except ConnectionClosed:
                if login:
                    raise SystemExit(130)
                raise
            finally:
                with contextlib.suppress(Exception):
                    ws.send(json.dumps({'id': 0, 'method': 'Browser.close'}))
    finally:
        try:
            proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            proc.terminate()
            try:
                proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()


# The user's tab is read-only. Never run the temporary browser's playback or navigation code here.
TAB_MEDIA = r"""(() => {
  const media = [], roots = [document];
  for (const root of roots) {
    for (const node of root.querySelectorAll('*')) {
      if (node.shadowRoot) roots.push(node.shadowRoot);
      if (node.tagName === 'VIDEO') {
        media.push([node.currentSrc, node.src, ...Array.from(node.querySelectorAll('source'), s => s.src)]);
      }
    }
  }
  const resources = performance.getEntriesByType('resource')
    .filter(r => /^(video|fetch|xmlhttprequest|other)$/.test(r.initiatorType)
      && (/^video\//.test(r.contentType || '') || /mpegurl|dash\+xml/i.test(r.contentType || '')
          || /\.(?:mp4|m4v|mov|webm|mpd|m3u8)(?:[?#]|$)/i.test(r.name)))
    .map(r => [r.name, r.contentType || '']);
  return {url: location.href, title: document.title, media, resources};
})()"""


def active_browsers():
    if os.name == 'nt':
        if not os.environ.get('LOCALAPPDATA'):
            return
        base = Path(os.environ['LOCALAPPDATA'])
        folders = ('Google/Chrome/User Data', 'Microsoft/Edge/User Data', 'Chromium/User Data')
    else:
        base = Path.home() / 'Library/Application Support'
        folders = ('Google/Chrome', 'Microsoft Edge', 'Chromium')
    for name, folder in zip(('Chrome', 'Edge', 'Chromium'), folders):
        metadata = base / folder / 'DevToolsActivePort'
        try:
            if metadata.is_symlink() or not metadata.is_file():
                continue
            with metadata.open(encoding='ascii') as file:
                port, _, path = file.read(256).partition('\n')
                path = path.strip() or '/devtools/browser'
            if 0 < int(port) < 65536 and re.fullmatch(r'/devtools/browser(?:/[a-zA-Z0-9-]+)?', path):
                yield name, f'ws://127.0.0.1:{int(port)}{path}'
        except (ValueError, OSError):
            continue


def read_tab(ie, ws, page):
    serial = 0

    def call(method, session=None, **params):
        nonlocal serial
        serial += 1
        message = {'id': serial, 'method': method, 'params': params}
        if session:
            message['sessionId'] = session
        ws.send(json.dumps(message))
        deadline = time.monotonic() + 4
        while True:
            reply = json.loads(ws.recv(timeout=max(0, deadline - time.monotonic())))
            if reply.get('id') == serial:
                if 'error' in reply:
                    raise RuntimeError(method)
                return reply['result']

    matches = [t for t in call('Target.getTargets')['targetInfos']
               if t['type'] == 'page' and t['url'] == page.url]
    if not matches:
        return False
    (Path(os.environ['JOBS_DOWNLOAD_WORK']) / 'current-tab').touch()
    if len(matches) != 1:
        raise ExtractorError('发现多个同网址标签页，请只保留要下载的那一个后重试。', expected=True)
    target = matches[0]['targetId']
    session = call('Target.attachToTarget', targetId=target, flatten=True)['sessionId']
    ie.to_screen('已连接同网址标签页。若视频尚未加载，请在原页面播放。')
    deadline = time.monotonic() + (45 if sys.stdin and sys.stdin.isatty() else 10)
    settled = None
    while time.monotonic() < deadline:
        tree = call('Page.getFrameTree', session)['frameTree']
        frames = [tree]
        before = len(page.items)
        for frame in frames:
            frames.extend(frame.get('childFrames', []))
            try:
                world = call('Page.createIsolatedWorld', session, frameId=frame['frame']['id'],
                             worldName='JobsDownloadMedia')
                reply = call('Runtime.evaluate', session, contextId=world['executionContextId'],
                             expression=TAB_MEDIA, returnByValue=True, timeout=1500)
                snap = reply['result']['value']
            except (KeyError, RuntimeError):
                if frame is tree:
                    raise
                continue
            if frame is tree:
                if snap['url'] != page.url:
                    raise ExtractorError('原标签页已跳转，请复制当前完整网址后再试。', expected=True)
                page.title = snap['title']
            if not snap['url'].startswith(('http://', 'https://')):
                continue
            for values in snap['media']:
                group = {}
                for value in values:
                    page.add(value, snap['url'], player=True, group=group)
                if group:
                    page.items[next(iter(group))] = group
            for value, mime in snap['resources']:
                page.add(value, snap['url'], mime)
        if len(page.items) > before:
            settled = time.monotonic() + 2
        if settled and time.monotonic() >= settled:
            break
        time.sleep(0.5)
    if call('Target.getTargetInfo', targetId=target)['targetInfo']['url'] != page.url:
        raise ExtractorError('原标签页已跳转，请核对网址后重试。', expected=True)
    if not page.items:
        raise ExtractorError('当前标签页尚未发现可下载的媒体，请在原页面播放后重试。', expected=True)
    return True


TAB_HELP = ('请保留已登录的标签页，复制地址栏完整网址。在 Chrome 的 chrome://inspect/#remote-debugging '
            '启用远程调试，允许本次连接，再用 download --current-tab "网页地址"。')


def current_page(ie, url, required):
    # The browser owns the permission dialog and settings. Never launch or restart it here.
    browsers = list(active_browsers())
    if (required and not browsers and sys.stdin and sys.stdin.isatty()
            and sys.stderr and sys.stderr.isatty() and not ie.get_param('simulate')):
        ie.to_screen('请保留课程标签页，在 Chrome 的 chrome://inspect/#remote-debugging 启用远程调试。')
        prompt = '启用后按回车重新连接，Ctrl+C 取消：'
        if 'NO_COLOR' not in os.environ and os.environ.get('TERM') not in (None, '', 'dumb'):
            prompt = f'\033[1;31m{prompt}\033[0m'
        print(prompt, end='', file=sys.stderr, flush=True)
        if not sys.stdin.readline():
            raise SystemExit(130)
        browsers = list(active_browsers())
    for name, endpoint in browsers:
        try:
            from websockets.sync.client import connect
        except ImportError:
            if not required:
                ie.report_warning('缺少 websockets.sync，无法复用原标签页。')
                return None
            raise ExtractorError('复用标签页需要包含 websockets.sync 的完整版 yt-dlp。', expected=True)
        ie.to_screen(f'正在检查 {name} 中的同网址标签页，请在浏览器中允许本次连接。')
        page = PageMedia(url)
        try:
            options = {'proxy': None} if 'proxy' in inspect.signature(connect).parameters else {}
            with connect(endpoint, open_timeout=25, close_timeout=1, **options) as ws:
                if read_tab(ie, ws, page):
                    return page
        except ExtractorError:
            raise
        except Exception as exc:
            if (Path(os.environ['JOBS_DOWNLOAD_WORK']) / 'current-tab').exists():
                raise ExtractorError('原标签页连接中断。' + TAB_HELP, expected=True) from exc
            ie.report_warning(f'{name} 当前标签页连接不可用 ({type(exc).__name__})')
    if required:
        raise ExtractorError('未连接到唯一匹配的标签页。' + TAB_HELP, expected=True)
    return None


def urls_in(entry):
    for item in [entry, *(entry.get('formats') or [])]:
        for key in ('url', 'manifest_url'):
            if item.get(key):
                yield item[key]
        # A DASH initialization file or segment is not an extra video.
        if item.get('manifest_url') and isinstance(item.get('fragments'), list):
            for fragment in item['fragments']:
                if fragment.get('url'):
                    yield fragment['url']


class JobsWebIE(GenericIE, plugin_name='JobsWeb'):
    @staticmethod
    def _generic_id(url):
        # On extensionless pages yt-dlp may include the decoded query in logs and filenames.
        original = GenericIE._generic_id(url)
        path = re.split(r'[?#]', url, maxsplit=1)[0]
        if path != url and original != GenericIE._generic_id(path):
            return hashlib.sha256(media_key(url).encode()).hexdigest()[:12]
        return original

    def _real_extract(self, url):
        mode = os.environ.get('JOBS_DOWNLOAD_SCAN', 'auto')
        required = mode in ('tab', 'login')
        # Only a URL supplied by the caller can select an open tab, never a site's redirect.
        if required and not url.startswith(('https://', 'http://')):
            raise ExtractorError('标签页模式只接受完整 HTTP(S) 网页地址。', expected=True)
        if required or (mode == 'auto' and url in sys.argv and url.startswith(('https://', 'http://'))
                        and determine_ext(url) not in VIDEO | STREAM):
            page = current_page(self, url, required)
            if page:
                title = page.title or self._generic_title(url)
                entries = self.media_entries(page, [], title)
                if not entries:
                    raise ExtractorError('当前标签页没有可用的视频格式。', expected=True)
                if len(entries) == 1:
                    return entries[0]
                return self.playlist_result(entries, self._generic_id(url), title)
        return super()._real_extract(url)

    def _extract_embeds(self, url, webpage, *, urlh=None, info_dict=None):
        # Only extend a real HTML response; some site extractors delegate fragments to Generic.
        if not urlh or not urlh.url.startswith(('https://', 'http://')):
            return super()._extract_embeds(url, webpage, urlh=urlh, info_dict=info_dict or {})
        page = PageMedia(urlh.url)
        with contextlib.suppress(ValueError, AssertionError):
            page.feed(webpage)
            page.close()
        try:
            native = list(super()._extract_embeds(url, webpage, urlh=urlh, info_dict=info_dict or {}))
        except ExtractorError as exc:
            self.report_warning(f'内置网页解析未完成，继续检查播放器 ({type(exc).__name__})')
            native = []

        mode = os.environ.get('JOBS_DOWNLOAD_SCAN', 'auto')
        if mode == 'fresh' or (mode == 'auto' and page.dynamic):
            login = mode == 'fresh'
            try:
                render(self, page, login)
            except ExtractorError:
                raise
            except Exception as exc:
                if login:
                    raise ExtractorError('临时浏览器已关闭或无法连接，请重新运行。', expected=True) from exc
                self.report_warning(f'动态扫描未完成 ({type(exc).__name__})，继续使用已解析的地址。')

        title = (info_dict or {}).get('title') or self._generic_title(url)
        return self.media_entries(page, native, title)

    def is_test_clip(self, source, referer):
        """只探测附带的微型 MP4。读取不全或无法判断时保留该项。"""
        limit = 8192
        probe = FFmpegPostProcessor(self._downloader).probe_executable
        if not probe:
            return False
        try:
            request = Request(source, headers={'Referer': referer, 'Range': f'bytes=0-{limit}'},
                              extensions={'timeout': 4})
            with self._downloader.urlopen(request) as response:
                if response.status == 206:
                    size = int(response.headers.get('Content-Range', '').split('/')[-1])
                else:
                    size = int(response.headers.get('Content-Length', '0'))
                if not 0 < size <= limit:
                    return False
                data = response.read(size + 1)
            if len(data) != size or data[4:8] != b'ftyp':
                return False
            # ffprobe 只解析管道里的 MP4，不能跟随外部地址。
            result = subprocess.run([
                probe, '-v', 'error', '-protocol_whitelist', 'pipe', '-f', 'mov',
                '-show_entries', 'stream=codec_type,width,height:format=duration', '-of', 'json', 'pipe:0',
            ], input=data, capture_output=True, timeout=4, check=True)
            info = json.loads(result.stdout)
            video, = info['streams']
            return (video['codec_type'] == 'video' and 0 < video['width'] <= 320
                    and 0 < video['height'] <= 240 and 0 < float(info['format']['duration']) <= 2)
        except (RequestError, OSError, subprocess.SubprocessError, ValueError, TypeError, KeyError):
            return False

    def media_entries(self, page, native, title):
        entries, seen, candidates = [], set(), {}
        for entry in native:
            urls = list(urls_in(entry))
            if urls and all(u.startswith(('blob:', 'data:')) for u in urls):
                continue
            keys = {media_key(u) for u in urls}
            if keys and keys <= seen:
                continue
            # Separate HTML5 extractors also derive their own IDs from the full page URL.
            if re.search(r'[?#]', str(entry.get('id', ''))):
                entry['id'] = f'{self._generic_id(page.url)}-{len(entries) + 1}'
            entries.append(entry)
            seen.update(keys)
        for group in page.items.values():
            if seen.intersection(group):
                seen.update(group)
                continue
            key = next(iter(group))
            vid = hashlib.sha256(key.encode()).hexdigest()[:12]
            formats, subtitles = [], {}
            for source, referer, ext in group.values():
                headers = {'Referer': referer}
                if ext not in STREAM:
                    formats.append({'url': source, 'ext': ext, 'http_headers': headers})
                    continue
                if ext == 'm3u8':
                    fmts, subs = self._extract_m3u8_formats_and_subtitles(source, vid, headers=headers, fatal=False)
                    # 媒体清单可能没有 ext。yt-dlp 依赖成品扩展名触发 TS 转封装。
                    for fmt in fmts:
                        if not fmt.get('ext') or fmt['ext'] == 'm3u8':
                            fmt['ext'] = 'm4a' if fmt.get('vcodec') == 'none' else 'mp4'
                else:
                    fmts, subs = self._extract_mpd_formats_and_subtitles(source, vid, headers=headers, fatal=False)
                formats.extend(fmts)
                self._merge_subtitles(subs, target=subtitles)
            if not formats:
                self.report_warning('播放清单没有可用格式，已跳过。')
                continue
            entry = {'id': vid, 'title': title, 'formats': formats, 'subtitles': subtitles,
                     'http_headers': {'Referer': next(iter(group.values()))[1]}}
            entries.append(entry)
            # 不预读独立播放器、显式链接、多清晰度组或临时签名地址。
            if len(group) == 1 and key not in page.declared:
                source, referer, ext = group[key]
                if ext == 'mp4' and source == key:
                    candidates[vid] = (source, referer)
            seen.update(group)
            seen.update(media_key(u) for u in urls_in(entry))
        if candidates and '1' not in self._configuration_arg('keep_short', ie_key='generic') and any(
                (fmt.get('protocol') or '').startswith('m3u8')
                and fmt.get('vcodec') != 'none' and not fmt.get('has_drm')
                for entry in entries for fmt in entry.get('formats') or []):
            skipped = {vid for vid, args in candidates.items() if self.is_test_clip(*args)}
            if skipped:
                self.to_screen(f'同页有 HLS 视频，跳过 {len(skipped)} 个疑似播放器测试用的微型无声片段')
                entries = [entry for entry in entries if entry.get('id') not in skipped]
        if not entries and page.login:
            # Leave a non-sensitive marker so auto mode won't submit this URL to another service.
            (Path(os.environ['JOBS_DOWNLOAD_WORK']) / 'login-required').touch()
            raise ExtractorError('页面提示登录后才能播放。' + TAB_HELP, expected=True)
        if not entries:
            self.report_warning('未发现可下载的视频。请在原标签页点击播放，再用 --current-tab 重试。')
        else:
            self.to_screen(f'识别到 {len(entries)} 个媒体项目')
        return entries
EOFEXTRACTOR
}
# 找到可执行的 yt-dlp，跳过 PATH 中损坏的同名命令。
jobs_download_find_ytdlp() {
  local candidate prefix help
  local -a candidates=("${(@f)$(whence -pa yt-dlp)}")
  for prefix in "${JOBS_HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}"; do
    [[ -n "$prefix" ]] || continue
    candidates+=("$prefix/bin/yt-dlp" "$prefix/opt/yt-dlp/bin/yt-dlp")
  done
  for candidate in "${candidates[@]}"; do
    [[ "$candidate" == /* && -x "$candidate" ]] &&
      "$candidate" --ignore-config --version </dev/null >/dev/null 2>&1 || continue
    help="$("$candidate" --ignore-config --help </dev/null 2>/dev/null)" || continue
    [[ "$help" == *--plugin-dirs* && "$help" == *--use-postprocessor* ]] || continue
    print -r -- "$candidate"
    return 0
  done
  return 1
}
# 默认网址下载需要转封装和合并音视频轨，FFmpeg 与探测器必须来自同一套可用工具。
jobs_download_find_muxer() {
  local candidate directory prefix
  local -a candidates=("${(@f)$(whence -pa ffmpeg 2>/dev/null)}")
  for prefix in "${JOBS_HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}"; do
    [[ -n "$prefix" ]] || continue
    candidates+=("$prefix/bin/ffmpeg" "$prefix/opt/ffmpeg/bin/ffmpeg" "$prefix/opt/ffmpeg-full/bin/ffmpeg")
  done
  for candidate in "${candidates[@]}"; do
    [[ "$candidate" == /* && -x "$candidate" ]] || continue
    directory="${candidate:h}"
    [[ -x "$directory/ffprobe" ]] && "$candidate" -version >/dev/null 2>&1 &&
      "$directory/ffprobe" -version >/dev/null 2>&1 || continue
    print -r -- "$directory"
    return 0
  done
  return 1
}
# 动态局部变量只由完成确认的命令入口提供，source 调用仍可复用已有 CLI。
jobs_download_prepare_tool() {
  local formula="$1" probe="$2"
  "$probe" "$formula" && return 0
  if [[ "${download_prepare_allowed:-0}" != 1 ]]; then
    error_echo "download: $formula 未就绪。请通过交互命令入口确认本轮依赖准备。" >&2
    return 127
  fi
  if ! JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
    ( jobs_brew_install_or_exit ) || return $?
    JOBS_HOMEBREW_BIN="$(jobs_brew_find)" || return $?
  fi
  jobs_brew_activate >&2 || return $?
  jobs_brew_install_required_package "$JOBS_HOMEBREW_BIN" --formula "$formula" "$probe" || return $?
  rehash
  "$probe" "$formula"
}
# 调用 yt-dlp，并自动使用默认浏览器 cookies。
jobs_download_run_ytdlp() {
  emulate -L zsh

  local YTDLP_BIN='' muxer_dir=''
  local -a muxer_args=()
  YTDLP_BIN="$(jobs_download_prepare_tool yt-dlp jobs_download_find_ytdlp)" || return $?
  if [[ "$#" == 1 && -n "$JOBS_DOWNLOAD_SOURCE_URL" ]]; then
    muxer_dir="$(jobs_download_prepare_tool ffmpeg jobs_download_find_muxer)" || return $?
    muxer_args=(--ffmpeg-location "$muxer_dir")
  fi

  local browser arg auto_cookies=1
  local -a cookie_args=()
  for arg in "$@"; do
    case "$arg" in
      --cookies|--cookies=*|--no-cookies|--cookies-from-browser|--cookies-from-browser=*|--no-cookies-from-browser)
        auto_cookies=0 ;;
    esac
  done
  if [[ "$JOBS_DOWNLOAD_SCAN" == tab ]]; then
    muxer_args+=(--force-generic-extractor)
  elif [[ "$auto_cookies" == 1 && "$JOBS_DOWNLOAD_SCAN" != fresh ]]; then
    browser="$(jobs_detect_default_browser_for_ytdlp)"
    cookie_args=(--cookies-from-browser "${browser:-chrome}")
    info_echo "download: yt-dlp 使用 ${browser:-chrome} 的 Cookie"
  fi
  if ! jobs_download_prepare_ytdlp_plugin; then
    error_echo "download: 无法准备 yt-dlp 下载暂存"
    return 1
  fi
  JOBS_DOWNLOAD_SCAN="$JOBS_DOWNLOAD_SCAN" JOBS_DOWNLOAD_WORK="$download_work" "$YTDLP_BIN" "${cookie_args[@]}" "${muxer_args[@]}" "$@" \
    --plugin-dirs "$download_work/plugins" --use-postprocessor JobsDownloadStaging:when=video
}
# 调用已配置的 cobalt API，并把响应里的媒体文件下载到当前目录。
jobs_download_run_cobalt() {
  emulate -L zsh

  if [[ -z "$JOBS_DOWNLOAD_SOURCE_URL" ]]; then
    error_echo "cobalt: 请只传一个 HTTP(S) 媒体或网页地址"
    return 2
  fi
  if ! /usr/bin/curl --version >/dev/null 2>&1; then
    error_echo "cobalt: 系统 curl 无法运行，无法调用 API。"
    return 127
  fi
  if ! jobs_download_has_cobalt_api; then
    error_echo "cobalt: 未配置 API 地址"
    warn_echo "请先设置：export JOBS_DOWNLOAD_COBALT_API='https://你的-cobalt-api/'"
    warn_echo "官方不建议未经许可调用 api.cobalt.tools；download 默认不会把公开实例作为后端。"
    return 2
  fi

  local api response_file payload auth_header curl_status
  local -a curl_args
  api="$(jobs_download_cobalt_api_url)" || return 2
  if ! cobalt_stage="$(mktemp -d "$PWD/.jobs-download.XXXXXXXX")"; then
    error_echo "cobalt: 无法在当前目录创建下载暂存"
    return 1
  fi
  response_file="$download_work/cobalt-response.json"
  payload="$(jobs_download_make_cobalt_payload)"
  auth_header="$(jobs_download_cobalt_auth_header || true)"

  curl_args=(-fsSL -X POST -H "Accept: application/json" -H "Content-Type: application/json" -H "User-Agent: JobsDownload/1.0" --data "$payload" -o "$response_file")
  if [[ -n "$auth_header" ]]; then
    curl_args+=(-H "Authorization: $auth_header")
  fi
  curl_args+=("$api")

  local api_display="${api%%[\?#]*}"
  info_echo "cobalt: POST ${api_display%%://*}://${${api_display#*://}##*@}"
  /usr/bin/curl "${curl_args[@]}"
  curl_status=$?
  if (( curl_status != 0 )); then
    error_echo "cobalt: API 请求失败，curl exit=${curl_status}"
    return $curl_status
  fi

  jobs_download_handle_cobalt_response "$response_file"
}
# 自动模式先走 yt-dlp，失败后在可用时兜底 cobalt。
jobs_download_run_auto() {
  emulate -L zsh

  local ytdlp_status=0
  jobs_download_run_ytdlp "$@" || ytdlp_status=$?
  (( ytdlp_status != 0 )) || return 0
  case "$ytdlp_status" in
    129|130|143) return "$ytdlp_status" ;;
  esac
  warn_echo "download: yt-dlp 路线失败，exit=${ytdlp_status}"
  if [[ -e "$download_work/grouped" || -e "$download_work/login-required" ||
        -e "$download_work/current-tab" || "$JOBS_DOWNLOAD_SCAN" == (tab|fresh) ]]; then
    warn_echo "download: 多项任务、已连接的标签页或需要登录的页面不会再次提交给 cobalt。"
    return "$ytdlp_status"
  fi

  if [[ -z "$JOBS_DOWNLOAD_SOURCE_URL" ]]; then
    warn_echo "download: 无法确定唯一网页地址，未转交 cobalt。"
    return "$ytdlp_status"
  fi
  if jobs_download_has_cobalt_api; then
    warn_echo "download: 尝试切换到 cobalt API 兜底。"
    jobs_download_run_cobalt
    return $?
  fi

  warn_echo "download: cobalt API 未配置，无法自动兜底。"
  warn_echo "启用方式：export JOBS_DOWNLOAD_COBALT_API='https://你的-cobalt-api/'"
  return $ytdlp_status
}
# 根据解析后的后端策略执行下载。
jobs_download_dispatch() {
  emulate -L zsh

  if [[ "$JOBS_DOWNLOAD_SHOW_HELP" == "1" ]]; then
    jobs_download_print_usage
    return 0
  fi
  if (( ${#JOBS_DOWNLOAD_FORWARD_ARGS[@]} == 0 )); then
    jobs_download_print_usage
    return 1
  fi

  case "$JOBS_DOWNLOAD_BACKEND_EFFECTIVE" in
    auto)
      jobs_download_run_auto "${JOBS_DOWNLOAD_FORWARD_ARGS[@]}"
      ;;
    yt-dlp)
      jobs_download_run_ytdlp "${JOBS_DOWNLOAD_FORWARD_ARGS[@]}"
      ;;
    cobalt)
      jobs_download_run_cobalt
      ;;
  esac
}
# 回收本轮登记的暂存目录，并检查路径仍指向原来的目录对象。
jobs_download_cleanup() {
  local stage identity
  trap '' HUP INT TERM
  if [[ -n "$download_work" && -f "$download_work/stages" ]]; then
    while IFS= read -r -d '' stage && IFS= read -r -d '' identity; do
      if [[ -d "$stage" && ! -L "$stage" && "$(stat -f '%d:%i' "$stage")" == "$identity" ]]; then
        command rm -rf -- "$stage" || error_echo "download: 无法清理暂存目录 $stage"
      fi
    done < "$download_work/stages"
  fi
  if [[ -n "$cobalt_stage" && -d "$cobalt_stage" && ! -L "$cobalt_stage" ]]; then
    command rm -rf -- "$cobalt_stage" || error_echo "download: 无法清理暂存目录 $cobalt_stage"
  fi
  if [[ -n "$download_work" && -d "$download_work" && ! -L "$download_work" ]]; then
    command rm -rf -- "$download_work" || error_echo "download: 无法清理暂存目录 $download_work"
  fi
}
# 每轮单独回收暂存、插件与分组标记，再等待下一个网址。
jobs_download_run_once() (
  emulate -L zsh

  local download_work="" cobalt_stage=""
  trap 'jobs_download_cleanup' EXIT
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  if ! download_work="$(mktemp -d "${TMPDIR:-/tmp}/jobs-download.XXXXXXXX")"; then
    error_echo "download: 创建运行暂存目录失败"
    return 1
  fi
  jobs_download_dispatch
)
# 仅在前台终端复用单一下载目标，避免重放批量任务或把请求头带给下一站。
jobs_download_can_continue() {
  [[ -t 0 && -t 1 && -t 2 && -n "$JOBS_DOWNLOAD_SOURCE_URL" ]] || return 1
  local item
  for item in "${JOBS_DOWNLOAD_FORWARD_ARGS[@]}"; do
    case "${item%%=*}" in
      -|-[ausFpOgJUj]*|--batch-file|--load-info-json|--version|--update|--update-to|\
      --simulate|--skip-download|--list-formats|--list-subs|--get-url|--dump-json|\
      --dump-single-json|--print|--print-to-file|--add-header|--add-headers|--username|\
      --password|--video-password|--ap-username|--ap-password|--twofactor|--referer|\
      --proxy|--exec|--exec-before-download) return 1 ;;
    esac
  done
  return 0
}
# 按原文读取一个地址到调用方的 REPLY，避免把粘贴内容解释成命令或选项。
jobs_download_read_url() {
  setopt localoptions extendedglob
  while IFS= read -r "REPLY?$(jobs_prompt_render "$1")"; do
    REPLY="${${REPLY##[[:space:]]#}%%[[:space:]]#}"
    if [[ "$REPLY" =~ '^https?://[^/?#[:space:][:cntrl:]]+[^[:space:][:cntrl:]]*$' &&
          "$REPLY" != *[\"\<\>\\]* ]]; then
      return 0
    fi
    warn_echo '网址无效，请输入完整的 HTTP 或 HTTPS 网页或媒体地址。'
  done
  return 1
}
# 一次解析下载选项，后续只替换原网址。输入流断开时返回上一轮结果。
download() (
  emulate -L zsh
  local JOBS_DOWNLOAD_SCAN="${JOBS_DOWNLOAD_SCAN:-auto}" REPLY
  local -i url_index=0 result
  jobs_download_parse_args "$@" || return $?
  if [[ "$JOBS_DOWNLOAD_SHOW_HELP" == 1 || ${#JOBS_DOWNLOAD_FORWARD_ARGS} == 0 ]]; then
    jobs_download_dispatch
    return $?
  fi
  if jobs_download_can_continue; then
    url_index=${JOBS_DOWNLOAD_FORWARD_ARGS[(Ie)$JOBS_DOWNLOAD_SOURCE_URL]}
  fi
  trap 'exit 130' INT
  while true; do
    result=0
    jobs_download_run_once || result=$?
    if (( !url_index || result == 129 || result == 130 || result == 143 )); then
      return "$result"
    fi
    jobs_download_read_url '是否继续下载？粘贴下一个 URL 后回车，按 Ctrl+C 退出：' || return "$result"
    JOBS_DOWNLOAD_FORWARD_ARGS[url_index]="$REPLY"
    JOBS_DOWNLOAD_SOURCE_URL="$REPLY"
  done
)
# 编排脚本自述和媒体下载流程。
# 只有独立入口确认后才清空本轮日志并加载业务模块。
initialize_command_runtime() {
  set -o pipefail
  setopt NO_NOMATCH
  : > "$LOG_FILE"
}

main() {
  show_script_intro_and_wait || return $? # 打印内置自述并阻塞确认，避免误触后立即发起下载。
  initialize_command_runtime || return $? # 确认后初始化日志与业务模块。
  local download_prepare_allowed=1 REPLY
  if (( $# == 0 )) || [[ $# == 1 && "$1" == (--current-tab|--browser-login|--new-browser-login|--no-browser-scan) ]]; then
    jobs_download_read_url '请输入 HTTP(S) 网页或媒体地址，按 Ctrl+C 退出：' || return 130
    set -- "$@" "$REPLY"
  fi
  download "$@" # 按 auto / yt-dlp / cobalt 后端策略执行媒体下载。
}
# 初始化脚本运行环境，并按 source 模式决定是否执行入口。
initialize_script_module() {
  if [[ "${JOBS_MAC_ENV_SOURCE_MODE:-}" == "1" ]]; then
    set -o pipefail
    setopt NO_NOMATCH
    return 0
  fi
  main "$@"
}
# 加载模块时统一执行必要的初始化和入口分派。
initialize_script_module "$@"
