#!/bin/zsh
# 脚本自述：
# - 脚本名称：【MacOS】install.command
# - 核心用途：用原生 Shell 同步仓库 scripts/ 下的脚本与终端配置。
# - 影响范围：同步当前用户的 JobsMacEnv 目录与终端命令入口。
# - 运行提示：脚本可独立运行，也可用 list 查询后运行。安装需先按回车确认，Ctrl+C 可取消。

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


# ---------- 基础路径 ----------
# 仅渲染自述：标题绿色加粗，正文绿色常规字重；非彩色终端输出纯文本。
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
  local brew_env prefix
  brew_env="$("$JOBS_HOMEBREW_BIN" shellenv)" || return 1
  eval "$brew_env" || return 1
  prefix="$("$JOBS_HOMEBREW_BIN" --prefix)" || return 1
  [[ "$prefix" == /* && -d "$prefix" ]] || return 1
  typeset -g JOBS_HOMEBREW_PREFIX="$prefix"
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
jobs_intro_style() {
  local intro_color=0
  if [ -t 1 ] && jobs_prompt_color_ready; then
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
      printf "%s%s%s\n", esc (title ? "[1;32m" : "[0;32m"), $0, esc "[0m"
    }
  ' | jobs_url_stream
}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-${(%):-%x}}")" && pwd)"
SCRIPT_PATH="${SCRIPT_DIR}/$(basename -- "$0")"
SCRIPT_BASENAME=$(basename "$0" | sed 's/\.[^.]*$//')
LOG_FILE="${TMPDIR:-/tmp}/${SCRIPT_BASENAME}.log"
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

# ---------- 默认配置 ----------
CURRENT_SECTION=""
JAVA_VERSION="17"
unset JAVA_CANDIDATES
ANDROID_SDK_DEFAULT='$HOME/Library/Android/sdk'
USE_FVM="true"
FLUTTER_CANDIDATES='$HOME/fvm/default/bin,$HOME/development/flutter/bin'
ENABLE_PNPM="true"
ENABLE_COREPACK="true"
NVM_DIR='$HOME/.nvm'
ENABLE_CARGO="true"
CARGO_HOME='$HOME/.cargo'
ENABLE_PYENV="true"
PYENV_ROOT='$HOME/.pyenv'
ENABLE_RBENV="true"
RBENV_ROOT='$HOME/.rbenv'
ENABLE_GO="true"
GOPATH='$HOME/go'
PATH_LIST=()
ALIAS_LIST=()
# ---------- 通用工具 ----------
ensure_dir() {
  local dir="$1"
  [[ -d "$dir" ]] || mkdir -p "$dir"
}
# 封装 trim 对应的独立处理逻辑。
trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf "%s" "$value"
}
# 封装 write_file_if_changed 对应的独立处理逻辑。
write_file_if_changed() {
  local target="$1"
  local content="$2"
  local tmp=""

  ensure_dir "${target:h}" || return 1
  tmp="$(mktemp)"
  printf "%s" "$content" > "$tmp"

  if [[ -f "$target" ]] && cmp -s "$tmp" "$target"; then
    rm -f "$tmp"
    info_echo "无变化，跳过：$target"
    return 0
  fi

  mv "$tmp" "$target"
  success_echo "已写入：$target"
}
# 封装 copy_file_if_changed 对应的独立处理逻辑。
copy_file_if_changed() {
  local src="$1"
  local target="$2"

  [[ -f "$src" ]] || {
    error_echo "缺少文件：$src"
    exit 1
  }

  write_file_if_changed "$target" "$(cat "$src")"
}
# 复用共用的安装、激活和 shellenv 持久化流程。
install_homebrew() {
  local confirm=""

  if ! JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
    warn_echo "未检测到可用的 Homebrew，开始准备安装。"
    jobs_brew_install_or_exit
    success_echo "Homebrew 安装并通过复检：$JOBS_HOMEBREW_BIN"
    return 0
  fi

  jobs_brew_activate || return $?
  jobs_brew_save_shellenv || return $?
  success_echo "Homebrew 检查通过：$JOBS_HOMEBREW_BIN"
  jobs_prompt_output --question log "👉 直接按 [Enter]：跳过 Homebrew 全局更新"
  jobs_prompt_output --question log "👉 输入任意字符后回车：执行 brew update / upgrade / cleanup / doctor"
  IFS= read -r confirm || return 130
  if [[ -z "$confirm" ]]; then
    note_echo "已跳过 Homebrew 全局更新。健康的 fzf 直接复用。"
    return 0
  fi

  jobs_brew_via_route "$JOBS_HOMEBREW_BIN" update || { error_echo "brew update 失败"; return 1; }
  jobs_brew_via_route "$JOBS_HOMEBREW_BIN" upgrade || { error_echo "brew upgrade 失败"; return 1; }
  "$JOBS_HOMEBREW_BIN" cleanup || { error_echo "brew cleanup 失败"; return 1; }
  "$JOBS_HOMEBREW_BIN" doctor || warn_echo "brew doctor 有诊断，请查看输出。"
  jobs_brew_activate || return $?
  success_echo "Homebrew 更新并通过复检。"
}
# 按 list 所用的选项核验 fzf 实际筛选能力。
fzf_bin_healthy() {
  local fzf_bin="$1" selection
  [[ -x "$fzf_bin" ]] && "$fzf_bin" --version >/dev/null 2>&1 || return 1
  selection="$(print -r -- 'jobs-menu-check' | FZF_DEFAULT_OPTS= FZF_DEFAULT_OPTS_FILE= "$fzf_bin" \
    --filter='jobs-menu-check' --multi --footer='' --expect=left \
    --bind='change:transform:echo accept-non-empty' 2>/dev/null)" || return 1
  [[ "$selection" == jobs-menu-check ]]
}
# 仅在必须安装或重装 fzf 时请求刷新公式元数据。
run_fzf_brew() {
  HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_FORCE_API_AUTO_UPDATE=1 HOMEBREW_API_AUTO_UPDATE_SECS=0 \
    HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1 jobs_brew_via_route "$JOBS_HOMEBREW_BIN" "$@" 2>&1 |
    jobs_prompt_tee "$LOG_FILE"
}
# 先复用健康 fzf，再按实际缺项安装、重装或补齐命令链接。
prepare_fzf() {
  local candidate installed_formulae fzf_prefix formula_bin installed_line result
  local installed=0
  local fzf_bin="$JOBS_HOMEBREW_PREFIX/bin/fzf"
  local -a candidates=("$fzf_bin" "${(@f)$(whence -pa fzf 2>/dev/null)}")

  for candidate in "${candidates[@]}"; do
    if fzf_bin_healthy "$candidate"; then
      success_echo "fzf 检查通过，继续使用现有版本：$("$candidate" --version)（$candidate）"
      return 0
    fi
  done
  installed_formulae="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" list --formula --versions)" || {
    error_echo "读取 Homebrew 公式安装记录失败，无法判断 fzf 状态。"
    return 1
  }
  for installed_line in "${(@f)installed_formulae}"; do
    if [[ "$installed_line" == 'fzf '* ]]; then
      installed=1
      break
    fi
  done
  if (( ! installed )); then
    info_echo "安装缺失的 fzf：brew install --formula fzf"
    run_fzf_brew install --formula fzf || {
      result=$?
      error_echo "fzf 安装失败（退出码 $result），环境同步已停止。"
      return "$result"
    }
  fi

  fzf_prefix="$(HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" --prefix fzf)" || return $?
  [[ "$fzf_prefix" == /* ]] || {
    error_echo "无法解析 Homebrew 的 fzf 安装路径：$fzf_prefix"
    return 1
  }
  formula_bin="$fzf_prefix/bin/fzf"
  if (( installed )) && ! fzf_bin_healthy "$formula_bin"; then
    warn_echo "fzf 已登记但公式内的程序无法运行，尝试定向重装。"
    run_fzf_brew reinstall --formula fzf || return $?
  fi
  if fzf_bin_healthy "$formula_bin" && [[ "${fzf_bin:A}" != "${formula_bin:A}" ]]; then
    warn_echo "fzf 已可运行，修复 Homebrew 的命令链接。"
    HOMEBREW_NO_AUTO_UPDATE=1 "$JOBS_HOMEBREW_BIN" link fzf 2>&1 | jobs_prompt_tee "$LOG_FILE" || return $?
  fi

  rehash
  if [[ "${fzf_bin:A}" != "${formula_bin:A}" ]] || ! fzf_bin_healthy "$fzf_bin"; then
    error_echo "fzf 复检失败：$fzf_bin，环境同步已停止。"
    return 1
  fi
  success_echo "fzf 检查通过：$("$fzf_bin" --version)（$fzf_bin）"
}
# ---------- 配置解析 ----------
parse_sync_file() {
  local file="$1"

  while IFS= read -r raw_line || [[ -n "$raw_line" ]]; do
    local line=""
    line="$(trim "$raw_line")"

    [[ -z "$line" ]] && continue
    [[ "${line[1]}" == "#" ]] && continue

    # zsh 对未闭合/转义不当的 [] glob 很敏感，这里不用 [[ "$line" == \[*\] ]]。
    # 直接判断首尾字符，稳定识别 sync_env.txt 的 [SECTION]。
    if (( ${#line} >= 2 )) && [[ "${line[1]}" == "[" && "${line[-1]}" == "]" ]]; then
      CURRENT_SECTION="${line[2,-2]}"
      continue
    fi

    case "$CURRENT_SECTION" in
      JAVA|ANDROID|FLUTTER|NODE|RUST|PYTHON|RUBY|GO)
        local key="${line%%=*}"
        local value="${line#*=}"
        case "$key" in
          JAVA_VERSION) JAVA_VERSION="$value" ;;
          JAVA_CANDIDATES) JAVA_CANDIDATES="$value" ;;
          ANDROID_SDK_DEFAULT) ANDROID_SDK_DEFAULT="$value" ;;
          USE_FVM) USE_FVM="$value" ;;
          FLUTTER_CANDIDATES) FLUTTER_CANDIDATES="$value" ;;
          ENABLE_PNPM) ENABLE_PNPM="$value" ;;
          ENABLE_COREPACK) ENABLE_COREPACK="$value" ;;
          NVM_DIR) NVM_DIR="$value" ;;
          ENABLE_CARGO) ENABLE_CARGO="$value" ;;
          CARGO_HOME) CARGO_HOME="$value" ;;
          ENABLE_PYENV) ENABLE_PYENV="$value" ;;
          PYENV_ROOT) PYENV_ROOT="$value" ;;
          ENABLE_RBENV) ENABLE_RBENV="$value" ;;
          RBENV_ROOT) RBENV_ROOT="$value" ;;
          ENABLE_GO) ENABLE_GO="$value" ;;
          GOPATH) GOPATH="$value" ;;
        esac
        ;;
      PATH)
        PATH_LIST+=("$line")
        ;;
      ALIASES)
        ALIAS_LIST+=("$line")
        ;;
    esac
  done < "$file"
}
# 封装 generate_env_content 对应的独立处理逻辑。
generate_env_content() {
  cat <<EOFVARS | jobs_prompt_filter
# ========================
# 自动生成，请勿手改
# 来源：sync_env.txt
# ========================

jobs_setup_java "${JAVA_VERSION}"
jobs_setup_android "${ANDROID_SDK_DEFAULT}"
jobs_setup_flutter "${USE_FVM}" "${FLUTTER_CANDIDATES}"
jobs_setup_node "${ENABLE_COREPACK}" "${NVM_DIR}"
EOFVARS

  [[ "$ENABLE_CARGO" == "true" ]] && echo "jobs_setup_rust \"${CARGO_HOME}\""
  [[ "$ENABLE_PYENV" == "true" ]] && echo "jobs_setup_pyenv \"${PYENV_ROOT}\""
  [[ "$ENABLE_RBENV" == "true" ]] && echo "jobs_setup_rbenv \"${RBENV_ROOT}\""
  [[ "$ENABLE_GO" == "true" ]] && echo "jobs_setup_go \"${GOPATH}\""

  echo ""
  echo "# PATH"
  local item=""
  for item in "${PATH_LIST[@]}"; do
    echo "jobs_path_add \"${item}\""
  done

  if [[ "$ENABLE_PNPM" == "true" ]]; then
    cat <<'EOFPNPM' | jobs_prompt_filter
if command -v pnpm >/dev/null 2>&1; then
  PNPM_HOME="${HOME}/Library/pnpm"
  export PNPM_HOME
  jobs_path_add "$PNPM_HOME"
fi
EOFPNPM
  fi
}
# 封装 generate_aliases_content 对应的独立处理逻辑。
generate_aliases_content() {
  echo "# 自动生成别名"

  local item=""
  for item in "${ALIAS_LIST[@]}"; do
    local name="${item%%=*}"
    local value="${item#*=}"
    echo "alias ${name}='${value}'"
  done
}
# 封装 generate_minimal_zshrc 对应的独立处理逻辑。
generate_minimal_zshrc() {
  cat <<'EOFZSHRC' | jobs_prompt_filter
# JobsMacEnv 主入口
# 只保留最小入口，具体逻辑全部拆到 $HOME/.JobsMacEnv 下维护

export JOBS_MAC_ENV_HOME="$HOME/.JobsMacEnv"
[[ -n "${JOBS_MAC_ENV_HOME_OVERRIDE:-}" ]] && export JOBS_MAC_ENV_HOME="$JOBS_MAC_ENV_HOME_OVERRIDE"
# 封装 jobs_source_if_exists 对应的独立处理逻辑。
jobs_source_if_exists() {
  local file="$1"
  [[ -f "$file" ]] && source "$file"
}

jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/【MacOS】bootstrap.zsh/【MacOS】bootstrap.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/【MacOS】env_methods.zsh/【MacOS】env_methods.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/env.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/aliases.zsh"
jobs_source_if_exists "$JOBS_MAC_ENV_HOME/zsh/【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh"
EOFZSHRC
}
# ---------- Java ----------
has_java_version() {
  local version="$1"
  (
    source "$source_dir/zsh/【MacOS】env_methods.zsh/【MacOS】env_methods.zsh" || return $?
    jobs_resolve_java_home "$version" >/dev/null
  )
}
# 执行对应的环境配置或同步处理。
install_jdk_formula_or_cask() {
  local candidate="$1"

  if [[ "$candidate" == openjdk@* ]]; then
    HOMEBREW_NO_AUTO_UPDATE=1 jobs_brew_via_route "$JOBS_HOMEBREW_BIN" install "$candidate"
  else
    HOMEBREW_NO_AUTO_UPDATE=1 jobs_brew_via_route "$JOBS_HOMEBREW_BIN" install --cask "$candidate"
  fi
}
# 执行对应的环境配置或同步处理。
install_configured_jdk_if_needed() {
  local version="$1"
  local candidates_csv="$2"
  local answer=""

  if has_java_version "$version"; then
    success_echo "已检测到 JDK ${version}，跳过安装"
    return 0
  fi

  warn_echo "系统未检测到 JDK ${version}"
  jobs_prompt_output --question log "👉 直接按 [Enter]：跳过 JDK ${version} 安装"
  jobs_prompt_output --question log "👉 输入任意字符后回车：自动安装 JDK ${version}"
  IFS= read -r answer || return 130

  if [[ -z "$answer" ]]; then
    note_echo "已跳过 JDK ${version} 自动安装"
    return 0
  fi

  local candidate="" install_result
  for candidate in ${(s:,:)candidates_csv}; do
    candidate="$(trim "$candidate")"
    [[ -n "$candidate" ]] || continue

    info_echo "尝试安装：$candidate"
    if install_jdk_formula_or_cask "$candidate"; then
      if has_java_version "$version"; then
        success_echo "JDK ${version} 安装完成"
        return 0
      fi
      warn_echo "$candidate 安装命令已结束，但未发现可运行的 JDK ${version}，继续尝试下一个。"
    else
      install_result=$?
      case "$install_result" in 129|130|131|137|143) return "$install_result" ;; esac
      warn_echo "$candidate 安装失败，继续尝试下一个。"
    fi
  done

  error_echo "JDK ${version} 安装后仍不可用，环境同步已停止。"
  return 1
}
# ---------- Scripts ----------
resolve_script_file() {
  local scripts_dir="$1"
  local script_name="$2"
  local nested_file="$scripts_dir/$script_name/$script_name"
  local flat_file="$scripts_dir/$script_name"

  if [[ -f "$nested_file" ]]; then
    print -r -- "$nested_file"
    return 0
  fi

  if [[ -f "$flat_file" ]]; then
    print -r -- "$flat_file"
    return 0
  fi

  return 1
}
# 封装 copy_script_bundle 对应的独立处理逻辑。
copy_script_bundle() {
  local source_scripts_dir="$1"
  local target_scripts_dir="$2"
  local script_name="$3"
  local source_bundle="$source_scripts_dir/$script_name"
  local source_file=""
  local target_bundle="$target_scripts_dir/$script_name"
  local target_file="$target_bundle/$script_name"

  ensure_dir "$target_scripts_dir"
  rm -rf "$target_bundle"
  ensure_dir "$target_bundle"

  if [[ -d "$source_bundle" ]]; then
    cp -R "$source_bundle/." "$target_bundle/"
  elif [[ -f "$source_bundle" ]]; then
    cp "$source_bundle" "$target_file"
  else
    error_echo "缺少脚本：$source_bundle"
    exit 1
  fi

  source_file="$(resolve_script_file "$target_scripts_dir" "$script_name")" || {
    error_echo "脚本复制失败：$script_name"
    exit 1
  }

  chmod +x "$source_file"
  success_echo "已同步脚本：$script_name"
}
# 封装 copy_all_script_bundles 对应的独立处理逻辑。
copy_all_script_bundles() {
  local source_scripts_dir="$1"
  local target_scripts_dir="$2"
  local item=""
  local script_name=""

  [[ -d "$source_scripts_dir" ]] || {
    error_echo "缺少目录：$source_scripts_dir"
    exit 1
  }

  rm -rf "$target_scripts_dir"
  ensure_dir "$target_scripts_dir"

  for item in "$source_scripts_dir"/*.command(N); do
    if [[ -d "$item" || -f "$item" ]]; then
      script_name="$(basename "$item")"
      copy_script_bundle "$source_scripts_dir" "$target_scripts_dir" "$script_name"
    fi
  done

  copy_scripts_private_libs "$source_scripts_dir" "$target_scripts_dir"
}
# 封装 copy_scripts_private_libs 对应的独立处理逻辑。
copy_scripts_private_libs() {
  local source_scripts_dir="$1"
  local target_scripts_dir="$2"
  local source_lib_dir="$source_scripts_dir/_lib"
  local target_lib_dir="$target_scripts_dir/_lib"

  if [[ -d "$source_lib_dir" ]]; then
    rm -rf "$target_lib_dir"
    cp -R "$source_lib_dir" "$target_lib_dir"
    success_echo "已同步 Scripts 私有库：$target_lib_dir"
  fi
}
# 检查当前运行条件是否满足后续流程要求。
verify_scripts_modules() {
  local scripts_dir="$1"
  local required_files=(
    【MacOS】entrypoints.command
    【MacOS】runtime_init.command
    【MacOS】list.command
    【MacOS】m5c.command
    '【MacOS】split.command'
    '【MacOS】merge.command'
    '【MacOS】jrecord.command'
    '【MacOS】jshot.command'
    【MacOS】flat.command
    【MacOS】trs.command
    【MacOS】orc.command
    【MacOS】gif.command
    【MacOS】install_jdk17.command
    【MacOS】simios.command
    【MacOS】pods.command
    【MacOS】clean.command
    【MacOS】clr.command
    【MacOS】dq.command
    【MacOS】jdf.command
    【MacOS】tunnel.command
    【MacOS】cor.command
    【MacOS】decode.command
    【MacOS】ts.command
    【MacOS】download.command
    【MacOS】jcode.command
    【MacOS】codemap.command
    【MacOS】to.command
    【MacOS】install.command
    【MacOS】update.command
    【MacOS】shell.command
    【MacOS】zz.command
    【MacOS】x.command
    【MacOS】save.command
    【MacOS】rb.command
    【MacOS】a.command
    【MacOS】b.command
    【MacOS】i.command
    【MacOS】flutter_project.command
    【MacOS】frun.command
    【MacOS】fixfvm.command
    【MacOS】check1.command
    【MacOS】check.command
    【MacOS】c.command
    【MacOS】d.command
    【MacOS】buildCheck.command
    【MacOS】apk.command
    【MacOS】ipa.command
    【MacOS】config.command
  )

  [[ -d "$scripts_dir" ]] || {
    error_echo "Scripts 模块目录不存在：$scripts_dir"
    exit 1
  }

  local missing=()
  local file=""
  for file in "${required_files[@]}"; do
    if ! resolve_script_file "$scripts_dir" "$file" >/dev/null 2>&1; then
      missing+=("$file")
    fi
  done

  if (( ${#missing[@]} > 0 )); then
    error_echo "Scripts 模块同步不完整：${missing[*]}"
    error_echo "当前目录：$scripts_dir"
    exit 1
  fi

  local required_libs=(
    _lib/【MacOS】jobs_path_lib.zsh/【MacOS】jobs_path_lib.zsh
    _lib/【MacOS】jobs_session_lib.zsh/【MacOS】jobs_session_lib.zsh
    _lib/【MacOS】jobs_flutter_lib.zsh/【MacOS】jobs_flutter_lib.zsh
    _lib/jobs_git_network_strategy/bin/git
  )

  for file in "${required_libs[@]}"; do
    if [[ ! -f "$scripts_dir/$file" ]]; then
      missing+=("$file")
    fi
  done

  if (( ${#missing[@]} > 0 )); then
    error_echo "Scripts 私有库同步不完整：${missing[*]}"
    error_echo "当前目录：$scripts_dir"
    exit 1
  fi

  if [[ ! -x "$scripts_dir/_lib/jobs_git_network_strategy/bin/git" ]]; then
    error_echo "Git 网络策略入口不可执行：$scripts_dir/_lib/jobs_git_network_strategy/bin/git"
    exit 1
  fi

  success_echo "Scripts 模块自检通过：$scripts_dir"
}
# 按当前输出级别记录终端信息，并同步写入脚本日志。
warn_if_command_conflict() {
  local bin_name="$1"
  local target_bin_dir="$2"
  local existing=""
  local target_path="$target_bin_dir/$bin_name"

  existing="$(command -v "$bin_name" 2>/dev/null || true)"
  if [[ -n "$existing" && "$existing" != "$target_path" ]]; then
    warn_echo "命令名可能冲突：$bin_name -> $existing"
    warn_echo "本次仍会写入：$target_path；如调用结果不符合预期，请检查 PATH 顺序或 alias / function。"
  fi
}
# 执行对应的环境配置或同步处理。
install_bin_entry() {
  local source_scripts_dir="$1"
  local target_bin_dir="$2"
  local script_name="$3"
  local bin_name="$4"
  local source_file=""

  warn_if_command_conflict "$bin_name" "$target_bin_dir"

  source_file="$(resolve_script_file "$source_scripts_dir" "$script_name")" || {
    error_echo "缺少入口脚本：$script_name"
    exit 1
  }

  copy_file_if_changed "$source_file" "$target_bin_dir/$bin_name"
  chmod +x "$target_bin_dir/$bin_name"
  success_echo "已安装命令入口：$target_bin_dir/$bin_name"
}
# 为 Flutter 备战命令生成转发器，保留相邻 SDK 网络适配资源。
install_flutter_run_bin_entry() {
  local target_bin_dir="$1" entry_content=''
  entry_content="$(cat <<'EOFFRUN'
#!/bin/zsh
# 转交完整 frun 包；说明、路径确认与 SDK 准备均由包内入口负责。
# 定位当前用户的部署包并原样透传参数与退出码。
forward_flutter_demo() {
  exec /bin/zsh "${JOBS_MAC_ENV_HOME:-$HOME/.JobsMacEnv}/Scripts/【MacOS】frun.command/【MacOS】frun.command" "$@"
}
# 复用真实入口的自述与运行确认。
main() {
  forward_flutter_demo "$@" # 保持完整包资源位置及 Flutter 终端输入。
}
main "$@"
EOFFRUN
)"
  warn_if_command_conflict frun "$target_bin_dir"
  write_file_if_changed "$target_bin_dir/frun" "$entry_content"
  chmod +x "$target_bin_dir/frun"
  success_echo "已安装 Flutter Demo 运行入口：$target_bin_dir/frun"
}
# 为 OCR 生成大小写入口，始终转发到完整脚本包以保留相邻资源。
install_orc_bin_entries() {
  local source_scripts_dir="$1"
  local target_bin_dir="$2"
  local source_file="" bin_name="" entry_content=""
  source_file="$(resolve_script_file "$source_scripts_dir" 【MacOS】orc.command)" || {
    error_echo '缺少离线文字识别入口：【MacOS】orc.command'
    return 1
  }
  entry_content="$(cat <<'EOFORC'
#!/bin/zsh
# 转发到完整 Indra OCR 包；依赖准备、自述和文字识别由包内入口负责。
# 定位当前用户的部署包并原样透传参数与退出码。
run_orc_bundle() {
  emulate -L zsh
  local env_root="${JOBS_MAC_ENV_HOME_OVERRIDE:-${JOBS_MAC_ENV_HOME:-$HOME/.JobsMacEnv}}"
  local launcher="$env_root/Scripts/【MacOS】orc.command/【MacOS】orc.command"
  if [[ ! -r "$launcher" ]]; then
    print -u2 -r -- "orc: 完整文字识别包缺失：$launcher"
    print -u2 -r -- '请重新同步 JobsMacEnv 环境。'
    return 127
  fi
  exec /bin/zsh "$launcher" "$@"
}
# 交由真实入口展示说明、准备依赖并执行识别。
main() {
  run_orc_bundle "$@" # 定位完整包并保留原参数与退出码。
}
main "$@"
EOFORC
)" || return 1
  for bin_name in orc orC oRc oRC Orc OrC ORc ORC; do
    warn_if_command_conflict "$bin_name" "$target_bin_dir"
    write_file_if_changed "$target_bin_dir/$bin_name" "$entry_content" || return 1
    chmod +x "$target_bin_dir/$bin_name" || return 1
    success_echo "已安装文字识别命令入口：$target_bin_dir/$bin_name"
  done
}
# 为带原生源码的录屏包生成转发入口，保留 Core 与主脚本的相对位置。
install_recording_bin_entry() {
  local source_scripts_dir="$1"
  local target_bin_dir="$2"
  local script_name='【MacOS】jrecord.command'
  local source_file=''

  source_file="$(resolve_script_file "$source_scripts_dir" "$script_name")" || {
    error_echo "缺少窗口录屏入口：$script_name"
    return 1
  }
  if [[ ! -d "${source_file:h}/Core" ]]; then
    error_echo "窗口录屏原生源码目录缺失：${source_file:h}/Core"
    return 1
  fi

  warn_if_command_conflict jrecord "$target_bin_dir"
  write_file_if_changed "$target_bin_dir/jrecord" "$(cat <<'EOFJRECORD'
#!/bin/zsh
# 转发到完整窗口录屏包；依赖检查、自述和录制由包内入口负责。
# 定位用户部署目录并透传参数，不复制或脱离 Core 原生源码。
run_recording_bundle() {
  emulate -L zsh
  local env_root="${JOBS_MAC_ENV_HOME_OVERRIDE:-${JOBS_MAC_ENV_HOME:-$HOME/.JobsMacEnv}}"
  local bundle="$env_root/Scripts/【MacOS】jrecord.command"
  local launcher="$bundle/【MacOS】jrecord.command"
  if [[ ! -r "$launcher" || ! -d "$bundle/Core" ]]; then
    print -u2 -r -- "jrecord: 完整窗口录屏包缺失：$bundle"
    print -u2 -r -- '请重新同步 JobsMacEnv 环境；不要仅复制单个入口文件。'
    return 127
  fi
  exec /bin/zsh "$launcher" "$@"
}
# 交由真实入口展示说明、体检依赖和执行录制。
main() {
  run_recording_bundle "$@" # 定位完整部署包并保留全部参数与退出码。
}
main "$@"
EOFJRECORD
  )" || return 1
  chmod +x "$target_bin_dir/jrecord" || return 1
  success_echo "已安装完整包转发入口：$target_bin_dir/jrecord"
}
# 执行对应的清理操作，并保留必要的安全检查。
remove_obsolete_bin_entry() {
  local target_bin_dir="$1"
  local bin_name="$2"
  local target_path="$target_bin_dir/$bin_name"

  [[ -e "$target_path" ]] || return 0

  if [[ -f "$target_path" ]] && grep -Eq 'flutter\.command|jobs_flutter_show_readme|JOBS_MAC_ENV|jobs_dq_|dq\.command|com\.apple\.quarantine' "$target_path" 2>/dev/null; then
    rm -f "$target_path"
    note_echo "已移除旧的独立命令入口：$target_path"
    return 0
  fi

  warn_echo "检测到 $target_path，但它不像 JobsMacEnv 旧入口，已保留。"
}
# 执行对应的清理操作，并保留必要的安全检查。
remove_obsolete_script_bin_entry() {
  local source_scripts_dir="$1"
  local target_bin_dir="$2"
  local script_name="$3"
  local bin_name="$4"
  local target_path="$target_bin_dir/$bin_name"
  local source_file=""

  [[ -e "$target_path" ]] || return 0

  if ! source_file="$(resolve_script_file "$source_scripts_dir" "$script_name" 2>/dev/null)"; then
    warn_echo "检测到 $target_path，但找不到可比对的源脚本：$script_name，已保留。"
    return 0
  fi

  if [[ -f "$target_path" ]] && cmp -s "$source_file" "$target_path"; then
    rm -f "$target_path"
    note_echo "已移除旧的独立命令入口：$target_path"
    return 0
  fi

  warn_echo "检测到 $target_path，但它不是 JobsMacEnv 旧入口副本，已保留。"
}
# 在替换脚本目录前核实旧短命令正是 JobsMacEnv 的入口并备份。
prepare_renamed_bin_backups() {
  typeset -gA JOBS_RENAMED_BIN_BACKUPS=()
  local name='' old='' package='' backup_dir='' expected_forwarder=''
  for name in df code; do
    old="$target_bin_dir/$name"
    package="$target_scripts_dir/【MacOS】$name.command/【MacOS】$name.command"
    [[ -e "$old" || -L "$old" ]] || continue
    expected_forwarder=$'#!/bin/zsh\n# JobsMacEnv 分项管理转发器；真实业务在完整脚本包内执行。\n'
    expected_forwarder+='exec /bin/zsh "$HOME/.JobsMacEnv/Scripts/【MacOS】'"$name"'.command/【MacOS】'"$name"'.command" "$@"'
    if [[ ! -L "$old" && -f "$old" ]] &&
      { [[ ! -L "$package" && -f "$package" ]] && cmp -s "$package" "$old" ||
        printf '%s\n' "$expected_forwarder" | cmp -s - "$old"; }; then
      ensure_dir "$target_root/backups"
      backup_dir="$(mktemp -d "$target_root/backups/renamed-$name.XXXXXXXX")" || return 1
      /bin/cp -p "$old" "$backup_dir/$name" || return 1
      cmp -s "$old" "$backup_dir/$name" || return 1
      JOBS_RENAMED_BIN_BACKUPS[$name]="$backup_dir/$name"
    else
      warn_echo "旧短命令归属无法核对，已保留：$old"
    fi
  done
}
# 新入口写入后，只移除与备份匹配的旧入口。
retire_renamed_bin_entry() {
  local old="$target_bin_dir/$1" backup="${JOBS_RENAMED_BIN_BACKUPS[$1]:-}"
  [[ -n "$backup" && ( -e "$old" || -L "$old" ) ]] || return 0
  if [[ ! -L "$old" && -f "$old" ]] && cmp -s "$old" "$backup"; then
    /bin/unlink "$old" || return 1
    note_echo "已退役旧短命令：$old；备份：$backup"
  else
    warn_echo "旧短命令在同步期间发生变化，已保留：$old"
  fi
}
# ---------- 交互 ----------
show_intro_and_wait() {
  print -r -- '============================== 脚本内置自述 ==============================' | jobs_intro_style title
  print -r -- '脚本名称：【MacOS】install.command（纯 Shell 原生脚本）' | jobs_intro_style title
  print
  print -r -- '一、同步位置' | jobs_intro_style title
  print -rl -- \
    'install 将仓库 scripts/ 下的脚本包同步到 ~/.JobsMacEnv/Scripts/。' \
    '脚本可独立运行，也可用 list 查询后运行。快捷命令安装到 ~/.local/bin/。' \
    'zsh 配置、sync_env.txt、README 和环境同步入口一并同步到 ~/.JobsMacEnv/。' | jobs_intro_style body
  print
  print -r -- '二、流程' | jobs_intro_style title
  print -rl -- \
    '  回车确认 → 解析 sync_env.txt → Homebrew健康体检' \
    '  → 验证 fzf（按需补齐或修复） → 检查配置的 JDK 主版本' \
    '  → 同步配置和脚本包 → 安装快捷命令 → 询问是否替换 ~/.zshrc → 完成' | jobs_intro_style body
  print
  print -r -- "日志位置：$LOG_FILE（确认后才创建）。按 Ctrl+C 取消。" | jobs_intro_style body
  print -r -- '============================================================================' | jobs_intro_style title
  print

  [[ -t 0 && -t 2 ]] || { print -u2 -r -- '请在可交互终端确认；非终端输入不执行安装或同步。'; return 2; }
  local jobs_intro_answer=''
  while true; do
    IFS= read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || return 130
    [[ -z "$jobs_intro_answer" ]] && break
  done
}
# 收集并校验用户输入，决定后续执行路径。
prompt_replace_system_zshrc() {
  local generated_zshrc="$1"
  local system_zshrc="$HOME/.zshrc"
  local answer=""

  log ""
  warn_echo "是否替换系统当前 ~/.zshrc？"
  jobs_prompt_output --question log "👉 直接按 [Enter]：立即替换（不备份）"
  jobs_prompt_output --question log "👉 输入大写 YES 后回车：先备份再替换"
  jobs_prompt_output --question log "👉 输入任意其它字符后回车：跳过替换"

  # 非交互执行（无终端输入 / EOF）时不能把空输入当成"替换"，否则会静默覆盖用户配置。
  if ! IFS= read -r answer; then
    warn_echo "未检测到交互输入，已跳过替换系统 .zshrc"
    return 0
  fi

  if [[ "$answer" == "YES" ]]; then
    if [[ -f "$system_zshrc" ]]; then
      local backup="$HOME/.zshrc.backup.$(date +%Y%m%d%H%M%S)"
      cp "$system_zshrc" "$backup"
      success_echo "已备份当前 .zshrc：$backup"
    fi
  elif [[ -n "$answer" ]]; then
    note_echo "已跳过替换系统 .zshrc"
    return 0
  fi

  cp "$generated_zshrc" "$system_zshrc"
  success_echo "已替换系统 .zshrc：$system_zshrc"
}
# ---------- 主流程 ----------
# 初始化安装流程共用路径，避免在各职责函数之间重复传递长参数列表。
prepare_install_paths() {
  if [[ -f "${SCRIPT_DIR}/../sync_env.txt" ]]; then
    source_dir="$(cd "${SCRIPT_DIR}/.." && pwd -P)"
  else
    source_dir="$SCRIPT_DIR"
  fi
  target_root="$HOME/.JobsMacEnv"
  target_zsh_dir="$target_root/zsh"
  target_custom_dir="$target_zsh_dir/custom"
  target_scripts_dir="$target_root/Scripts"
  target_bin_dir="$HOME/.local/bin"
  old_target_scripts_dir="$target_root/scripts"
  sync_file="$source_dir/sync_env.txt"
  target_sync_file="$target_root/sync_env.txt"
  target_readme="$target_root/README.md"
  target_install="$target_root/【MacOS】install.command"
  target_zshrc_template="$target_root/.zshrc"
  target_env="$target_zsh_dir/env.zsh"
  target_aliases="$target_zsh_dir/aliases.zsh"
  source_zshrc="$source_dir/Sys/.zshrc"
  source_scripts_dir="$source_dir/scripts"
}
# 兼容旧仓库布局，在 Sys 目录缺少模板时回退读取根目录 .zshrc。
resolve_source_zshrc() {
  if [[ ! -f "$source_zshrc" && -f "$source_dir/.zshrc" ]]; then
    source_zshrc="$source_dir/.zshrc"
  fi
}
# 校验同步所需源文件，避免安装进行到一半才因缺少输入而退出。
validate_install_sources() {
  [[ -f "$sync_file" ]] || { error_echo "缺少 sync_env.txt"; exit 1; }
  [[ -f "$source_zshrc" ]] || { error_echo "缺少文件：$source_zshrc"; exit 1; }
  [[ -d "$source_scripts_dir" ]] || { error_echo "缺少目录：$source_scripts_dir"; exit 1; }
  [[ -r "$source_dir/zsh/【MacOS】env_methods.zsh/【MacOS】env_methods.zsh" ]] || {
    error_echo "缺少环境函数库，无法检查 JDK。"
    exit 1
  }
}
# 菜单依赖必须先就绪；JDK 继续由用户决定是否安装。
prepare_install_dependencies() {
  parse_sync_file "$sync_file"
  install_homebrew
  prepare_fzf
  local default_java_candidates="temurin@$JAVA_VERSION,zulu@$JAVA_VERSION,openjdk@$JAVA_VERSION"
  install_configured_jdk_if_needed "$JAVA_VERSION" "${JAVA_CANDIDATES-$default_java_candidates}"
}
# 创建目标目录并清理已经废弃的小写 scripts 目录。
prepare_target_directories() {
  highlight_echo "开始同步 JobsMacEnv 到：$target_root"
  ensure_dir "$target_root"
  ensure_dir "$target_zsh_dir"
  ensure_dir "$target_custom_dir"
  ensure_dir "$target_bin_dir"
  ensure_dir "$target_root/assets"
  rm -rf "$old_target_scripts_dir" 2>/dev/null || true
}
# 同步仓库入口文件以及所有独立脚本模块。
sync_core_files() {
  copy_file_if_changed "$source_zshrc" "$target_zshrc_template"
  copy_file_if_changed "$source_dir/README.md" "$target_readme"
  copy_file_if_changed "$source_dir/【MacOS】install.command/【MacOS】install.command" "$target_install"
  copy_file_if_changed "$source_dir/sync_env.txt" "$target_sync_file"
  copy_all_script_bundles "$source_scripts_dir" "$target_scripts_dir"
}
# 同步 zsh 模块，并兼容仓库中可选的自定义行为文件。
sync_zsh_modules() {
  copy_file_if_changed "$source_dir/zsh/【MacOS】bootstrap.zsh/【MacOS】bootstrap.zsh" "$target_zsh_dir/【MacOS】bootstrap.zsh/【MacOS】bootstrap.zsh"
  copy_file_if_changed "$source_dir/zsh/【MacOS】env_methods.zsh/【MacOS】env_methods.zsh" "$target_zsh_dir/【MacOS】env_methods.zsh/【MacOS】env_methods.zsh"
  copy_file_if_changed "$source_dir/zsh/【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh" "$target_zsh_dir/【MacOS】user_mounts.zsh/【MacOS】user_mounts.zsh"
  copy_file_if_changed "$source_dir/zsh/custom/【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh" "$target_custom_dir/【MacOS】shell_behavior.zsh/【MacOS】shell_behavior.zsh"

  if [[ -f "$source_dir/zsh/custom/【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh" ]]; then
    copy_file_if_changed "$source_dir/zsh/custom/【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh" "$target_custom_dir/【MacOS】git_behavior.zsh/【MacOS】git_behavior.zsh"
  fi

  if [[ -f "$source_dir/zsh/custom/【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh" ]]; then
    copy_file_if_changed "$source_dir/zsh/custom/【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh" "$target_custom_dir/【MacOS】path_drag_resolver.zsh/【MacOS】path_drag_resolver.zsh"
  fi

  copy_file_if_changed "$source_dir/zsh/custom/【MacOS】local.zsh/【MacOS】local.zsh" "$target_custom_dir/【MacOS】local.zsh/【MacOS】local.zsh"
}
# 清理旧函数文件并生成最新的环境、别名和轻量入口配置。
generate_target_zsh_files() {
  if [[ -f "$target_custom_dir/legacy_functions.zsh" ]]; then
    rm -f "$target_custom_dir/legacy_functions.zsh"
    note_echo "已移除旧文件：$target_custom_dir/legacy_functions.zsh"
  fi

  write_file_if_changed "$target_env" "$(generate_env_content)"
  write_file_if_changed "$target_aliases" "$(generate_aliases_content)"
  write_file_if_changed "$target_zshrc_template" "$(generate_minimal_zshrc)"
  chmod +x "$target_install"
  verify_scripts_modules "$target_scripts_dir"
}
# 注册通用文件处理和开发辅助命令入口。
install_general_bin_entries() {
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】list.command list
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】m5c.command m5c
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" '【MacOS】split.command' jsplit
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" '【MacOS】merge.command' jmerge
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】flat.command flat
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】trs.command trs
  install_orc_bin_entries "$target_scripts_dir" "$target_bin_dir" || exit 1
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】gif.command gif
  install_recording_bin_entry "$target_scripts_dir" "$target_bin_dir" || exit 1
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" '【MacOS】jshot.command' jshot
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】simios.command simios
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】pods.command pods
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】clean.command clean
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】clr.command clr
  remove_obsolete_bin_entry "$target_bin_dir" dlclear
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】dq.command dq
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】jdf.command jdf
  retire_renamed_bin_entry df
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】tunnel.command tunnel

  local old_long_entry="$target_bin_dir/dequarantine"
  if [[ -f "$old_long_entry" ]] && grep -Eq 'jobs_dq_|jobs_dequarantine_|解除 macOS quarantine|com\.apple\.quarantine' "$old_long_entry" 2>/dev/null; then
    rm -f "$old_long_entry"
    note_echo "已移除旧长命令入口：$old_long_entry"
  fi

  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】cor.command cor
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】decode.command decode
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】ts.command ts
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】download.command download
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】jcode.command jcode
  retire_renamed_bin_entry code
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】codemap.command codemap
}
# 注册音视频格式转换命令入口。
install_media_bin_entries() {
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command to
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command mp4
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command mov
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command webm
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command mkv
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command avi
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command m4v
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command mp3
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command m4a
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command aac
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command wav
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command flac
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command ogg
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】to.command opus
}
# 注册环境管理、构建和发布相关命令入口。
install_development_bin_entries() {
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】install.command install
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】update.command update
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】shell.command shell
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】zz.command zz
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】x.command x
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】save.command save
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】rb.command rb
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】a.command a
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】b.command b
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】i.command i
  remove_obsolete_bin_entry "$target_bin_dir" flutter
  remove_obsolete_script_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】install_jdk17.command jdk17
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】fixfvm.command fixfvm
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】check1.command check1
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】check.command check
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】c.command c
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】d.command d
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】buildCheck.command buildCheck
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】apk.command apk
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】ipa.command ipa
  install_bin_entry "$target_scripts_dir" "$target_bin_dir" 【MacOS】config.command config
  install_flutter_run_bin_entry "$target_bin_dir"
}
# 输出同步结果，并由用户决定是否替换系统 .zshrc。
finish_environment_sync() {
  success_echo "已生成轻量入口文件：$target_zshrc_template"
  success_echo "已同步 Scripts 模块目录：$target_scripts_dir"

  prompt_replace_system_zshrc "$target_zshrc_template"

  if [[ -f "$HOME/.zshrc" ]]; then
    note_echo "当前已打开的终端：需在各自窗口执行 source ~/.zshrc，重新加载配置。"
    note_echo "新打开的终端：会自动加载 ~/.zshrc 中的最新配置，无需手动执行。"
  fi

  success_echo "同步完成"
  gray_echo "日志路径：$LOG_FILE"
}
# 编排脚本的高层业务流程。
# 初始化脚本运行环境，并集中承载原有的顶层执行逻辑。
initialize_script_runtime() {
  set -euo pipefail
  : > "$LOG_FILE"
}
# 编排脚本的高层业务流程。
# 首屏失败直接终止，避免errexit尚未启用时吞掉EOF或取消。
confirm_environment_install() {
  show_intro_and_wait || exit $?
}
# 入口只编排确认与既有高层职责，后续保留原errexit失败行为。
main() {
  confirm_environment_install # 先显示固定自述；取消、EOF或非TTY立即停止。
  initialize_script_runtime # 初始化 Shell 选项、日志、依赖和入口运行状态。
  prepare_install_paths # 执行 prepare_install_paths 对应的核心业务步骤。
  resolve_source_zshrc # 解析当前任务所需的路径、参数或运行上下文。
  validate_install_sources # 检查当前环境与执行条件是否满足脚本要求。
  prepare_install_dependencies # 执行 prepare_install_dependencies 对应的核心业务步骤。
  prepare_renamed_bin_backups # 在替换脚本目录前备份已知旧入口。
  prepare_target_directories # 执行 prepare_target_directories 对应的独立业务步骤。
  sync_core_files # 执行 sync_core_files 对应的核心业务步骤。
  sync_zsh_modules # 执行 sync_zsh_modules 对应的核心业务步骤。
  generate_target_zsh_files # 执行 generate_target_zsh_files 对应的独立业务步骤。
  install_general_bin_entries # 执行 install_general_bin_entries 对应的核心业务步骤。
  install_media_bin_entries # 执行 install_media_bin_entries 对应的核心业务步骤。
  install_development_bin_entries # 执行 install_development_bin_entries 对应的核心业务步骤。
  finish_environment_sync # 输出脚本执行结果、摘要和日志位置。
}

main "$@"
