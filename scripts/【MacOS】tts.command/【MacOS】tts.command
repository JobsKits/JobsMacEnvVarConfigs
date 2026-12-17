#!/bin/zsh
# 脚本自述：
# - 脚本名称：【MacOS】tts.command
# - 核心用途：执行“tts”对应的自动化任务。
# - 影响范围：可能修改当前项目、用户环境或脚本指定的目标。
# - 运行提示：运行后会先打印内置自述；终端模式按回车确认后继续，按 Ctrl+C 可取消。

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

# >>> Jobs Homebrew install choice >>>
# 输出安装诊断，避免混入返回的命令路径。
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
    # 按可见字符映射 SGR，下载出口链接用蓝下划线，其余链接用绿下划线。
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
        urlStarts[offset + at] = (substr(visible, 1, offset + at - 1) ~ /下载出口 [^[:space:]]+ · $/ ? "[34;4m" : "[32;4m")
        urlEnds[offset + at + length(url) - 1] = 1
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
          if (inURL) output = output esc inURL
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { inURL = urlStarts[idx]; output = output esc inURL }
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
    # 按可见字符映射 SGR，下载出口链接用蓝下划线，其余链接用绿下划线。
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
        urlStarts[offset + at] = (substr(visible, 1, offset + at - 1) ~ /下载出口 [^[:space:]]+ · $/ ? "[34;4m" : "[32;4m")
        urlEnds[offset + at + length(url) - 1] = 1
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
          if (inURL) output = output esc inURL
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { inURL = urlStarts[idx]; output = output esc inURL }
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
# 把终端左键作为导航动作，已输入的内容不能落入执行确认。
# 退页后等当前按键队列安静，再显示上一页，避免旧回车确认新页面。
jobs_config_drain_input() {
    [[ -t 0 || -t 2 ]] || return 0
    local pending_key='' started=$SECONDS
    while IFS= read -r -s -k 1 -t 0.15 pending_key 2>/dev/null; do
        [[ "$pending_key" != $'\003' && "$pending_key" != $'\004' ]] || return 130
        (( SECONDS - started < 2 )) || return 130
    done
    return 0
}

# 终端的普通、应用光标和带修饰键的左方向键共用返回动作。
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

jobs_config_back_widget() {
  config_back_requested=1
  BUFFER=""
  zle accept-line
}

jobs_read_config_answer() {
  local prompt="${1//\%/%%}" keymap=jobs-config-answer
  local config_back_requested=0 result_code=0 KEYTIMEOUT=30
  if [[ ! -t 0 ]]; then
    IFS= read -r "answer?$1"
    return $?
  fi
  if jobs_prompt_color_ready; then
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
# >>> Jobs embedded Python runtime >>>
# 输出诊断，不污染函数返回的解释器路径。
_jobs_python_note() {
  jobs_prompt_output print -u2 -r -- "$*"
}
# 标识当前 zsh 进程及其子 shell，避免继承环境绕过确认。
_jobs_python_process_token() {
  print -r -- "$$:${ZSH_SUBSHELL:-0}"
}
# 只有当前可交互进程内形成的确认才允许环境写操作。
_jobs_python_has_authorization() {
  [[ -t 0 && -t 2 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 && "${DRY_RUN:-0}" != 1 ]] || return 1
  [[ "${parameters[_JOBS_PYTHON_CONFIRMED_PROCESS]:-}" != *export* &&
     "${_JOBS_PYTHON_CONFIRMED_PROCESS:-}" == "$(_jobs_python_process_token)" ]]
}
# 记录调用方已完成的终端确认；非交互入口只允许后续只读检查。
jobs_python_mark_confirmed() {
  emulate -L zsh
  if [[ -t 0 && -t 2 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 && "${DRY_RUN:-0}" != 1 ]]; then
    typeset -g +x _JOBS_PYTHON_CONFIRMED_PROCESS="$(_jobs_python_process_token)"
  fi
  return 0
}
# 仅先前通过的同进程确认授权当前引擎的必要修复。
_jobs_python_confirm_required() {
  if ! _jobs_python_has_authorization; then
    _jobs_python_note "✖ $1；当前入口未授权依赖准备。"
    return 1
  fi
  _jobs_python_note "ℹ $1"
}
# 校验版本参数，避免把调用参数作为公式或命令选项解释。
_jobs_python_validate_arguments() {
  emulate -L zsh
  local minimum="$1" formula="$2" maximum="${3:-}"
  if [[ ! "$minimum" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ||
        ( -n "$maximum" && ! "$maximum" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ) ||
        ! "$formula" =~ '^python(@[0-9]+\.[0-9]+)?$' ]]; then
    _jobs_python_note "✖ Python 版本或 Homebrew 公式参数无效：$minimum / $formula / $maximum"
    return 1
  fi
  if [[ -n "$maximum" ]] && ! _jobs_python_version_less "$minimum" "$maximum"; then
    _jobs_python_note '✖ Python 最低版本必须小于排他上限。'
    return 1
  fi
}
# 以数值逐段比较版本，不依赖任何 Python 运行时。
_jobs_python_version_less() {
  emulate -L zsh
  local -a left right
  local component left_value right_value
  left=("${(@s:.:)1}")
  right=("${(@s:.:)2}")
  for component in 1 2 3; do
    left_value=$((10#${left[$component]:-0}))
    right_value=$((10#${right[$component]:-0}))
    (( left_value < right_value )) && return 0
    (( left_value > right_value )) && return 1
  done
  return 1
}
# 验证本脚本内封装的 Homebrew 接口，不读取外部函数库。
_jobs_python_load_brew_helpers() {
  emulate -L zsh
  local helper
  for helper in jobs_brew_find jobs_brew_choose_installation jobs_brew_install_system jobs_brew_install_user jobs_brew_activate; do
    (( $+functions[$helper] )) || { _jobs_python_note "✖ 脚本内置 Homebrew 接口缺失：$helper"; return 1; }
  done
}
# 验证解释器版本、标准库与归属，返回可机器判断的状态码。
_jobs_python_probe() {
  emulate -L zsh
  local candidate="$1" minimum="$2" maximum="$3" tree="$4" mode="$5"
  [[ -x "$candidate" ]] || return 1
  PYTHONDONTWRITEBYTECODE=1 "$candidate" -c '
import sys
def version(value):
    return tuple((list(map(int, value.split("."))) + [0, 0, 0])[:3])
actual = tuple(sys.version_info[:3])
if actual < version(sys.argv[1]):
    sys.exit(2)
if sys.argv[2] and actual >= version(sys.argv[2]):
    sys.exit(5)
try:
    import venv
    from pathlib import Path
    if actual >= (3, 11, 0):
        import tomllib
except Exception as error:
    print("Python standard library unavailable: " + str(error), file=sys.stderr)
    sys.exit(3)
try:
    target = Path(sys.argv[3]).resolve()
    executable = Path(sys.executable).resolve()
    if sys.argv[4] == "venv":
        import pip
        if Path(sys.prefix).resolve() != target or sys.prefix == sys.base_prefix:
            sys.exit(4)
    else:
        executable.relative_to(target)
except (ValueError, OSError):
    sys.exit(4)
print("JOBS_PYTHON_OK|" + ".".join(map(str, actual)) + "|" + str(executable))
' "$minimum" "$maximum" "$tree" "$mode"
}
# 验证公式路径属于当前 Homebrew Cellar，再寻找该公式内的健康解释器。
_jobs_python_find_formula_python() {
  emulate -L zsh
  local minimum="$1" formula="$2" maximum="${3:-}"
  local cellar_root formula_cellar formula_prefix candidate probe_result probe_code=1 version_suffix actual_formula python3_command link_target
  local -a candidates runtime_bins
  cellar_root="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" --cellar 2>/dev/null)" || return 1
  formula_cellar="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" --cellar "$formula" 2>/dev/null)" || return 1
  actual_formula="${formula_cellar:t}"
  [[ "$cellar_root" == /* && "$cellar_root" != / && "$formula_cellar" == /* &&
     "${formula_cellar:A}" == "${cellar_root:A}/$actual_formula" &&
     ( "$actual_formula" == "$formula" ||
       ( "$formula" == python && "$actual_formula" =~ '^python@[0-9]+\.[0-9]+$' ) ) ]] || {
    _jobs_python_note "✖ Homebrew 公式 Cellar 路径异常：$formula_cellar"
    return 4
  }
  formula_prefix="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" --prefix "$formula" 2>/dev/null)" || return 1
  if [[ "$formula_prefix" == /* && ! -e "$formula_prefix" && ! -L "$formula_prefix" ]]; then
    return 1
  fi
  if [[ -L "$formula_prefix" && ! -e "$formula_prefix" ]]; then
    link_target="$(/usr/bin/readlink "$formula_prefix")" || return 4
    [[ "$link_target" == /* ]] || link_target="${formula_prefix:h}/$link_target"
    if [[ "${link_target:a}" == "${formula_cellar:A}/"* ]]; then
      return 1
    fi
    _jobs_python_note "✖ 损坏的公式链接指向外部路径：$formula_prefix"
    return 4
  fi
  [[ "$formula_prefix" == /* && "${formula_prefix:A}" == "${formula_cellar:A}/"* && -d "$formula_prefix" ]] || {
    _jobs_python_note "✖ Homebrew 公式前缀不属于指定公式：$formula_prefix"
    return 4
  }
  version_suffix="${actual_formula#python@}"
  [[ "$actual_formula" != python ]] || version_suffix=3
  candidates=("$formula_prefix/libexec/bin/python3" "$formula_prefix/bin/python$version_suffix" "$formula_prefix/bin/python3")
  runtime_bins=()
  for candidate in "$formula_prefix/libexec/bin" "$formula_prefix/bin"; do
    if [[ -d "$candidate" && "${candidate:A}" == "${formula_prefix:A}/"* ]]; then
      runtime_bins+=("$candidate")
    fi
  done
  for candidate in "${candidates[@]}"; do
    [[ -x "$candidate" ]] || continue
    probe_code=0
    probe_result="$(_jobs_python_probe "$candidate" "$minimum" "$maximum" "${formula_cellar:A}" runtime 2>&1)" || probe_code=$?
    if (( probe_code == 0 )) && [[ "$probe_result" == JOBS_PYTHON_OK\|* ]]; then
      python3_command=""
      local runtime_bin
      for runtime_bin in "${runtime_bins[@]}"; do
        if [[ -x "$runtime_bin/python3" ]]; then
          python3_command="$runtime_bin/python3"
          break
        fi
      done
      if [[ -z "$python3_command" ]] ||
         ! _jobs_python_probe "$python3_command" "$minimum" "$maximum" "${formula_cellar:A}" runtime >/dev/null 2>&1; then
        _jobs_python_note "✖ 公式缺少健康的 python3 命令入口：$formula_prefix"
        return 3
      fi
      typeset -gx JOBS_PYTHON_BIN="$candidate"
      typeset -g +x _JOBS_PYTHON_SELECTED_PROCESS="$(_jobs_python_process_token)"
      typeset -g +x _JOBS_PYTHON_SELECTED_BIN="$candidate"
      typeset -g +x _JOBS_PYTHON_SELECTED_TREE="${formula_cellar:A}"
      export PATH="${(j.:.)runtime_bins}:$PATH"
      rehash
      _jobs_python_note "✔ 复用 Homebrew Python：$candidate（${${probe_result#*|}%%|*}）"
      return 0
    fi
    (( probe_code != 0 )) || probe_code=1
    [[ "$probe_code" != 2 && "$probe_code" != 5 ]] || break
  done
  return "$probe_code"
}
# 将 Homebrew 限定在本次确实缺少 Python 的路径。
_jobs_python_prepare_brew() {
  _jobs_python_load_brew_helpers || return 1
  if JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
    jobs_brew_activate
  else
    _jobs_python_confirm_required '准备安装本轮缺少的 Homebrew。' || return $?
    jobs_brew_install_or_exit
  fi
}
# 从 Homebrew 目录选择声明兼容、仍可安装的正式公式。
_jobs_select_brew_runtime_formula() {
  emulate -L zsh
  local family="$1" minimum="$2" maximum="$3" catalog formula metadata
  local -a formulas
  formulas=("$family")
  catalog="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" formulae)" || return 1
  for formula in "${(@f)catalog}"; do
    if [[ "$formula" =~ "^${family}@[0-9]+(\.[0-9]+)?$" ]]; then
      formulas+=("$formula")
    fi
  done
  metadata="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" info --json=v2 --formula "${formulas[@]}")" || return 1
  print -r -- "$metadata" | /usr/bin/osascript -l JavaScript -e '
    ObjC.import("Foundation");
    function compare(left, right) {
      const a = left.split(".").map(Number);
      const b = right.split(".").map(Number);
      for (let i = 0; i < 3; i++) {
        const difference = (a[i] || 0) - (b[i] || 0);
        if (difference) return difference;
      }
      return 0;
    }
    function run(args) {
      const [family, minimum, maximum] = args;
      const data = $.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile;
      const text = ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding));
      const allowed = new RegExp("^" + family + "(@[0-9]+(\\.[0-9]+)?)?$");
      const choices = JSON.parse(text).formulae.filter(formula => {
        const stable = formula.versions && formula.versions.stable;
        return allowed.test(formula.name) && formula.full_name === formula.name &&
          !formula.disabled && !formula.deprecated &&
          typeof stable === "string" && /^\d+\.\d+\.\d+$/.test(stable) &&
          compare(stable, minimum) >= 0 && (!maximum || compare(stable, maximum) < 0);
      });
      choices.sort((a, b) => compare(b.versions.stable, a.versions.stable));
      if (!choices.length) throw Error("No compatible stable Homebrew formula: " + family);
      return choices[0].name;
    }
  ' "$family" "$minimum" "$maximum"
}
# 优先复用 Homebrew 的当前 Python 或其它已装的兼容公式。
_jobs_python_find_installed_formula() {
  emulate -L zsh
  local minimum="$1" maximum="$2" installed formula result=0
  installed="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" list --formula -1 2>/dev/null)" || installed=''
  for formula in python "${(@f)installed}"; do
    [[ "$formula" =~ '^python(@[0-9]+\.[0-9]+)?$' ]] || continue
    result=0
    _jobs_python_find_formula_python "$minimum" "$formula" "$maximum" || result=$?
    (( result != 0 )) || return 0
    (( result != 4 )) || return 4
  done
  return 1
}
# 解析兼容的 Python 公式，定向准备后立即复检。
jobs_python_ensure() {
  emulate -L zsh
  local minimum="${1:-}" formula="${2:-python}" maximum="${3:-}"
  local probe_code=0 action=install installed_versions=""
  unset JOBS_PYTHON_BIN
  _jobs_python_validate_arguments "$minimum" "$formula" "$maximum" || return 1
  _jobs_python_prepare_brew || return 1
  if [[ "$formula" == python ]]; then
    _jobs_python_find_installed_formula "$minimum" "$maximum" || probe_code=$?
  else
    _jobs_python_find_formula_python "$minimum" "$formula" "$maximum" || probe_code=$?
  fi
  (( probe_code != 0 )) || return 0
  if ! _jobs_python_has_authorization; then
    _jobs_python_note "✖ $formula 不满足 Python $minimum${maximum:+ 至小于 $maximum}；无交互确认，停止。"
    return 1
  fi
  if (( probe_code == 4 )); then
    _jobs_python_note '✖ Python 或公式路径归属异常，停止；不覆盖外部解释器。'
    return 1
  fi
  if [[ "$formula" == python ]]; then
    formula="$(_jobs_select_brew_runtime_formula python "$minimum" "$maximum")" || {
      _jobs_python_note "✖ 无法解析兼容的 Homebrew Python $minimum${maximum:+ 至小于 $maximum}。"
      return 1
    }
    probe_code=0
    _jobs_python_find_formula_python "$minimum" "$formula" "$maximum" || probe_code=$?
    (( probe_code != 0 )) || return 0
    if (( probe_code == 4 )); then
      _jobs_python_note '✖ Python 或公式路径归属异常，停止；不覆盖外部解释器。'
      return 1
    fi
  fi
  if (( probe_code == 5 )); then
    _jobs_python_note "✖ $formula 的 Python 版本高于业务允许范围（须小于 $maximum）；停止，不尝试无效升级。"
    return 1
  fi
  installed_versions="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" list --versions "$formula" 2>/dev/null)" || installed_versions=""
  if [[ -n "$installed_versions" ]]; then
    action=reinstall
    (( probe_code != 2 )) || action=upgrade
  fi
  _jobs_python_confirm_required "必需的 $formula 未就绪，执行 brew $action $formula" || return 1
  if ! HOMEBREW_NO_AUTO_UPDATE=1 jobs_brew_via_route "$JOBS_HOMEBREW_BIN" "$action" "$formula"; then
    _jobs_python_note "✖ brew $action $formula 失败；停止，不重复安装。"
    return 1
  fi
  jobs_brew_activate || return 1
  if ! _jobs_python_find_formula_python "$minimum" "$formula" "$maximum"; then
    _jobs_python_note "✖ $formula 安装或修复后仍不满足要求；停止下游业务。"
    return 1
  fi
}
# 拒绝空目录、根目录及符号链接路径，防止虚拟环境修复涉及其它目录。
_jobs_python_validate_venv_path() {
  emulate -L zsh
  local supplied="${1:-}" absolute
  [[ -n "$supplied" ]] || { _jobs_python_note '✖ 虚拟环境路径不能为空。'; return 1; }
  absolute="${supplied:a}"
  if [[ "$absolute" == / || "$absolute" == "${HOME:a}" || "$absolute" != "${absolute:A}" ||
        -L "$absolute" || ( -e "$absolute" && ! -d "$absolute" ) ]]; then
    _jobs_python_note "✖ 虚拟环境须为独立真实目录，拒绝危险路径：$supplied"
    return 1
  fi
  if [[ -d "$absolute" && ! -f "$absolute/pyvenv.cfg" && ! -e "$absolute/bin/python" &&
        ! -L "$absolute/bin/python" && "${absolute:t}" != .venv && "${absolute:t}" != venv ]]; then
    _jobs_python_note "✖ 目录不是可识别的虚拟环境，不移动源码或用户目录：$absolute"
    return 1
  fi
  print -r -- "$absolute"
}
# 复用健康虚拟环境；旧坏环境完整改名备份后重建，不删除原目录。
jobs_python_prepare_venv() {
  emulate -L zsh
  local supplied="${1:-}" minimum="${2:-}" maximum="${3:-}" environment candidate probe_result backup suffix=0
  _jobs_python_validate_arguments "$minimum" python "${maximum:-}" || return 1
  environment="$(_jobs_python_validate_venv_path "$supplied")" || return 1
  candidate="$environment/bin/python"
  if [[ -d "$environment" ]] &&
     probe_result="$(_jobs_python_probe "$candidate" "$minimum" "$maximum" "$environment" venv 2>&1)" &&
     [[ "$probe_result" == JOBS_PYTHON_OK\|* ]]; then
    _jobs_python_note "✔ 复用虚拟环境：$environment"
    return 0
  fi
  if ! _jobs_python_has_authorization; then
    _jobs_python_note "✖ 虚拟环境缺失或不健康，需要终端确认后准备：$environment"
    return 1
  fi
  if [[ -z "${JOBS_PYTHON_BIN:-}" || ! -x "$JOBS_PYTHON_BIN" ||
        "${parameters[_JOBS_PYTHON_SELECTED_PROCESS]:-}" == *export* ||
        "${parameters[_JOBS_PYTHON_SELECTED_BIN]:-}" == *export* ||
        "${parameters[_JOBS_PYTHON_SELECTED_TREE]:-}" == *export* ||
        "${_JOBS_PYTHON_SELECTED_PROCESS:-}" != "$(_jobs_python_process_token)" ||
        "${_JOBS_PYTHON_SELECTED_BIN:-}" != "$JOBS_PYTHON_BIN" ]]; then
    _jobs_python_note '✖ 尚未选定健康 Homebrew Python，请先调用 jobs_python_ensure。'
    return 1
  fi
  if ! _jobs_python_probe "$JOBS_PYTHON_BIN" "$minimum" "$maximum" "$_JOBS_PYTHON_SELECTED_TREE" runtime >/dev/null 2>&1; then
    _jobs_python_note '✖ 已选择的 Homebrew Python 不满足虚拟环境版本要求，停止。'
    return 1
  fi
  if [[ -d "$environment" ]]; then
    _jobs_python_confirm_required "修复旧或损坏的虚拟环境 $environment（完整改名备份）" || return 1
    backup="$environment.backup.$(/bin/date '+%Y%m%d-%H%M%S').$$"
    while [[ -e "$backup" || -L "$backup" ]]; do
      (( suffix += 1 ))
      backup="$environment.backup.$(/bin/date '+%Y%m%d-%H%M%S').$$.$suffix"
    done
    if ! mv -- "$environment" "$backup"; then
      _jobs_python_note "✖ 原虚拟环境备份失败，停止：$environment"
      return 1
    fi
    _jobs_python_note "ℹ 原虚拟环境已完整保留：$backup"
  fi
  if ! PYTHONDONTWRITEBYTECODE=1 "$JOBS_PYTHON_BIN" -m venv "$environment"; then
    _jobs_python_note "✖ 虚拟环境创建失败，停止；备份保持原状：${backup:-无旧环境}"
    return 1
  fi
  if ! probe_result="$(_jobs_python_probe "$candidate" "$minimum" "$maximum" "$environment" venv 2>&1)" ||
     [[ "$probe_result" != JOBS_PYTHON_OK\|* ]]; then
    _jobs_python_note "✖ 虚拟环境创建后复检失败，停止：$environment"
    return 1
  fi
  _jobs_python_note "✔ 虚拟环境已就绪：$environment"
}
# <<< Jobs embedded Python runtime <<<

# 先复用已有虚拟环境，确定缺失后才向上准备 Python。
tts_prepare_venv() {
  local supplied="$1" minimum=3.10 maximum=3.13 candidate tree minor found=0
  local -a names=(python3)
  supplied="$(_jobs_python_validate_venv_path "$supplied")" || return $?
  if ! _jobs_python_probe "$supplied/bin/python" "$minimum" "$maximum" "$supplied" venv >/dev/null 2>&1; then
    _jobs_python_confirm_required "检查 $supplied 所需的兼容 Python。" || return $?
    for (( minor = ${maximum#*.} - 1; minor >= ${minimum#*.}; minor-- )); do
      names+=("python${minimum%.*}.$minor")
    done
    for candidate in "${(@f)$(whence -pa "${names[@]}")}"; do
      tree="${candidate:A:h}"
      if _jobs_python_probe "$candidate" "$minimum" "$maximum" "$tree" runtime >/dev/null 2>&1; then
        typeset -gx JOBS_PYTHON_BIN="$candidate"
        typeset -g +x _JOBS_PYTHON_SELECTED_PROCESS="$(_jobs_python_process_token)"
        typeset -g +x _JOBS_PYTHON_SELECTED_BIN="$candidate"
        typeset -g +x _JOBS_PYTHON_SELECTED_TREE="$tree"
        found=1
        break
      fi
    done
    (( found )) || jobs_python_ensure "$minimum" "" "$maximum" || return $?
  fi
  jobs_python_prepare_venv "$supplied" "$minimum" "$maximum"
}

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

SUPERTONIC_VENV_DIR="${SUPERTONIC_VENV_DIR:-${HOME}/Desktop/supertonic-venv}"
SUPERTONIC_HOST="${SUPERTONIC_HOST:-127.0.0.1}"
SUPERTONIC_PORT="${SUPERTONIC_PORT:-7788}"
SUPERTONIC_VOICE="${SUPERTONIC_VOICE:-M1}"
SUPERTONIC_LANG="${SUPERTONIC_LANG:-auto}"
SUPERTONIC_STEPS="${SUPERTONIC_STEPS:-8}"
SUPERTONIC_SPEED="${SUPERTONIC_SPEED:-1.0}"
SUPERTONIC_OUTPUT_DIR="${SUPERTONIC_OUTPUT_DIR:-${SCRIPT_DIR}/outputs}"
SUPERTONIC_ZH_ENGINE="${SUPERTONIC_ZH_ENGINE:-say}"
SUPERTONIC_ZH_VOICE="${SUPERTONIC_ZH_VOICE:-}"
SUPERTONIC_ZH_RATE="${SUPERTONIC_ZH_RATE:-200}"

MOSS_TTS_NANO_HOME="${MOSS_TTS_NANO_HOME:-${HOME}/Desktop/MOSS-TTS-Nano}"
MOSS_TTS_NANO_VENV_DIR="${MOSS_TTS_NANO_VENV_DIR:-${HOME}/Desktop/moss-tts-nano-venv}"
MOSS_TTS_NANO_BACKEND="${MOSS_TTS_NANO_BACKEND:-onnx}"
MOSS_TTS_NANO_EXECUTION_PROVIDER="${MOSS_TTS_NANO_EXECUTION_PROVIDER:-cpu}"
MOSS_TTS_NANO_PROMPT_SPEECH="${MOSS_TTS_NANO_PROMPT_SPEECH:-${MOSS_TTS_NANO_HOME}/assets/audio/zh_1.wav}"
MOSS_TTS_NANO_OUTPUT_DIR="${MOSS_TTS_NANO_OUTPUT_DIR:-${SCRIPT_DIR}/outputs}"
MOSS_TTS_NANO_REPO_URL="${MOSS_TTS_NANO_REPO_URL:-https://github.com/OpenMOSS/MOSS-TTS-Nano.git}"
MOSS_TTS_NANO_SKIP_INSTALL="${MOSS_TTS_NANO_SKIP_INSTALL:-0}"

VOXCPM_VENV_DIR="${VOXCPM_VENV_DIR:-${HOME}/Desktop/voxcpm-venv}"
VOXCPM_OUTPUT_DIR="${VOXCPM_OUTPUT_DIR:-${SCRIPT_DIR}/outputs}"
VOXCPM_DEVICE="${VOXCPM_DEVICE:-auto}"
VOXCPM_CONTROL="${VOXCPM_CONTROL:-}"
VOXCPM_REFERENCE_AUDIO="${VOXCPM_REFERENCE_AUDIO:-}"
VOXCPM_PROMPT_AUDIO="${VOXCPM_PROMPT_AUDIO:-}"
VOXCPM_PROMPT_TEXT="${VOXCPM_PROMPT_TEXT:-}"
VOXCPM_DENOISE="${VOXCPM_DENOISE:-0}"
VOXCPM_NO_OPTIMIZE="${VOXCPM_NO_OPTIMIZE:-1}"
VOXCPM_HF_ENDPOINT="${VOXCPM_HF_ENDPOINT:-}"
VOXCPM_SKIP_INSTALL="${VOXCPM_SKIP_INSTALL:-0}"
TTS_ENGINE="${TTS_ENGINE:-}"
FZF_BIN="${FZF_BIN:-}"
TTS_SELECTED_ENGINE=""

SERVER_URL="http://${SUPERTONIC_HOST}:${SUPERTONIC_PORT}"
SERVER_LOG="/tmp/${SCRIPT_BASENAME}.server.log"
SERVER_PID_FILE="/tmp/${SCRIPT_BASENAME}.server.pid"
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
# ---------- 通用交互 ----------
# 验证引擎选择器的过滤能力，跳过损坏路径。
find_fzf_bin() {
  local candidate selection prefix
  local -a candidates=("${FZF_BIN:-}" "${(@f)$(whence -pa fzf)}")
  for prefix in "${JOBS_HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}"; do
    [[ -n "$prefix" ]] || continue
    candidates+=("$prefix/bin/fzf" "$prefix/opt/fzf/bin/fzf")
  done
  for candidate in "${candidates[@]}"; do
    [[ -x "$candidate" ]] && "$candidate" --version >/dev/null 2>&1 || continue
    selection="$(print -r -- jobs-tts | FZF_DEFAULT_OPTS= FZF_DEFAULT_OPTS_FILE= "$candidate" --filter=jobs-tts)" || continue
    [[ "$selection" == jobs-tts ]] || continue
    FZF_BIN="$candidate"
    return 0
  done
  return 1
}

ensure_fzf_for_engine_menu() {
  local action=install
  find_fzf_bin && return 0
  _jobs_python_confirm_required 'fzf 未就绪，准备本轮 TTS 引擎选择器。' || return $?
  _jobs_python_prepare_brew || return $?
  find_fzf_bin && return 0
  if HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" list --formula fzf >/dev/null 2>&1; then
    action=reinstall
  fi
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 \
    jobs_brew_via_route "$JOBS_HOMEBREW_BIN" "$action" --formula fzf || return $?
  rehash
  find_fzf_bin
}
# 收集并校验用户输入，决定后续执行路径。
select_tts_engine() {
  local selected=""
  local selected_engine=""
  local selector_status=0

  if [[ -n "${TTS_ENGINE:-}" ]]; then
    case "$TTS_ENGINE" in
      moss|moss-tts|moss-tts-nano|MOSS|MOSS-TTS|MOSS-TTS-Nano) TTS_SELECTED_ENGINE="moss"; return 0 ;;
      voxcpm|voxcpm2|vox|VoxCPM|VoxCPM2|VOX) TTS_SELECTED_ENGINE="voxcpm"; return 0 ;;
      supertonic|Supertonic|st|ST) TTS_SELECTED_ENGINE="supertonic"; return 0 ;;
    esac
  fi

  ensure_fzf_for_engine_menu || selector_status=$?
  case "$selector_status" in
    0) ;;
    129|130|143) return "$selector_status" ;;
    *)
      error_echo 'fzf 选择器未通过复检，无法选择朗读引擎。'
      return "$selector_status"
      ;;
  esac
  engine_menu_shown=1
  selected="$(cat <<'ENGINE_MENU_EOF' | FZF_DEFAULT_OPTS= FZF_DEFAULT_OPTS_FILE= "$FZF_BIN" \
      --delimiter=$'\t' \
      --with-nth=2,3 \
      --prompt='TTS Engine > ' \
      --height=45% \
      --border \
      --no-sort \
      --layout=reverse \
      --header=$'选择本次朗读引擎：Enter 确认，Esc 取消。可输入 moss / voxcpm / supertonic 快速过滤。每行已写明优势和劣势。'
moss	MOSS-TTS-Nano	优势：CPU 友好、中文/中英混读、长文本；劣势：音质/表现力弱于 VoxCPM2
voxcpm	VoxCPM2	优势：30 语言、48kHz、声音设计/克隆；劣势：2B 大模型，首次下载大，CPU 慢
supertonic	Supertonic	优势：轻量稳定、启动快、英文/日韩；劣势：无官方中文，中文走 macOS say
ENGINE_MENU_EOF
)"
  [[ -n "$selected" ]] || return 130
  selected_engine="${selected%%$'\t'*}"
  case "$selected_engine" in
    moss|voxcpm|supertonic) TTS_SELECTED_ENGINE="$selected_engine" ;;
    *) return 1 ;;
  esac
}
# 引擎由参数固定时直接保留原输入；交互选择时可回到引擎页。
confirm_tts_engine() {
  local answer=""
  if (( engine_menu_shown )); then
    jobs_read_config_answer '👉 按回车进入朗读；← 返回引擎选择；Ctrl+C 取消：'
  else
    jobs_list_intro_read -r "?$(jobs_prompt_render '👉 按回车进入朗读；按 Ctrl+C 取消：')" _
  fi
}
# 封装 print_engine_banner 对应的独立处理逻辑。
print_engine_banner() {
  local engine="$1"
  echo ""
  case "$engine" in
    moss)
      highlight_echo "已选择：MOSS-TTS-Nano（CPU 友好 / 中文增强 / 长文本）"
      ;;
    voxcpm)
      highlight_echo "已选择：VoxCPM2（高质量 / 声音设计 / 声音克隆）"
      ;;
    supertonic)
      highlight_echo "已选择：Supertonic（轻量稳定 / 原有逻辑）"
      ;;
  esac
  echo ""
}
# 展示脚本用途和影响范围，并在执行前等待用户确认。
show_readme_and_wait() {
  clear
  highlight_echo "==================== 【MacOS】🔊Supertonic 本地朗读 ====================" | jobs_intro_style title
  color_echo "用途：输入文本，调用本机 TTS 生成语音并立即播放。" | jobs_intro_style body
  echo "" | jobs_intro_style body
  info_echo "Supertonic 服务：${SERVER_URL}" | jobs_intro_style body
  info_echo "默认虚拟环境：${SUPERTONIC_VENV_DIR}" | jobs_intro_style body
  info_echo "英文等支持语言：走 Supertonic" | jobs_intro_style body
  info_echo "中文：默认走 macOS say，避免 Supertonic 中文发音错误" | jobs_intro_style body
  echo "" | jobs_intro_style body
  note_echo "常用输入：" | jobs_intro_style title
  gray_echo "  直接输入文本            立即朗读，例如：fuck / 你好" | jobs_intro_style body
  gray_echo "  :zh-voices              查看本机中文语音" | jobs_intro_style body
  gray_echo "  :zh-voice Tingting      指定中文语音" | jobs_intro_style body
  gray_echo "  :zh-rate 200            指定中文语速" | jobs_intro_style body
  gray_echo "  :zh-engine say          中文走 macOS say，默认推荐" | jobs_intro_style body
  gray_echo "  :zh-engine supertonic   中文也强制走 Supertonic，不推荐" | jobs_intro_style body
  gray_echo "  :voice F1               切换 Supertonic 声音" | jobs_intro_style body
  gray_echo "  :lang en                切换 Supertonic 语言" | jobs_intro_style body
  gray_echo "  :docs                   打开本地接口文档" | jobs_intro_style body
  gray_echo "  :stop                   停止本脚本启动的后台服务" | jobs_intro_style body
  gray_echo "  :quit                   退出" | jobs_intro_style body
  echo "" | jobs_intro_style body
  warn_echo "说明：Supertonic 当前没有 zh 中文模型；中文默认交给 macOS say。" | jobs_intro_style body
  gray_echo "日志：${LOG_FILE}" | jobs_intro_style body
  highlight_echo "=======================================================================" | jobs_intro_style title
  echo "" | jobs_intro_style body
  confirm_tts_engine
}
# 封装 strip_outer_quotes 对应的独立处理逻辑。
strip_outer_quotes() {
  local value="$1"
  value="${value%$'\r'}"
  value="${value%$'\n'}"
  value="${value#\"}"
  value="${value%\"}"
  value="${value#\'}"
  value="${value%\'}"
  print -r -- "$value"
}
# 封装 python_bin 对应的独立处理逻辑。
python_bin() {
  print -r -- "${SUPERTONIC_VENV_DIR}/bin/python"
}
# 封装 supertonic_bin 对应的独立处理逻辑。
supertonic_bin() {
  print -r -- "${SUPERTONIC_VENV_DIR}/bin/supertonic"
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
  printf '下载出口 %s · %s\n' "$region" "${JOBS_PACKAGE_SOURCE:-未取得有效样本，沿用原配置}" | jobs_url_stream >&2
}
# 先检查进程与 pip 配置，不向备用源发送私有包名。
jobs_pip_run() (
  local settings
  if [ -z "${PIP_INDEX_URL+x}${PIP_EXTRA_INDEX_URL+x}${PIP_NO_INDEX+x}${PIP_FIND_LINKS+x}${PIP_CONFIG_FILE+x}${PIP_PROXY+x}" ] &&
     settings="$("$1" -I -B -m pip config list 2>/dev/null)" &&
     ! printf '%s\n' "$settings" | LC_ALL=C grep -Ei '(index-url|no-index|find-links|proxy|trusted-host)=' >/dev/null; then
    jobs_package_source https://pypi.org/simple https://pypi.tuna.tsinghua.edu.cn/simple 'pip/' || return $?
    if [ -n "$JOBS_PACKAGE_SOURCE" ]; then export PIP_INDEX_URL="$JOBS_PACKAGE_SOURCE"; fi
  fi
  "$@"
)

# 在已验证的虚拟环境内安装软件包；损坏且有安装记录时执行实际重装。
tts_pip_install() {
  local py="$1" distribution="$2" requirement="$3"
  local -a options=()
  if "$py" -I -m pip show "$distribution" >/dev/null 2>&1; then
    options=(--force-reinstall)
  fi
  jobs_pip_run "$py" -I -m pip install "${options[@]}" "$requirement" >> "$LOG_FILE" 2>&1
}

supertonic_healthy() {
  local py="$(python_bin)" st="$(supertonic_bin)"
  [[ -x "$st" ]] && "$py" -I -c 'import supertonic' >/dev/null 2>&1 &&
    "$st" serve --help </dev/null >/dev/null 2>&1
}

ensure_environment() {
  /usr/bin/curl --version >/dev/null 2>&1 || {
    error_echo '系统 curl 无法运行，不能调用本地 Supertonic 服务。'
    return 1
  }
  tts_prepare_venv "$SUPERTONIC_VENV_DIR" || return $?
  if ! supertonic_healthy; then
    note_echo '正在补齐 Supertonic 服务依赖。'
    tts_pip_install "$(python_bin)" supertonic 'supertonic[serve]' || {
      error_echo "Supertonic 准备失败。日志：$LOG_FILE"
      return 1
    }
    supertonic_healthy || {
      error_echo "Supertonic 安装后运行检查失败。日志：$LOG_FILE"
      return 1
    }
  fi
  success_echo "Supertonic 虚拟环境可用：$SUPERTONIC_VENV_DIR"
}
# ---------- 服务管理 ----------
is_server_alive() {
  /usr/bin/curl -fsS "${SERVER_URL}/docs" >/dev/null 2>&1
}
# 封装 start_server_if_needed 对应的独立处理逻辑。
start_server_if_needed() {
  if is_server_alive; then
    success_echo "本地 Supertonic 服务已可用：${SERVER_URL}"
    return 0
  fi

  local st="$(supertonic_bin)"
  if [[ ! -x "$st" ]]; then
    error_echo "未找到 supertonic 可执行文件：${st}"
    return 1
  fi

  note_echo "正在后台启动 Supertonic 服务：${SERVER_URL}"
  gray_echo "首次运行可能会下载模型，服务日志：${SERVER_LOG}"
  : > "$SERVER_LOG"

  nohup "$st" serve --host "$SUPERTONIC_HOST" --port "$SUPERTONIC_PORT" >> "$SERVER_LOG" 2>&1 &
  local pid="$!"
  print -r -- "$pid" > "$SERVER_PID_FILE"

  local i=0
  while (( i < 420 )); do
    if is_server_alive; then
      success_echo "Supertonic 服务启动成功：${SERVER_URL}"
      return 0
    fi
    sleep 1
    (( i++ ))
  done

  error_echo "Supertonic 服务启动超时。"
  if command -v lsof >/dev/null 2>&1; then
    gray_echo "端口占用情况："
    lsof -nP -iTCP:"$SUPERTONIC_PORT" -sTCP:LISTEN 2>/dev/null | tee -a "$LOG_FILE" || true
  fi
  gray_echo "最近服务日志："
  tail -n 80 "$SERVER_LOG" 2>/dev/null | tee -a "$LOG_FILE"
  return 1
}
# 封装 stop_started_server 对应的独立处理逻辑。
stop_started_server() {
  if [[ ! -f "$SERVER_PID_FILE" ]]; then
    warn_echo "未找到本脚本记录的服务 PID：${SERVER_PID_FILE}"
    return 0
  fi

  local pid="$(cat "$SERVER_PID_FILE" 2>/dev/null)"
  if [[ -z "$pid" ]]; then
    warn_echo "服务 PID 为空。"
    return 0
  fi

  if kill -0 "$pid" >/dev/null 2>&1; then
    kill "$pid" >/dev/null 2>&1 || true
    rm -f "$SERVER_PID_FILE"
    success_echo "已停止本脚本启动的 Supertonic 服务：PID ${pid}"
  else
    rm -f "$SERVER_PID_FILE"
    warn_echo "记录的服务进程已不存在：PID ${pid}"
  fi
}
# ---------- 中文 fallback ----------
contains_chinese() {
  local text="$1"
  local py="$(python_bin)"
  "$py" - "$text" <<'PY'
import re
import sys
print("yes" if re.search(r"[\u4e00-\u9fff]", sys.argv[1]) else "no")
PY
}
# 封装 list_macos_chinese_voices 对应的独立处理逻辑。
list_macos_chinese_voices() {
  if ! command -v say >/dev/null 2>&1; then
    error_echo "当前系统未找到 macOS say 命令。"
    return 1
  fi
  note_echo "本机可疑中文语音如下；如果为空，请去系统设置里下载中文朗读声音。"
  say -v '?' 2>/dev/null | grep -Ei 'zh_|chinese|mandarin|cantonese|tingting|mei-?jia|sin-?ji|yu-?shu|li-?mu' | tee -a "$LOG_FILE" || true
}
# 封装 pick_macos_chinese_voice 对应的独立处理逻辑。
pick_macos_chinese_voice() {
  if [[ -n "$SUPERTONIC_ZH_VOICE" ]]; then
    print -r -- "$SUPERTONIC_ZH_VOICE"
    return 0
  fi

  local voices
  voices="$(say -v '?' 2>/dev/null || true)"

  local preferred
  for preferred in Tingting Mei-Jia Meijia Sin-ji Sinji Yu-shu Yushu Li-mu Limu; do
    if print -r -- "$voices" | awk '{print $1}' | grep -Fxq "$preferred"; then
      print -r -- "$preferred"
      return 0
    fi
  done

  local detected
  detected="$(print -r -- "$voices" | awk 'BEGIN{IGNORECASE=1} /zh_|Chinese|Mandarin|Cantonese/ {print $1; exit}')"
  if [[ -n "$detected" ]]; then
    print -r -- "$detected"
    return 0
  fi

  return 1
}
# 封装 speak_chinese_with_macos_say 对应的独立处理逻辑。
speak_chinese_with_macos_say() {
  local raw_text="$1"
  local text="$(strip_outer_quotes "$raw_text")"

  if ! command -v say >/dev/null 2>&1; then
    error_echo "未找到 macOS say 命令，无法使用中文 fallback。"
    return 1
  fi

  local timestamp="$(date '+%Y%m%d_%H%M%S')"
  mkdir -p "$SUPERTONIC_OUTPUT_DIR"
  local output_file="${SUPERTONIC_OUTPUT_DIR}/macos_say_zh_${timestamp}.aiff"

  local voice=""
  voice="$(pick_macos_chinese_voice || true)"

  if [[ -n "$voice" ]]; then
    note_echo "检测到中文：使用 macOS say 朗读，voice=${voice} rate=${SUPERTONIC_ZH_RATE}"
    say -v "$voice" -r "$SUPERTONIC_ZH_RATE" -o "$output_file" "$text" >> "$LOG_FILE" 2>&1
  else
    warn_echo "未找到明确中文语音，使用 macOS 默认语音尝试朗读。"
    warn_echo "建议下载中文语音后执行 :zh-voices / :zh-voice。"
    say -r "$SUPERTONIC_ZH_RATE" -o "$output_file" "$text" >> "$LOG_FILE" 2>&1
  fi

  if [[ $? -ne 0 || ! -s "$output_file" ]]; then
    error_echo "macOS say 生成中文音频失败：${output_file}"
    return 1
  fi

  success_echo "中文语音已生成：${output_file}"

  if command -v afplay >/dev/null 2>&1; then
    afplay "$output_file"
  else
    open "$output_file"
  fi
}
# ---------- 语音生成 ----------
detect_lang() {
  local text="$1"
  local py="$(python_bin)"
  "$py" - "$text" <<'PY'
import re
import sys

text = sys.argv[1]
if re.search(r"[\u3040-\u30ff]", text):
    print("ja")
elif re.search(r"[\uac00-\ud7af]", text):
    print("ko")
elif re.search(r"[\u4e00-\u9fff]", text):
    print("na")
else:
    print("en")
PY
}
# 封装 build_payload 对应的独立处理逻辑。
build_payload() {
  local text="$1"
  local lang="$2"
  local py="$(python_bin)"
  "$py" - "$text" "$SUPERTONIC_VOICE" "$lang" "$SUPERTONIC_STEPS" "$SUPERTONIC_SPEED" <<'PY'
import json
import sys

text, voice, lang, steps, speed = sys.argv[1:6]
payload = {
    "text": text,
    "voice": voice,
    "lang": lang,
    "steps": int(steps),
    "speed": float(speed),
    "response_format": "wav",
}
print(json.dumps(payload, ensure_ascii=False))
PY
}
# 封装 speak_text 对应的独立处理逻辑。
speak_text() {
  local raw_text="$1"
  local text="$(strip_outer_quotes "$raw_text")"

  if [[ -z "$text" ]]; then
    warn_echo "空文本，已跳过。"
    return 0
  fi

  local has_chinese="$(contains_chinese "$text")"
  if [[ "$has_chinese" == "yes" && "$SUPERTONIC_ZH_ENGINE" == "say" ]]; then
    speak_chinese_with_macos_say "$text"
    return $?
  fi

  local lang="$SUPERTONIC_LANG"
  if [[ "$lang" == "auto" ]]; then
    lang="$(detect_lang "$text")"
  fi

  local timestamp="$(date '+%Y%m%d_%H%M%S')"
  mkdir -p "$SUPERTONIC_OUTPUT_DIR"
  local output_file="${SUPERTONIC_OUTPUT_DIR}/supertonic_${timestamp}.wav"
  local payload="$(build_payload "$text" "$lang")"

  note_echo "正在生成语音：voice=${SUPERTONIC_VOICE} lang=${lang} steps=${SUPERTONIC_STEPS} speed=${SUPERTONIC_SPEED}"

  /usr/bin/curl -fsS -X POST "${SERVER_URL}/v1/tts" \
    -H 'content-type: application/json' \
    -d "$payload" \
    -o "$output_file" >> "$LOG_FILE" 2>&1

  if [[ $? -ne 0 || ! -s "$output_file" ]]; then
    error_echo "语音生成失败：${output_file}"
    gray_echo "最近服务日志："
    tail -n 80 "$SERVER_LOG" 2>/dev/null | tee -a "$LOG_FILE"
    return 1
  fi

  success_echo "语音已生成：${output_file}"

  if command -v afplay >/dev/null 2>&1; then
    afplay "$output_file"
  else
    open "$output_file"
  fi
}
# ---------- MOSS-TTS-Nano 引擎 ----------
moss_python_bin() {
  print -r -- "${MOSS_TTS_NANO_VENV_DIR}/bin/python"
}
# 封装 moss_cli_bin 对应的独立处理逻辑。
moss_cli_bin() {
  print -r -- "${MOSS_TTS_NANO_VENV_DIR}/bin/moss-tts-nano"
}
# 已有仓库可直接复用，仅克隆路径需要 Git。
moss_prepare_git() {
  local candidate
  for candidate in "${(@f)$(whence -pa git)}" "$(/usr/bin/xcrun --find git 2>/dev/null)"; do
    if [[ -x "$candidate" ]] && "$candidate" --version >/dev/null 2>&1; then
      MOSS_GIT_BIN="$candidate"
      return 0
    fi
  done

  _jobs_python_prepare_brew || return $?
  local action=install
  if HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" list --formula git >/dev/null 2>&1; then
    action=reinstall
  fi
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 \
    jobs_brew_via_route "$JOBS_HOMEBREW_BIN" "$action" --formula git || return $?
  rehash
  MOSS_GIT_BIN="$JOBS_HOMEBREW_PREFIX/bin/git"
  [[ -x "$MOSS_GIT_BIN" ]] && "$MOSS_GIT_BIN" --version >/dev/null 2>&1
}

moss_install_or_repair_environment() {
  local py="$(moss_python_bin)" MOSS_GIT_BIN=''
  if [[ ! -f "$MOSS_TTS_NANO_HOME/pyproject.toml" ]]; then
    if [[ -e "$MOSS_TTS_NANO_HOME" || -L "$MOSS_TTS_NANO_HOME" ]]; then
      error_echo "已有目录缺少 MOSS-TTS-Nano 项目配置，保留：$MOSS_TTS_NANO_HOME"
      return 1
    fi
    moss_prepare_git || return $?
    mkdir -p -- "${MOSS_TTS_NANO_HOME:h}" || return $?
    note_echo "开始克隆 MOSS-TTS-Nano：$MOSS_TTS_NANO_HOME"
    "$MOSS_GIT_BIN" clone "$MOSS_TTS_NANO_REPO_URL" "$MOSS_TTS_NANO_HOME" >> "$LOG_FILE" 2>&1 || return $?
  fi
  note_echo "正在补齐 MOSS-TTS-Nano 的 Python 依赖。"
  if [[ -f "$MOSS_TTS_NANO_HOME/requirements.txt" ]]; then
    jobs_pip_run "$py" -I -m pip install -r "$MOSS_TTS_NANO_HOME/requirements.txt" >> "$LOG_FILE" 2>&1 || {
      error_echo "MOSS-TTS-Nano 依赖安装失败。若日志显示 pynini 缺少兼容构建，请核对所选环境的架构与上游支持。日志：$LOG_FILE"
      return 1
    }
  fi
  jobs_pip_run "$py" -I -m pip install --editable "$MOSS_TTS_NANO_HOME" >> "$LOG_FILE" 2>&1
}

moss_environment_healthy() {
  local cli="$(moss_cli_bin)"
  [[ -d "$MOSS_TTS_NANO_HOME" && -x "$cli" ]] && "$cli" --help </dev/null >/dev/null 2>&1
}

moss_ensure_environment() {
  if [[ "$MOSS_TTS_NANO_SKIP_INSTALL" == 1 ]]; then
    moss_environment_healthy || {
      error_echo 'MOSS-TTS-Nano 不可用，MOSS_TTS_NANO_SKIP_INSTALL=1 已禁用自动准备。'
      return 1
    }
  else
    tts_prepare_venv "$MOSS_TTS_NANO_VENV_DIR" || return $?
    if ! moss_environment_healthy; then
      moss_install_or_repair_environment || return $?
      moss_environment_healthy || {
        error_echo "MOSS-TTS-Nano 安装后运行检查失败。日志：$LOG_FILE"
        return 1
      }
    fi
  fi

  if [[ ! -f "$MOSS_TTS_NANO_PROMPT_SPEECH" ]]; then
    warn_echo "未找到 MOSS-TTS-Nano 参考音频：${MOSS_TTS_NANO_PROMPT_SPEECH}"
    gray_echo "脚本默认使用仓库内 assets/audio/zh_1.wav 作为 voice clone 参考音频。"
    gray_echo "可以通过 :prompt /path/to/your_voice.wav 或环境变量 MOSS_TTS_NANO_PROMPT_SPEECH 指定。"
  fi

  success_echo "MOSS-TTS-Nano 环境可用：${MOSS_TTS_NANO_HOME}"
}
# 封装 moss_detect_lang 对应的独立处理逻辑。
moss_detect_lang() {
  local text="$1"
  local py="$(moss_python_bin)"
  if [[ ! -x "$py" ]]; then
    py="$JOBS_PYTHON_BIN"
  fi
  "$py" - "$text" <<'MOSS_LANG_EOF'
import re, sys
text = sys.argv[1]
if re.search(r"[\u4e00-\u9fff]", text):
    print("zh")
elif re.search(r"[\u3040-\u30ff]", text):
    print("ja")
elif re.search(r"[\uac00-\ud7af]", text):
    print("ko")
else:
    print("en")
MOSS_LANG_EOF
}
# 封装 moss_speak_text 对应的独立处理逻辑。
moss_speak_text() {
  local raw_text="$1"
  local text="$(strip_outer_quotes "$raw_text")"

  if [[ -z "$text" ]]; then
    warn_echo "空文本，已跳过。"
    return 0
  fi

  local cli="$(moss_cli_bin)"
  if [[ ! -x "$cli" ]]; then
    error_echo "未找到 moss-tts-nano 命令：${cli}"
    return 1
  fi

  if [[ ! -f "$MOSS_TTS_NANO_PROMPT_SPEECH" ]]; then
    error_echo "未找到 MOSS-TTS-Nano 参考音频：${MOSS_TTS_NANO_PROMPT_SPEECH}"
    err_echo "请先执行：:prompt /path/to/your_voice.wav"
    return 1
  fi

  mkdir -p "$MOSS_TTS_NANO_OUTPUT_DIR" "$MOSS_TTS_NANO_HOME/generated_audio"
  local timestamp="$(date '+%Y%m%d_%H%M%S')"
  local default_output="${MOSS_TTS_NANO_HOME}/generated_audio/moss_tts_nano_output.wav"
  local output_file="${MOSS_TTS_NANO_OUTPUT_DIR}/moss_tts_nano_${timestamp}.wav"
  local detected_lang="$(moss_detect_lang "$text" 2>/dev/null || print -r -- auto)"

  note_echo "正在生成语音：engine=MOSS-TTS-Nano backend=${MOSS_TTS_NANO_BACKEND} provider=${MOSS_TTS_NANO_EXECUTION_PROVIDER} lang=${detected_lang}"
  gray_echo "参考音频：${MOSS_TTS_NANO_PROMPT_SPEECH}"
  gray_echo "首次运行会自动下载 ONNX 模型，耗时取决于网络。"

  rm -f "$default_output"

  local cmd=("$cli" generate --prompt-speech "$MOSS_TTS_NANO_PROMPT_SPEECH" --text "$text")
  if [[ -n "$MOSS_TTS_NANO_BACKEND" ]]; then
    cmd+=(--backend "$MOSS_TTS_NANO_BACKEND")
  fi
  if [[ "$MOSS_TTS_NANO_BACKEND" == "onnx" && -n "$MOSS_TTS_NANO_EXECUTION_PROVIDER" ]]; then
    cmd+=(--execution-provider "$MOSS_TTS_NANO_EXECUTION_PROVIDER")
  fi

  (cd "$MOSS_TTS_NANO_HOME" && "${cmd[@]}") >> "$LOG_FILE" 2>&1
  if [[ $? -ne 0 ]]; then
    error_echo "MOSS-TTS-Nano 语音生成失败。"
    gray_echo "最近日志："
    tail -n 120 "$LOG_FILE" 2>/dev/null | tee -a "$LOG_FILE"
    return 1
  fi

  if [[ ! -s "$default_output" ]]; then
    error_echo "未找到 MOSS-TTS-Nano 默认输出文件：${default_output}"
    gray_echo "请检查 CLI 是否变更了默认输出路径。日志：${LOG_FILE}"
    return 1
  fi

  cp -f "$default_output" "$output_file" || return 1
  success_echo "语音已生成：${output_file}"

  if command -v afplay >/dev/null 2>&1; then
    afplay "$output_file"
  else
    open "$output_file"
  fi
}
# 展示脚本用途和影响范围，并在执行前等待用户确认。
moss_show_readme_and_wait() {
  clear
  highlight_echo "==================== 【MacOS】🔊MOSS-TTS-Nano 本地朗读 ====================" | jobs_intro_style title
  color_echo "用途：输入文本，调用 MOSS-TTS-Nano 生成语音并立即播放。" | jobs_intro_style body
  echo "" | jobs_intro_style body
  info_echo "默认仓库目录：${MOSS_TTS_NANO_HOME}" | jobs_intro_style body
  info_echo "默认虚拟环境：${MOSS_TTS_NANO_VENV_DIR}" | jobs_intro_style body
  info_echo "默认后端：${MOSS_TTS_NANO_BACKEND} / ${MOSS_TTS_NANO_EXECUTION_PROVIDER}" | jobs_intro_style body
  info_echo "默认参考音频：${MOSS_TTS_NANO_PROMPT_SPEECH}" | jobs_intro_style body
  echo "" | jobs_intro_style body
  note_echo "常用输入：" | jobs_intro_style title
  gray_echo "  直接输入文本              立即朗读，例如：你好 / Hello" | jobs_intro_style body
  gray_echo "  :prompt /path/voice.wav   指定 MOSS 参考音频" | jobs_intro_style body
  gray_echo "  :backend onnx             使用 ONNX 后端，默认推荐" | jobs_intro_style body
  gray_echo "  :provider cpu             ONNX CPU 推理，默认推荐" | jobs_intro_style body
  gray_echo "  :config                   查看当前配置" | jobs_intro_style body
  gray_echo "  :quit                     退出" | jobs_intro_style body
  echo "" | jobs_intro_style body
  warn_echo "说明：MOSS-TTS-Nano 首次运行会下载模型；如果网络慢，需要等待。" | jobs_intro_style body
  gray_echo "日志：${LOG_FILE}" | jobs_intro_style body
  highlight_echo "==========================================================================" | jobs_intro_style title
  echo "" | jobs_intro_style body
  confirm_tts_engine
}
# 封装 moss_show_runtime_config 对应的独立处理逻辑。
moss_show_runtime_config() {
  echo ""
  highlight_echo "========================= MOSS-TTS-Nano 当前配置 ========================="
  gray_echo "仓库目录：${MOSS_TTS_NANO_HOME}"
  gray_echo "虚拟环境：${MOSS_TTS_NANO_VENV_DIR}"
  gray_echo "后端：${MOSS_TTS_NANO_BACKEND}"
  gray_echo "执行设备：${MOSS_TTS_NANO_EXECUTION_PROVIDER}"
  gray_echo "参考音频：${MOSS_TTS_NANO_PROMPT_SPEECH}"
  gray_echo "输出目录：${MOSS_TTS_NANO_OUTPUT_DIR}"
  gray_echo "日志：${LOG_FILE}"
  highlight_echo "========================================================================="
  echo ""
}
# 封装 moss_show_help 对应的独立处理逻辑。
moss_show_help() {
  cat <<'MOSS_HELP_EOF' | tee -a "$LOG_FILE" | jobs_prompt_filter
可用命令：
  直接输入文本              立即朗读
  :prompt /path/voice.wav   指定 voice clone 参考音频
  :backend onnx             切换后端，默认 onnx
  :provider cpu             切换 ONNX 执行设备，默认 cpu；可选 cuda
  :config                   查看当前配置
  :quit                     退出脚本
MOSS_HELP_EOF
}
# 封装 moss_interactive_loop 对应的独立处理逻辑。
moss_interactive_loop() {
  moss_show_runtime_config
  moss_show_help
  echo ""

  while true; do
    local input=""
    read -r "?$(jobs_prompt_render "🔊 请输入要朗读的文本（直接回车退出）： ")" input
    input="$(strip_outer_quotes "$input")"

    if [[ -z "$input" ]]; then
      success_echo "已退出朗读循环。"
      break
    fi

    case "$input" in
      ":quit"|":q"|":exit")
        success_echo "已退出朗读循环。"
        break
        ;;
      ":help")
        moss_show_help
        ;;
      ":config")
        moss_show_runtime_config
        ;;
      ":prompt "*)
        MOSS_TTS_NANO_PROMPT_SPEECH="${input#":prompt "}"
        success_echo "MOSS 参考音频已切换为：${MOSS_TTS_NANO_PROMPT_SPEECH}"
        ;;
      ":backend "*)
        MOSS_TTS_NANO_BACKEND="${input#":backend "}"
        success_echo "MOSS 后端已切换为：${MOSS_TTS_NANO_BACKEND}"
        ;;
      ":provider "*)
        MOSS_TTS_NANO_EXECUTION_PROVIDER="${input#":provider "}"
        success_echo "MOSS 执行设备已切换为：${MOSS_TTS_NANO_EXECUTION_PROVIDER}"
        ;;
      *)
        moss_speak_text "$input"
        ;;
    esac
    echo ""
  done
}
# 编排完整业务流程，复杂步骤继续下沉到职责明确的函数。
moss_main() {
  # 根据当前条件选择对应的执行分支。
  if [[ "$#" -gt 0 ]]; then
    # 检查当前步骤所需的环境、路径或输入条件。
    moss_ensure_environment || exit 1
    # 执行当前流程中的独立业务步骤：moss_speak_text。
    moss_speak_text "$*"
    # 执行当前流程中的独立业务步骤：return。
    return $?
  fi

  # 检查当前步骤所需的环境、路径或输入条件。
  moss_ensure_environment || exit 1
  # 执行当前流程中的独立业务步骤：moss_interactive_loop。
  moss_interactive_loop
}
# ---------- VoxCPM2 引擎 ----------
voxcpm_python_bin() {
  print -r -- "${VOXCPM_VENV_DIR}/bin/python"
}
# 封装 voxcpm_cli_bin 对应的独立处理逻辑。
voxcpm_cli_bin() {
  print -r -- "${VOXCPM_VENV_DIR}/bin/voxcpm"
}
voxcpm_environment_healthy() {
  local cli="$(voxcpm_cli_bin)" py="$(voxcpm_python_bin)"
  [[ -x "$cli" ]] && "$py" -I -c 'from voxcpm import VoxCPM' </dev/null >/dev/null 2>&1
}

voxcpm_ensure_environment() {
  if [[ "$VOXCPM_SKIP_INSTALL" == 1 ]]; then
    voxcpm_environment_healthy || {
      error_echo 'VoxCPM 不可用，VOXCPM_SKIP_INSTALL=1 已禁用自动准备。'
      return 1
    }
  else
    tts_prepare_venv "$VOXCPM_VENV_DIR" || return $?
    if ! voxcpm_environment_healthy; then
      if [[ -n "$VOXCPM_HF_ENDPOINT" ]]; then
        export HF_ENDPOINT="$VOXCPM_HF_ENDPOINT"
      fi
      note_echo '正在补齐 VoxCPM 的 Python 依赖。'
      tts_pip_install "$(voxcpm_python_bin)" voxcpm voxcpm || {
        error_echo "VoxCPM 准备失败。日志：$LOG_FILE"
        return 1
      }
      voxcpm_environment_healthy || {
        error_echo "VoxCPM 安装后导入检查失败。日志：$LOG_FILE"
        return 1
      }
    fi
  fi
  success_echo "VoxCPM 虚拟环境可用：$VOXCPM_VENV_DIR"
}
# 封装 voxcpm_speak_text 对应的独立处理逻辑。
voxcpm_speak_text() {
  local raw_text="$1"
  local text="$(strip_outer_quotes "$raw_text")"

  if [[ -z "$text" ]]; then
    warn_echo "空文本，已跳过。"
    return 0
  fi

  local cli="$(voxcpm_cli_bin)"
  if [[ ! -x "$cli" ]]; then
    error_echo "未找到 voxcpm 命令：${cli}"
    return 1
  fi

  if [[ -n "$VOXCPM_PROMPT_AUDIO" && -z "$VOXCPM_PROMPT_TEXT" ]]; then
    error_echo "已设置 VOXCPM_PROMPT_AUDIO，但未设置 VOXCPM_PROMPT_TEXT。Hi-Fi 克隆需要参考音频的逐字稿。"
    err_echo "请在交互里执行：:prompt-text 参考音频对应文本"
    return 1
  fi

  if [[ -n "$VOXCPM_REFERENCE_AUDIO" && ! -f "$VOXCPM_REFERENCE_AUDIO" ]]; then
    error_echo "VoxCPM 参考音频不存在：${VOXCPM_REFERENCE_AUDIO}"
    return 1
  fi

  if [[ -n "$VOXCPM_PROMPT_AUDIO" && ! -f "$VOXCPM_PROMPT_AUDIO" ]]; then
    error_echo "VoxCPM prompt 音频不存在：${VOXCPM_PROMPT_AUDIO}"
    return 1
  fi

  if [[ -n "$VOXCPM_HF_ENDPOINT" ]]; then
    export HF_ENDPOINT="$VOXCPM_HF_ENDPOINT"
  fi

  mkdir -p "$VOXCPM_OUTPUT_DIR"
  local timestamp="$(date '+%Y%m%d_%H%M%S')"
  local output_file="${VOXCPM_OUTPUT_DIR}/voxcpm_${timestamp}.wav"
  local cmd=()
  local mode="design"

  if [[ -n "$VOXCPM_PROMPT_AUDIO" ]]; then
    mode="clone"
    cmd=("$cli" clone --text "$text" --prompt-audio "$VOXCPM_PROMPT_AUDIO" --prompt-text "$VOXCPM_PROMPT_TEXT" --output "$output_file")
    [[ -n "$VOXCPM_REFERENCE_AUDIO" ]] && cmd+=(--reference-audio "$VOXCPM_REFERENCE_AUDIO")
    note_echo "正在生成语音：engine=VoxCPM2 mode=Hi-Fi Clone device=${VOXCPM_DEVICE}"
  elif [[ -n "$VOXCPM_REFERENCE_AUDIO" ]]; then
    mode="clone"
    cmd=("$cli" clone --text "$text" --reference-audio "$VOXCPM_REFERENCE_AUDIO" --output "$output_file")
    note_echo "正在生成语音：engine=VoxCPM2 mode=Clone device=${VOXCPM_DEVICE}"
  else
    cmd=("$cli" design --text "$text" --output "$output_file")
    [[ -n "$VOXCPM_CONTROL" ]] && cmd+=(--control "$VOXCPM_CONTROL")
    note_echo "正在生成语音：engine=VoxCPM2 mode=Design device=${VOXCPM_DEVICE}"
  fi

  [[ -n "$VOXCPM_DEVICE" ]] && cmd+=(--device "$VOXCPM_DEVICE")
  [[ "$VOXCPM_NO_OPTIMIZE" == "1" || "$VOXCPM_NO_OPTIMIZE" == "true" ]] && cmd+=(--no-optimize)
  [[ "$mode" == "clone" && ( "$VOXCPM_DENOISE" == "1" || "$VOXCPM_DENOISE" == "true" ) ]] && cmd+=(--denoise)

  gray_echo "输出文件：${output_file}"
  gray_echo "首次运行会自动下载 VoxCPM2 权重，体积较大；CPU 模式可能很慢，Apple Silicon 建议 device=mps。"

  "${cmd[@]}" >> "$LOG_FILE" 2>&1
  if [[ $? -ne 0 || ! -s "$output_file" ]]; then
    error_echo "VoxCPM 语音生成失败：${output_file}"
    gray_echo "最近日志："
    tail -n 160 "$LOG_FILE" 2>/dev/null | tee -a "$LOG_FILE"
    return 1
  fi

  success_echo "语音已生成：${output_file}"

  if command -v afplay >/dev/null 2>&1; then
    afplay "$output_file"
  else
    open "$output_file"
  fi
}
# 展示脚本用途和影响范围，并在执行前等待用户确认。
voxcpm_show_readme_and_wait() {
  clear
  highlight_echo "====================== 【MacOS】🔊VoxCPM2 本地朗读 ======================" | jobs_intro_style title
  color_echo "用途：高质量多语言 TTS、声音设计、参考音频克隆。" | jobs_intro_style body
  echo "" | jobs_intro_style body
  info_echo "默认虚拟环境：${VOXCPM_VENV_DIR}" | jobs_intro_style body
  info_echo "默认设备：${VOXCPM_DEVICE}（auto 会按 cuda → mps → cpu 选择）" | jobs_intro_style body
  info_echo "输出目录：${VOXCPM_OUTPUT_DIR}" | jobs_intro_style body
  echo "" | jobs_intro_style body
  note_echo "常用输入：" | jobs_intro_style title
  gray_echo "  直接输入文本                    立即朗读" | jobs_intro_style body
  gray_echo "  :device auto|mps|cpu|cuda       切换设备，Apple Silicon 推荐 mps" | jobs_intro_style body
  gray_echo "  :control 年轻女声，温柔甜美       设置声音设计提示词" | jobs_intro_style body
  gray_echo "  :reference /path/voice.wav      使用参考音频做声音克隆" | jobs_intro_style body
  gray_echo "  :prompt /path/voice.wav         Hi-Fi 克隆 prompt 音频，需要配合 :prompt-text" | jobs_intro_style body
  gray_echo "  :prompt-text 参考音频逐字稿       设置 Hi-Fi 克隆参考文本" | jobs_intro_style body
  gray_echo "  :denoise on|off                 克隆时是否对参考音频降噪" | jobs_intro_style body
  gray_echo "  :optimize on|off                控制 torch.compile；CPU/MPS 不稳时建议 off" | jobs_intro_style body
  gray_echo "  :hf-mirror on|off               设置 / 取消 HF_ENDPOINT=https://hf-mirror.com" | jobs_intro_style body
  gray_echo "  :config                         查看当前配置" | jobs_intro_style body
  gray_echo "  :quit                           退出" | jobs_intro_style body
  echo "" | jobs_intro_style body
  warn_echo "说明：VoxCPM2 质量强，但模型大；首次下载慢，CPU 推理慢。普通短文本/英文轻量朗读不要默认选它。" | jobs_intro_style body
  gray_echo "日志：${LOG_FILE}" | jobs_intro_style body
  highlight_echo "=======================================================================" | jobs_intro_style title
  echo "" | jobs_intro_style body
  confirm_tts_engine
}
# 封装 voxcpm_show_runtime_config 对应的独立处理逻辑。
voxcpm_show_runtime_config() {
  echo ""
  highlight_echo "============================ VoxCPM2 当前配置 ============================"
  gray_echo "虚拟环境：${VOXCPM_VENV_DIR}"
  gray_echo "设备：${VOXCPM_DEVICE}"
  gray_echo "声音设计提示：${VOXCPM_CONTROL:-未设置}"
  gray_echo "参考音频：${VOXCPM_REFERENCE_AUDIO:-未设置}"
  gray_echo "Prompt 音频：${VOXCPM_PROMPT_AUDIO:-未设置}"
  gray_echo "Prompt 文本：${VOXCPM_PROMPT_TEXT:-未设置}"
  gray_echo "降噪：${VOXCPM_DENOISE}"
  gray_echo "no-optimize：${VOXCPM_NO_OPTIMIZE}"
  gray_echo "HF_ENDPOINT：${HF_ENDPOINT:-${VOXCPM_HF_ENDPOINT:-未设置}}"
  gray_echo "输出目录：${VOXCPM_OUTPUT_DIR}"
  gray_echo "日志：${LOG_FILE}"
  highlight_echo "========================================================================="
  echo ""
}
# 封装 voxcpm_show_help 对应的独立处理逻辑。
voxcpm_show_help() {
  cat <<'VOXCPM_HELP_EOF' | tee -a "$LOG_FILE" | jobs_prompt_filter
可用命令：
  直接输入文本                    立即朗读
  :device auto|mps|cpu|cuda       切换设备
  :control 文本                   设置声音设计提示词；清空用 :control off
  :reference /path/voice.wav      设置参考音频；清空用 :reference off
  :prompt /path/voice.wav         设置 Hi-Fi 克隆 prompt 音频；清空用 :prompt off
  :prompt-text 文本               设置 Hi-Fi 克隆 prompt 文本；清空用 :prompt-text off
  :denoise on|off                 克隆时是否启用参考音频降噪
  :optimize on|off                on=允许优化；off=传入 --no-optimize
  :hf-mirror on|off               on=HF_ENDPOINT=https://hf-mirror.com
  :config                         查看当前配置
  :quit                           退出脚本
VOXCPM_HELP_EOF
}
# 封装 voxcpm_interactive_loop 对应的独立处理逻辑。
voxcpm_interactive_loop() {
  voxcpm_show_runtime_config
  voxcpm_show_help
  echo ""

  while true; do
    local input=""
    read -r "?$(jobs_prompt_render "🔊 请输入要朗读的文本（直接回车退出）： ")" input
    input="$(strip_outer_quotes "$input")"

    if [[ -z "$input" ]]; then
      success_echo "已退出朗读循环。"
      break
    fi

    case "$input" in
      ":quit"|":q"|":exit")
        success_echo "已退出朗读循环。"
        break
        ;;
      ":help")
        voxcpm_show_help
        ;;
      ":config")
        voxcpm_show_runtime_config
        ;;
      ":device "*)
        VOXCPM_DEVICE="${input#":device "}"
        success_echo "VoxCPM 设备已切换为：${VOXCPM_DEVICE}"
        ;;
      ":control off")
        VOXCPM_CONTROL=""
        success_echo "VoxCPM 声音设计提示已清空。"
        ;;
      ":control "*)
        VOXCPM_CONTROL="${input#":control "}"
        success_echo "VoxCPM 声音设计提示已设置为：${VOXCPM_CONTROL}"
        ;;
      ":reference off")
        VOXCPM_REFERENCE_AUDIO=""
        success_echo "VoxCPM 参考音频已清空。"
        ;;
      ":reference "*)
        VOXCPM_REFERENCE_AUDIO="${input#":reference "}"
        success_echo "VoxCPM 参考音频已切换为：${VOXCPM_REFERENCE_AUDIO}"
        ;;
      ":prompt off")
        VOXCPM_PROMPT_AUDIO=""
        success_echo "VoxCPM prompt 音频已清空。"
        ;;
      ":prompt "*)
        VOXCPM_PROMPT_AUDIO="${input#":prompt "}"
        success_echo "VoxCPM prompt 音频已切换为：${VOXCPM_PROMPT_AUDIO}"
        ;;
      ":prompt-text off")
        VOXCPM_PROMPT_TEXT=""
        success_echo "VoxCPM prompt 文本已清空。"
        ;;
      ":prompt-text "*)
        VOXCPM_PROMPT_TEXT="${input#":prompt-text "}"
        success_echo "VoxCPM prompt 文本已设置。"
        ;;
      ":denoise on")
        VOXCPM_DENOISE="1"
        success_echo "VoxCPM 降噪已开启。"
        ;;
      ":denoise off")
        VOXCPM_DENOISE="0"
        success_echo "VoxCPM 降噪已关闭。"
        ;;
      ":optimize on")
        VOXCPM_NO_OPTIMIZE="0"
        success_echo "VoxCPM 优化已开启。"
        ;;
      ":optimize off")
        VOXCPM_NO_OPTIMIZE="1"
        success_echo "VoxCPM 优化已关闭，将传入 --no-optimize。"
        ;;
      ":hf-mirror on")
        VOXCPM_HF_ENDPOINT="https://hf-mirror.com"
        export HF_ENDPOINT="$VOXCPM_HF_ENDPOINT"
        success_echo "已设置 HF_ENDPOINT=${VOXCPM_HF_ENDPOINT}"
        ;;
      ":hf-mirror off")
        VOXCPM_HF_ENDPOINT=""
        unset HF_ENDPOINT
        success_echo "已取消 HF_ENDPOINT。"
        ;;
      *)
        voxcpm_speak_text "$input"
        ;;
    esac
    echo ""
  done
}
# 编排完整业务流程，复杂步骤继续下沉到职责明确的函数。
voxcpm_main() {
  # 根据当前条件选择对应的执行分支。
  if [[ "$#" -gt 0 ]]; then
    # 检查当前步骤所需的环境、路径或输入条件。
    voxcpm_ensure_environment || exit 1
    # 执行当前流程中的独立业务步骤：voxcpm_speak_text。
    voxcpm_speak_text "$*"
    # 执行当前流程中的独立业务步骤：return。
    return $?
  fi

  # 检查当前步骤所需的环境、路径或输入条件。
  voxcpm_ensure_environment || exit 1
  # 执行当前流程中的独立业务步骤：voxcpm_interactive_loop。
  voxcpm_interactive_loop
}
# ---------- 菜单与交互 ----------
show_supported_languages() {
  cat <<'EOF' | tee -a "$LOG_FILE" | jobs_prompt_filter
支持语言代码：
  en 英语    ko 韩语    ja 日语    ar 阿拉伯语
  bg 保加利亚语 cs 捷克语 da 丹麦语 de 德语
  el 希腊语  es 西班牙语 et 爱沙尼亚语 fi 芬兰语
  fr 法语    hi 印地语 hr 克罗地亚语 hu 匈牙利语
  id 印尼语  it 意大利语 lt 立陶宛语 lv 拉脱维亚语
  nl 荷兰语  pl 波兰语 pt 葡萄牙语 ro 罗马尼亚语
  ru 俄语    sk 斯洛伐克语 sl 斯洛文尼亚语 sv 瑞典语
  tr 土耳其语 uk 乌克兰语 vi 越南语
  na 未知 / fallback

注意：官方公开语言列表没有 zh / 中文。中文建议用 auto 或 na，但效果不保证。
EOF
}
# 封装 show_runtime_config 对应的独立处理逻辑。
show_runtime_config() {
  echo ""
  highlight_echo "============================== 当前配置 =============================="
  gray_echo "虚拟环境：${SUPERTONIC_VENV_DIR}"
  gray_echo "服务地址：${SERVER_URL}"
  gray_echo "声音角色：${SUPERTONIC_VOICE}"
  gray_echo "语言模式：${SUPERTONIC_LANG}"
  gray_echo "推理步数：${SUPERTONIC_STEPS}"
  gray_echo "语速倍数：${SUPERTONIC_SPEED}"
  gray_echo "输出目录：${SUPERTONIC_OUTPUT_DIR}"
  gray_echo "中文引擎：${SUPERTONIC_ZH_ENGINE}"
  gray_echo "中文语音：${SUPERTONIC_ZH_VOICE:-自动选择}"
  gray_echo "中文语速：${SUPERTONIC_ZH_RATE}"
  gray_echo "主日志：${LOG_FILE}"
  gray_echo "服务日志：${SERVER_LOG}"
  highlight_echo "======================================================================="
  echo ""
}
# 封装 show_help 对应的独立处理逻辑。
show_help() {
  cat <<'EOF' | tee -a "$LOG_FILE" | jobs_prompt_filter
可用命令：
  直接输入文本        立即朗读，例如：fuck
  :lang en           切换语言，例如 en / ja / ko / es / na / auto
  :voice F1          切换声音，内置 M1-M5、F1-F5
  :speed 1.2         切换语速，建议 0.7-2.0
  :steps 10          切换质量步数，建议 5-12，越大越慢
  :list              查看官方支持的语言代码
  :docs              打开本地接口文档
  :config            查看当前配置
  :stop              停止本脚本启动的后台服务
  :quit              退出
EOF
}
# 封装 interactive_loop 对应的独立处理逻辑。
interactive_loop() {
  show_runtime_config
  show_help
  echo ""

  while true; do
    local input=""
    read -r "?$(jobs_prompt_render "🔊 请输入要朗读的文本（直接回车退出）： ")" input
    input="$(strip_outer_quotes "$input")"

    if [[ -z "$input" ]]; then
      success_echo "已退出朗读循环。"
      break
    fi

    case "$input" in
      ":quit"|":q"|":exit")
        success_echo "已退出朗读循环。"
        break
        ;;
      ":help")
        show_help
        ;;
      ":list")
        show_supported_languages
        ;;
      ":docs")
        open "${SERVER_URL}/docs"
        ;;
      ":config")
        show_runtime_config
        ;;
      ":stop")
        stop_started_server
        ;;
      ":lang "*)
        SUPERTONIC_LANG="${input#":lang "}"
        success_echo "语言已切换为：${SUPERTONIC_LANG}"
        ;;
      ":zh-engine "*)
        SUPERTONIC_ZH_ENGINE="${input#":zh-engine "}"
        success_echo "中文引擎已切换为：${SUPERTONIC_ZH_ENGINE}"
        ;;
      ":zh-voices")
        list_macos_chinese_voices
        ;;
      ":zh-voice "*)
        SUPERTONIC_ZH_VOICE="${input#":zh-voice "}"
        success_echo "中文语音已切换为：${SUPERTONIC_ZH_VOICE}"
        ;;
      ":zh-rate "*)
        SUPERTONIC_ZH_RATE="${input#":zh-rate "}"
        success_echo "中文语速已切换为：${SUPERTONIC_ZH_RATE}"
        ;;
      ":voice "*)
        SUPERTONIC_VOICE="${input#":voice "}"
        success_echo "声音已切换为：${SUPERTONIC_VOICE}"
        ;;
      ":speed "*)
        SUPERTONIC_SPEED="${input#":speed "}"
        success_echo "语速已切换为：${SUPERTONIC_SPEED}"
        ;;
      ":steps "*)
        SUPERTONIC_STEPS="${input#":steps "}"
        success_echo "步数已切换为：${SUPERTONIC_STEPS}"
        ;;
      *)
        speak_text "$input"
        ;;
    esac
    echo ""
  done
}
# 编排完整业务流程，复杂步骤继续下沉到职责明确的函数。
supertonic_main() {
  # 根据当前条件选择对应的执行分支。
  if [[ "$#" -gt 0 ]]; then
    # 检查当前步骤所需的环境、路径或输入条件。
    ensure_environment || exit 1
    # 执行当前流程中的独立业务步骤：start_server_if_needed。
    start_server_if_needed || exit 1
    # 执行当前流程中的独立业务步骤：speak_text。
    speak_text "$*"
    # 执行当前流程中的独立业务步骤：return。
    return $?
  fi

  # 检查当前步骤所需的环境、路径或输入条件。
  ensure_environment || exit 1
  # 执行当前流程中的独立业务步骤：start_server_if_needed。
  start_server_if_needed || exit 1
  # 执行当前流程中的独立业务步骤：interactive_loop。
  interactive_loop
}
# 封装 parse_engine_args 对应的独立处理逻辑。
parse_engine_args() {
  local next_is_engine="false"
  local arg=""

  for arg in "$@"; do
    if [[ "$next_is_engine" == "true" ]]; then
      TTS_ENGINE="$arg"
      next_is_engine="false"
      continue
    fi

    case "$arg" in
      --engine)
        next_is_engine="true"
        ;;
      --engine=*)
        TTS_ENGINE="${arg#--engine=}"
        ;;
      --moss|--moss-tts|--moss-tts-nano)
        TTS_ENGINE="moss"
        ;;
      --voxcpm|--voxcpm2|--vox)
        TTS_ENGINE="voxcpm"
        ;;
      --supertonic)
        TTS_ENGINE="supertonic"
        ;;
      *)
        args+=("$arg")
        ;;
    esac
  done

  return 0
}
# 打印脚本内置自述，并按运行入口决定是否等待用户确认。
show_script_intro_and_wait() {
  print -r -- '============================== 脚本内置自述 ==============================' | jobs_intro_style title
  print -r -- "依赖准备：选择引擎后复用健康的 Python 环境，只有确实缺失时才补齐对应运行时和包。" | jobs_intro_style body
  print -r -- '脚本名称：【MacOS】tts.command' | jobs_intro_style title
  print -r -- '核心用途：执行“tts”对应的自动化任务。' | jobs_intro_style body
  print -r -- '影响范围：可能修改当前项目、用户环境或脚本指定的目标。' | jobs_intro_style body
  print -r -- '取消方式：确认前按 Ctrl+C 终止，不会继续执行后续业务。' | jobs_intro_style body
  print -r -- '============================================================================' | jobs_intro_style title
  if [[ ! -t 0 ]]; then
    print -u2 -r -- '当前没有可交互输入，请在终端中重新运行。'
    exit 1
  fi
  jobs_list_intro_read -r "?$(jobs_prompt_render "👉 已了解脚本用途与影响，按回车继续；按 Ctrl+C 取消：")" _ || exit 1
}
# 执行入口下沉后的完整业务流程和控制逻辑。
run_main_business_flow() {
  local engine_menu_shown=0 result_code=0
  local -a args=()
  parse_engine_args "$@" || return $?

  while true; do
    select_tts_engine || return $?
    print_engine_banner "$TTS_SELECTED_ENGINE"
    (( ${#args[@]} == 0 )) || break
    result_code=0
    case "$TTS_SELECTED_ENGINE" in
      moss) moss_show_readme_and_wait || result_code=$? ;;
      voxcpm) voxcpm_show_readme_and_wait || result_code=$? ;;
      supertonic) show_readme_and_wait || result_code=$? ;;
      *) return 1 ;;
    esac
    (( result_code == 10 )) && continue
    (( result_code == 0 )) || return "$result_code"
    break
  done

  case "$TTS_SELECTED_ENGINE" in
    moss) moss_main "${args[@]}" ;;
    voxcpm) voxcpm_main "${args[@]}" ;;
    supertonic) supertonic_main "${args[@]}" ;;
    *) return 1 ;;
  esac
}
# 编排脚本的高层业务流程。
# 初始化脚本运行环境，并集中承载原有的顶层执行逻辑。
initialize_script_runtime() {
  setopt NO_NOMATCH
  : > "$LOG_FILE"
}
main() {
  show_script_intro_and_wait || return $? # 先展示用途并确认环境准备。
  jobs_python_mark_confirmed # 授权已确认的引擎按需准备依赖。
  initialize_script_runtime # 初始化 Shell 选项、日志、依赖和入口运行状态。
  run_main_business_flow "$@" # 执行入口下沉后的完整业务流程。
}

main "$@"
