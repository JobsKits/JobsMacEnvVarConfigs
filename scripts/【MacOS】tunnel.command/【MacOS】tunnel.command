#!/bin/zsh -f
# 用途：将用户选定的本地 HTTP(S) 服务或文件夹临时映射到公网。
# 影响：在当前 macOS 登录会话启动独立 ngrok 任务；可保留后台或主动停止。
# 运行提示：关窗后在桌面选择是否结束共享，关机或重启后须手动重新开启。
# shell: zsh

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
    jobs_terminal_style_run /bin/zsh -f "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

# >>> Jobs list parent confirmation >>>
# 左方向键把控制权交回已有的 list，不启动第二份菜单。
jobs_list_confirm_start() {
  emulate -L zsh
  local jobs_list_has_text=0
  local jobs_list_key='' jobs_list_prefix='' jobs_list_direction='' jobs_list_position
  local -F jobs_list_drain_until
  [[ -t 0 ]] || return 130
  jobs_prompt_render '按回车继续；← 返回功能菜单；Esc / Ctrl+C 取消：' >&2
  while true; do
    IFS= read -rsk1 jobs_list_key || return 130
    case "$jobs_list_key" in
      $'\r'|$'\n')
        print -u2
        (( jobs_list_has_text )) || return 0
        jobs_list_has_text=0
        print -u2 -n -r -- "$(jobs_prompt_render '按回车继续；← 返回功能菜单；Esc / Ctrl+C 取消：')"
        ;;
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
      $'\003'|$'\004') print -u2; return 130 ;;
      *) jobs_list_has_text=1 ;;
    esac
  done
}
jobs_list_intro_read() {
  if [[ "${JOBS_LIST_PARENT_MENU:-}" != list ]]; then
    local jobs_intro_answer
    while true; do
      IFS= builtin read -r "jobs_intro_answer?$(jobs_prompt_render '按回车继续，Ctrl+C 取消：')" || return 130
      [[ -z "$jobs_intro_answer" ]] && return 0
    done
  fi
  local jobs_list_confirm_status=0
  jobs_list_confirm_start || jobs_list_confirm_status=$?
  (( jobs_list_confirm_status == 0 )) || exit "$jobs_list_confirm_status"
}
# <<< Jobs list parent confirmation <<<

SCRIPT_PATH=""
STATE_ROOT=""
JOB_DOMAIN=""
JOB_PREFIX="com.jobskits.macenv.tunnel"
JOBS_LIST_BACK_CODE=20
USE_COLOR=0
NGROK_BIN=""
NGROK_CONFIG=""
NGROK_CONFIG_VERSION=""
JQ_BIN=""
SHARE_ID=""
UPSTREAM=""
PUBLIC_URL=""
RUN_ID=""

# 输出高亮提示并保留普通终端的纯文本形式。
show_prompt() {
  if (( USE_COLOR )); then
    printf '\033[1;31m%s\033[0m' "$1"
  else
    printf '%s' "$1"
  fi
}
# 输出真实地址，便于终端识别和复制。
show_url() {
  if (( USE_COLOR )); then
    printf '\033[32;4m%s\033[0m' "$1"
  else
    printf '%s' "$1"
  fi
}
# 先展示用途和公开边界，接受回车或返回上级菜单。
show_script_intro_and_wait() {
  [[ "${1:-}" == --worker ]] && return 0
  local dependency_note='选择开启共享时会检查 ngrok 和 jq，自动补齐缺失或损坏的工具。'
  if [[ -t 0 && -t 1 && -n "${TERM:-}" && "$TERM" != dumb && ! -v NO_COLOR &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
     ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    USE_COLOR=1
    printf '\033[1;32m%s\033[0m\n' '脚本名称：【MacOS】tunnel.command'
    printf '\033[0;32m%s\033[0m\n' '用途：将本地 HTTP(S) 服务或选定文件夹临时映射到公网。' \
      "$dependency_note" '关闭终端可选择保留或结束共享，关机或重启后需重新开启。'
  else
    print -rl -- '脚本名称：【MacOS】tunnel.command' \
      '用途：将本地 HTTP(S) 服务或选定文件夹临时映射到公网。' \
      "$dependency_note" '关闭终端可选择保留或结束共享，关机或重启后需重新开启。'
  fi
  if (( ${USE_COLOR:-0} )); then
    printf '\033[0;32m状态与日志目录：%s\033[0m\n' "$HOME/Library/Caches/JobsMacEnv/tunnel"
  else
    printf '状态与日志目录：%s\n' "$HOME/Library/Caches/JobsMacEnv/tunnel"
  fi
  if [[ ! -t 0 || ! -t 1 || $# -ne 0 ]]; then
    print -u2 -r -- '请在交互终端运行 tunnel。'
    return 1
  fi

  jobs_list_intro_read || return $?
}
# 初始化当前登录会话的私有状态目录，所有写入在确认之后。
initialize_runtime() {
  setopt NO_NOMATCH PIPE_FAIL EXTENDED_GLOB
  umask 077
  SCRIPT_PATH="${${(%):-%x}:A}"
  [[ "${1:-}" == --worker ]] && return 0
  local boot_id=""
  boot_id="$(/usr/sbin/sysctl -n kern.bootsessionuuid)" || return 1
  [[ "$boot_id" == [[:xdigit:]-]## ]] || return 1
  STATE_ROOT="$HOME/Library/Caches/JobsMacEnv/tunnel/$boot_id"
  JOB_DOMAIN="gui/$EUID"
  /bin/launchctl print "$JOB_DOMAIN" >/dev/null 2>&1 || {
    print -u2 -r -- '需要当前用户的 macOS 图形登录会话。'
    return 1
  }
  /bin/mkdir -p "$STATE_ROOT" && [[ -O "$STATE_ROOT" && ! -L "$STATE_ROOT" ]] || return 1
  STATE_ROOT="${STATE_ROOT:A}"
  : >> "$STATE_ROOT/lock" || return 1
  zmodload zsh/system || return 1
  trap 'exit 130' INT
  trap 'exit 129' HUP
  trap 'exit 143' TERM
}
# 校验能用于编号和 launchd 标签的短数字。
valid_id() {
  [[ "$1" == [1-9] || "$1" == [1-9][0-9] ]]
}
# 核对加载的任务确实指向本次开机目录里的 Jobs 配置。
managed_job() {
  local id="$1" details
  details="$(/bin/launchctl print "$JOB_DOMAIN/$JOB_PREFIX.$id" 2>/dev/null)" || return 1
  [[ "$details" == *$'\n\t'"path = $STATE_ROOT/$id/job.plist"$'\n'* ]]
}
# 优先保留较短的空闲数字编号。
next_id() {
  local id
  for id in {1..99}; do
    if ! /bin/launchctl print "$JOB_DOMAIN/$JOB_PREFIX.$id" >/dev/null 2>&1 ||
      { managed_job "$id" && [[ -f "$STATE_ROOT/$id/result" ]]; }; then
      print -r -- "$id"
      return 0
    fi
  done
  return 1
}
# 保持 Homebrew 自举独立可运行，复用当前入口的终端输出。
jobs_prompt_output() {
  "$@"
}
jobs_prompt_render() {
  if [[ -t 0 && -t 2 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
     ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    printf '\033[1;31m%s\033[0m' "$1"
  else
    printf '%s' "$1"
  fi
}
jobs_prompt_tee() {
  /usr/bin/tee -a "$1"
}

jobs_brew_note() {
  jobs_tunnel_status "ℹ $*"
}

jobs_tunnel_status() {
  local message="$*" visible=""
  if [[ -t 2 && -z ${NO_COLOR+x} && ${TERM:-dumb} != dumb && ${PLAIN_OUTPUT:-0} != 1 && ${IS_SOURCETREE_RUNTIME:-0} != 1 ]] &&
     ! /usr/bin/env | LC_ALL=C /usr/bin/grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    visible="$message"
    if [[ "$message" =~ '退出码[：: ]+(-?[0-9]+)' ]]; then
      local number="$match[1]" shade=$'\033[1;31m' label="$MATCH"
      [[ "$number" != 0 ]] || shade=$'\033[1;32m'
      local restore_style=$'\033[0m'
      visible="${message/$label/${label%$number}$shade$number$restore_style}"
    fi
  fi
  print -u2 -r -- "${visible:-$message}"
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

# 依次尝试 PATH 和常见安装前缀，跳过能找到但无法执行当前任务的程序。
find_tunnel_tool() {
  local tool="$1" candidate prefix version
  local -a candidates
  candidates=("${(@f)$(whence -pa "$tool" 2>/dev/null)}")
  for prefix in "${JOBS_HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local \
    "${JOBS_HOMEBREW_INSTALL_PREFIX:-$HOME/.local/homebrew}" "$HOME/.homebrew"; do
    [[ -n "$prefix" ]] || continue
    candidates+=("$prefix/bin/$tool")
    [[ "$tool" != jq ]] || candidates+=("$prefix/opt/jq/bin/jq")
  done
  for candidate in "${candidates[@]}"; do
    [[ "$candidate" == /* && -x "$candidate" ]] || continue
    case "$tool" in
      ngrok)
        version="$("$candidate" version 2>/dev/null)" || continue
        [[ "$version" =~ 'version ([0-9]+)\.' ]] && (( match[1] >= 3 )) || continue
        "$candidate" http --help >/dev/null 2>&1 || continue
        ;;
      jq)
        "$candidate" -ne --unbuffered '("a b" | @uri) == "a%20b" and ("ERR_NGROK_123" | scan("ERR_NGROK_[0-9]+")) == "ERR_NGROK_123"' >/dev/null 2>&1 || continue
        ;;
      *) return 1 ;;
    esac
    print -r -- "$candidate"
    return 0
  done
  return 1
}

prepare_share_tools() {
  local LOG_FILE="$STATE_ROOT/dependencies.log"
  NGROK_BIN="$(find_tunnel_tool ngrok)" || NGROK_BIN=''
  JQ_BIN="$(find_tunnel_tool jq)" || JQ_BIN=''
  if [[ -n "$NGROK_BIN" && -n "$JQ_BIN" ]]; then
    return 0
  fi

  if ! JOBS_HOMEBREW_BIN="$(jobs_brew_find)"; then
    jobs_brew_note '开启共享需要的工具尚未就绪，先准备 Homebrew。'
    ( jobs_brew_install_or_exit ) || return $?
    JOBS_HOMEBREW_BIN="$(jobs_brew_find)" || return $?
  fi
  jobs_brew_activate || return $?
  jobs_brew_install_required_package "$JOBS_HOMEBREW_BIN" --cask ngrok find_tunnel_tool || return $?
  jobs_brew_install_required_package "$JOBS_HOMEBREW_BIN" --formula jq find_tunnel_tool || return $?
  rehash
  NGROK_BIN="$(find_tunnel_tool ngrok)" && JQ_BIN="$(find_tunnel_tool jq)"
}

# 仅首次配置时接受用户本人的 Authtoken，交给 ngrok 保存，不覆盖已有配置。
configure_ngrok_account() {
  emulate -L zsh
  unsetopt XTRACE VERBOSE
  local config_file token
  for config_file in "$HOME/Library/Application Support/ngrok/ngrok.yml" \
    "${XDG_CONFIG_HOME:-$HOME/.config}/ngrok/ngrok.yml" "$HOME/.ngrok2/ngrok.yml"; do
    if [[ -e "$config_file" || -L "$config_file" ]]; then
      print -u2 -r -- "ngrok 现有配置未通过检查：$config_file。请先核对该文件，再重试开启共享。"
      return 1
    fi
  done
  [[ -t 0 ]] || return 1
  print -u2 -r -- '首次使用需绑定自己的 ngrok 账号，可在 https://dashboard.ngrok.com/get-started/your-authtoken 取得 Authtoken。'
  show_prompt '粘贴 Authtoken（输入不回显，直接回车返回）：' >&2
  if ! IFS= read -rs token || [[ -z "$token" ]]; then
    print -u2
    return 1
  fi
  print -u2
  "$NGROK_BIN" config add-authtoken "$token" >/dev/null 2>&1 || {
    print -u2 -r -- 'ngrok 未能保存 Authtoken，请检查账号提供的令牌和配置目录权限。'
    return 1
  }
}

find_ngrok_config() {
  local config_report=""
  if ! config_report="$("$NGROK_BIN" config check 2>/dev/null)"; then
    configure_ngrok_account || return $?
    config_report="$("$NGROK_BIN" config check 2>/dev/null)" || {
      print -u2 -r -- 'ngrok 写入账号配置后未通过复检。'
      return 1
    }
  fi
  NGROK_CONFIG="${config_report#*Valid configuration file at }"
  if [[ ! -f "$NGROK_CONFIG" ]]; then
    print -u2 -r -- '无法定位 ngrok 的默认配置，请检查 ngrok config check 的输出。'
    return 1
  fi
  NGROK_CONFIG_VERSION="$(/usr/bin/sed -nE "s/^version:[[:space:]]*['\"]?([23])['\"]?([[:space:]]|$).*/\\1/p" "$NGROK_CONFIG")"
  [[ "$NGROK_CONFIG_VERSION" == 2 || "$NGROK_CONFIG_VERSION" == 3 ]] || {
    print -u2 -r -- '需要 ngrok v2 或 v3 格式的配置文件。'
    return 1
  }
}
# 接受现有文件夹的原始路径或 Finder 拖入的转义路径。
resolve_directory() {
  local directory="$1" linked_path=""
  local -a words
  if [[ ! -d "$directory" ]]; then
    words=(${(z)directory})
    (( ${#words} == 1 )) || return 1
    directory="${(Q)words[1]}"
  fi
  [[ -d "$directory" && -r "$directory" && -x "$directory" && "$directory" != *[[:cntrl:]]* ]] || return 1
  directory="${directory:A}"
  [[ "$directory" != / && "$directory" != "${HOME:A}" ]] || return 1
  linked_path="$(/usr/bin/find "$directory" -type l -print -quit)" || return 1
  if [[ -n "$linked_path" ]]; then
    print -u2 -r -- '文件夹内含有符号链接，请选择只包含拟公开内容的文件夹。'
    return 1
  fi
  print -r -- "$directory"
}
# 校验端口和域名源站，拒绝被误当作 CLI 参数或带凭据的 URL。
resolve_http_origin() {
  local origin="$1" port=""
  local origin_pattern='^https?://(\[[0-9A-Fa-f:.]+\]|[A-Za-z0-9_][A-Za-z0-9_.-]*)(:([0-9]{1,5}))?/?$'
  if [[ "$origin" == <1-65535> && ${#origin} -le 5 ]]; then
    print -r -- "http://127.0.0.1:$origin"
    return 0
  fi
  [[ "$origin" =~ $origin_pattern ]] || return 1
  port="${match[3]}"
  [[ -z "$port" || "$port" == <1-65535> ]] || return 1
  print -r -- "${origin%/}"
}
# 读取将公开的源站与短域名，并在启动前展示最终范围。
read_share_options() {
  local kind="" target="" suffix="" choice="" default_id="" directory=""
  local domain_pattern='^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$'
  show_prompt '分享类型 [1] 本地 HTTP(S) 服务 [2] 文件夹：'
  IFS= read -r kind || return 1
  case "$kind" in
    1)
      show_prompt '输入端口或本地 HTTP(S) 源站，例如 8080 或 http://demo.local:8080：'
      IFS= read -r target || return 1
      UPSTREAM="$(resolve_http_origin "$target")" || {
        print -u2 -r -- '请输入有效端口或不含路径、账号、密码的 HTTP(S) 源站。'
        return 1
      }
      ;;
    2)
      show_prompt '输入或拖入要公开的文件夹：'
      IFS= read -r target || return 1
      directory="$(resolve_directory "$target")" || {
        print -u2 -r -- '请选择可读取的单个文件夹。'
        return 1
      }
      UPSTREAM="$("$JQ_BIN" -nr --arg directory "$directory" '$directory | @uri | gsub("%2F"; "/")')" || return 1
      UPSTREAM="file://$UPSTREAM"
      ;;
    *) return 1 ;;
  esac
  default_id="$(next_id)" || {
    print -u2 -r -- '编号已用完，请先结束一项共享。'
    return 1
  }
  show_prompt "短编号 1–99（回车使用 $default_id）："
  IFS= read -r SHARE_ID || return 1
  SHARE_ID="${SHARE_ID:-$default_id}"
  valid_id "$SHARE_ID" || {
    print -u2 -r -- '编号须为 1–99，开头不填 0。'
    return 1
  }
  show_prompt '已获准的域名后缀，例如 ngrok.io 或自己的短域名（回车使用 ngrok 分配的域名）：'
  IFS= read -r suffix || return 1
  PUBLIC_URL=""
  if [[ -n "$suffix" ]]; then
    suffix="${(L)suffix}"
    if [[ ${#suffix} -gt 250 || ! "$suffix" =~ $domain_pattern ]]; then
      print -u2 -r -- '请输入域名后缀，不含协议、端口或路径。'
      return 1
    fi
    PUBLIC_URL="https://$SHARE_ID.$suffix"
  fi

  printf '本次公开 [%s] %s\n' "$SHARE_ID" "${directory:-$UPSTREAM}"
  printf '公网地址 '
  if [[ -n "$PUBLIC_URL" ]]; then
    show_url "$PUBLIC_URL"
    print
  else
    print -r -- '使用 ngrok 为账号分配的域名'
  fi
  if [[ "$kind" == 2 ]]; then
    print -r -- '文件夹的子目录和隐藏文件也会公开。请检查内容，运行期间避免加入符号链接。'
  fi
  print -r -- '公网访客可访问此目标。请确认该服务或目录适合公开。'
  show_prompt '按回车开启公网共享，Ctrl+C 取消：'
  IFS= read -r choice && [[ -z "$choice" ]]
}
# 生成本轮临时 ngrok 配置，只覆盖日志和本机检查界面选项。
write_ngrok_overlay() {
  local overlay="$1"
  if [[ "$NGROK_CONFIG_VERSION" == 3 ]]; then
    printf 'version: 3\nagent:\n  web_addr: false\n  update_check: false\n' >| "$overlay"
  else
    printf 'version: "2"\nweb_addr: false\nupdate_check: false\n' >| "$overlay"
  fi
}
# 生成只在当前登录会话手工加载的任务，不创建开机启动入口。
write_job_plist() {
  local id="$1" slot="$2" owner_start="$3" plist="$2/job.plist" argument
  local -a arguments=(/bin/zsh -f "$SCRIPT_PATH" --worker "$slot" "$id" "$$" "$owner_start" "$NGROK_BIN" "$NGROK_CONFIG" "$UPSTREAM" "$PUBLIC_URL" "$JQ_BIN")
  /usr/bin/plutil -create xml1 "$plist" &&
    /usr/bin/plutil -insert Label -string "$JOB_PREFIX.$id" "$plist" &&
    /usr/bin/plutil -insert RunAtLoad -bool YES "$plist" &&
    /usr/bin/plutil -insert KeepAlive -bool NO "$plist" &&
    /usr/bin/plutil -insert ProgramArguments -array "$plist" || return 1
  for argument in "${arguments[@]}"; do
    /usr/bin/plutil -insert ProgramArguments -string "$argument" -append "$plist" || return 1
  done
}
# 串行保留编号和加载任务，完整结束旧任务后才能复用编号。
start_share() (
  local id="$1" slot="$STATE_ROOT/$1" service="$JOB_DOMAIN/$JOB_PREFIX.$1" lock_fd owner_start
  zsystem flock -t 3 -f lock_fd "$STATE_ROOT/lock" || return 1
  if /bin/launchctl print "$service" >/dev/null 2>&1; then
    if ! managed_job "$id" || [[ ! -f "$slot/result" ]]; then
      print -u2 -r -- "编号 $id 已被占用。"
      return 1
    fi
    /bin/launchctl bootout "$service" || return 1
  fi
  /bin/mkdir -p "$slot" && [[ -O "$slot" && ! -L "$slot" ]] || return 1
  local record
  for record in ready result keep decision; do
    [[ ! -e "$slot/$record" ]] || /bin/unlink "$slot/$record" || return 1
  done
  : >| "$slot/events.log" || return 1
  print -r -- "$UPSTREAM" >| "$slot/upstream" || return 1
  print -r -- "$RUN_ID" >| "$slot/generation" || return 1
  owner_start="$(LC_ALL=C /bin/ps -p "$$" -o lstart=)" && [[ -n "$owner_start" ]] || return 1
  write_ngrok_overlay "$slot/ngrok.yml" && write_job_plist "$id" "$slot" "$owner_start" || return 1
  /bin/launchctl bootstrap "$JOB_DOMAIN" "$slot/job.plist"
)
# 只卸载本轮注册的共享，launchd 同时回收 ngrok 与等待中的对话框。
stop_share() (
  local id="$1" generation="${2:-}" slot="$STATE_ROOT/$1" lock_fd
  valid_id "$id" || return 1
  zsystem flock -t 3 -f lock_fd "$STATE_ROOT/lock" || return 1
  if managed_job "$id"; then
    if [[ -n "$generation" && "$generation" != "$(< "$slot/generation")" ]]; then
      print -u2 -r -- "共享 [$id] 已更换，请重新查看列表。"
      return 1
    fi
    /bin/launchctl bootout "$JOB_DOMAIN/$JOB_PREFIX.$id"
  else
    print -u2 -r -- "未找到由本工具启动的共享 [$id]。"
    return 1
  fi
)
# 将保留决定写给当前共享，避免干扰后来复用同一个编号的任务。
keep_share() (
  local id="$1" slot="$STATE_ROOT/$1" lock_fd
  zsystem flock -t 3 -f lock_fd "$STATE_ROOT/lock" || return 1
  if managed_job "$id" && [[ ! -f "$slot/result" && "$RUN_ID" == "$(< "$slot/generation")" ]]; then
    : >| "$slot/keep"
  else
    print -u2 -r -- "共享 [$id] 已结束或更换，请重新查看列表。"
    return 1
  fi
)
# 使用原属终端进程的启动时间，避免 PID 被复用后误判成终端仍打开。
controller_alive() {
  local observed
  observed="$(LC_ALL=C /bin/ps -p "$1" -o lstart= 2>/dev/null)" &&
    [[ "$observed" == "$2" ]]
}
# 在图形会话询问去留。30 秒未选择、Esc 或对话框出错均结束共享。
ask_after_terminal_closes() {
  /usr/bin/osascript - "$1" "$2" <<'APPLESCRIPT'
on run argv
  set messageText to "是否结束共享 [" & item 1 of argv & "]？" & linefeed & item 2 of argv & linefeed & linefeed & ¬
    "保留后可通过 tunnel 随时结束。关机或重启后需要重新开启。30 秒内未选择将结束共享。"
  set answer to display dialog messageText with title "JobsMacEnv 内网穿透" buttons {"结束共享", "保留后台"} default button "结束共享" giving up after 30
  if not (gave up of answer) and button returned of answer is "保留后台" then
    return "keep"
  end if
  return "stop"
end run
APPLESCRIPT
}
# 从代理日志提取可信公网地址和错误码，原始输出可能含凭据，不写盘。
run_ngrok() {
  local slot="$1" bin="$2" config="$3" upstream="$4" requested_url="$5" event payload
  local -a arguments=(http "$upstream" --config "$config" --config "$slot/ngrok.yml" --log stdout --log-format json --log-level info --inspect=false)
  [[ "$upstream" == file://* ]] || arguments+=(--host-header=rewrite)
  [[ -z "$requested_url" ]] || arguments+=(--url "$requested_url")
  "$bin" "${arguments[@]}" 2>&1 |
    "$JQ_BIN" -Rr --unbuffered '
      . as $line | (fromjson? // {}) as $entry |
      if $entry.msg == "started tunnel" and ($entry.url | type == "string") then
        ["ready", $entry.url] | @tsv
      else
        $line | scan("ERR_NGROK_[0-9]+") | ["error", .] | @tsv
      end' |
    while IFS=$'\t' read -r event payload; do
      if [[ "$event" == ready && "$payload" =~ '^https://[A-Za-z0-9][A-Za-z0-9.-]+$' &&
        ( -z "$requested_url" || "$payload" == "$requested_url" ) ]]; then
        print -r -- "$payload" >| "$slot/ready.new" && /bin/mv -f "$slot/ready.new" "$slot/ready"
        printf '已取得公网地址 %s\n' "$payload" >> "$slot/events.log"
      elif [[ "$event" == error ]]; then
        print -r -- "$payload" >> "$slot/events.log"
      fi
    done
}
# 由临时 launchd 任务持有共享，终端关闭后才调度桌面确认。
run_worker() {
  local slot="$1" id="$2" owner="$3" owner_start="$4" bin="$5" config="$6" upstream="$7" requested_url="$8"
  local runner deadline=$(( SECONDS + 35 )) selection="" dialog_pid=""
  JQ_BIN="$9"
  [[ -O "$slot" && -f "$slot/job.plist" ]] || return 1
  run_ngrok "$slot" "$bin" "$config" "$upstream" "$requested_url" &
  runner=$!
  while kill -0 "$runner" 2>/dev/null; do
    if [[ ! -s "$slot/ready" ]]; then
      if (( SECONDS >= deadline )) || ! controller_alive "$owner" "$owner_start"; then
        print -r -- '公网共享启动中止。' >| "$slot/result"
        return 1
      fi
    elif [[ ! -f "$slot/keep" ]] && ! controller_alive "$owner" "$owner_start"; then
      (
        ask_after_terminal_closes "$id" "$(< "$slot/ready")" >| "$slot/decision" 2>/dev/null
      ) &
      dialog_pid=$!
      while kill -0 "$dialog_pid" 2>/dev/null && kill -0 "$runner" 2>/dev/null; do
        /bin/sleep 1
      done
      if kill -0 "$runner" 2>/dev/null && [[ -f "$slot/decision" ]]; then
        selection="$(< "$slot/decision")"
      fi
      if [[ "$selection" == keep ]]; then
        : >| "$slot/keep"
        print -r -- '关闭终端后保留后台共享。' >> "$slot/events.log"
      else
        print -r -- '关闭终端后结束共享。' >| "$slot/result"
        return 0
      fi
    fi
    /bin/sleep 1
  done
  print -r -- 'ngrok 已退出。' >| "$slot/result"
}
# 展示当前开机且由本工具管理的映射，支持在新终端按编号停止。
list_shares() {
  local slot id found=0
  for slot in "$STATE_ROOT"/<1-99>(Nn/); do
    id="${slot:t}"
    managed_job "$id" && [[ ! -f "$slot/result" ]] || continue
    found=1
    printf '[%s] %s  ' "$id" "$(< "$slot/upstream")"
    if [[ -s "$slot/ready" ]]; then
      show_url "$(< "$slot/ready")"
      [[ ! -f "$slot/keep" ]] || printf '（后台）'
    else
      printf '启动中'
    fi
    print
  done
  (( found )) || print -r -- '当前没有运行中的共享。'
}
# 等待实际公网地址，并让终端内直接选择停止或保留。
watch_share() {
  local id="$1" slot="$STATE_ROOT/$1" answer="" deadline=$(( SECONDS + 38 ))
  print -r -- '正在连接 ngrok…'
  while [[ ! -s "$slot/ready" && ! -f "$slot/result" && "$RUN_ID" == "$(< "$slot/generation")" ]] &&
    (( SECONDS < deadline )); do
    /bin/sleep 1
  done
  if [[ "$RUN_ID" != "$(< "$slot/generation")" ]]; then
    print -u2 -r -- "共享 [$id] 已更换，请重新查看列表。"
    return 1
  elif [[ -f "$slot/result" || ! -s "$slot/ready" ]] || ! managed_job "$id"; then
    print -u2 -r -- "未建立公网共享。请检查 ngrok 账号配置及域名权限。日志：$slot/events.log"
    /usr/bin/tail -n 6 "$slot/events.log" >&2
    managed_job "$id" && stop_share "$id" "$RUN_ID" >/dev/null 2>&1
    return 1
  fi
  printf '共享 [%s] ' "$id"
  show_url "$(< "$slot/ready")"
  print
  print -r -- '关闭终端或按 Ctrl+C 后，桌面会询问是否结束共享。关机或重启后需重新开启。'
  while managed_job "$id" && [[ ! -f "$slot/result" && "$RUN_ID" == "$(< "$slot/generation")" ]]; do
    show_prompt '[1] 保留后台并返回  [2] 结束共享并返回：'
    IFS= read -r answer || return 0
    case "$answer" in
      1)
        keep_share "$id" || return 1
        print -r -- "共享 [$id] 已保留在后台。"
        return 0
        ;;
      2)
        stop_share "$id" "$RUN_ID" || return 1
        print -r -- "共享 [$id] 已结束。"
        return 0
        ;;
    esac
  done
}
# 编排启动、查看和停止现有共享。
run_business() {
  if [[ "${1:-}" == --worker ]]; then
    shift
    run_worker "$@"
    return $?
  fi
  local action="" id="" dependency_status
  while true; do
    show_prompt '[1] 开启共享  [2] 查看共享  [3] 结束共享  [回车] 返回：'
    IFS= read -r action || return 0
    case "$action" in
      1)
        dependency_status=0
        prepare_share_tools || dependency_status=$?
        case "$dependency_status" in
          0) ;;
          129|130|143) return "$dependency_status" ;;
          *)
            jobs_tunnel_status "开启共享所需工具未准备完成（退出码 $dependency_status）。"
            continue
            ;;
        esac
        find_ngrok_config && read_share_options && RUN_ID="$(/usr/bin/uuidgen)" &&
          start_share "$SHARE_ID" && watch_share "$SHARE_ID"
        ;;
      2) list_shares ;;
      3)
        list_shares
        show_prompt '输入要结束的共享编号：'
        IFS= read -r id || return 0
        if valid_id "$id" && stop_share "$id"; then
          print -r -- "共享 [$id] 已结束。"
        elif ! valid_id "$id"; then
          print -u2 -r -- '请输入 1–99 的共享编号。'
        fi
        ;;
      '')
        [[ "${JOBS_LIST_PARENT_MENU:-}" != list ]] || return "$JOBS_LIST_BACK_CODE"
        return 0
        ;;
    esac
  done
}
# 编排自述、运行环境与共享管理。
main() {
  show_script_intro_and_wait "$@" || return $? # 在执行前说明公网共享和退出方式。
  initialize_runtime "$@" || return $? # 准备当前登录会话的私有状态。
  run_business "$@" # 管理映射或执行已注册的后台任务。
}

main "$@"
