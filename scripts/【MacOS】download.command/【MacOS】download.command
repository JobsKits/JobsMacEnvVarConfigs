#!/bin/zsh
# 脚本自述：
# - 脚本名称：【MacOS】download.command
# - 核心用途：执行媒体下载；默认优先使用 yt-dlp，失败后可自动兜底到自建 cobalt API。
# - 影响范围：会在当前目录写入下载文件，并通过网络访问目标媒体站点或已配置的 cobalt API。
# - 运行提示：按回车开始。下载中按 Ctrl+C 停止，自动删除本轮未完成的文件。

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
  local jobs_list_key='' jobs_list_prefix='' jobs_list_direction=''
  [[ -t 0 ]] || return 130
  print -u2 -n -r -- "$(jobs_prompt_render '按回车继续；← 返回功能菜单；Esc / Ctrl+C 取消：')"
  while true; do
    IFS= read -rsk1 jobs_list_key || return 130
    case "$jobs_list_key" in
      $'\r'|$'\n') print -u2; return 0 ;;
      $'\e')
        jobs_list_prefix=''
        IFS= read -rsk1 -t 0.12 jobs_list_prefix || { print -u2; return 130; }
        case "$jobs_list_prefix" in
          '['|'O')
            jobs_list_direction=''
            IFS= read -rsk1 -t 0.12 jobs_list_direction || { print -u2; return 130; }
            [[ "$jobs_list_direction" != D ]] || { print -u2; return 20; }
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
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        output = output substr(visible, idx, 1)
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
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        output = output substr(visible, idx, 1)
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
  print -r -- "核心用途：媒体下载；默认 yt-dlp 优先，失败后可兜底自建 cobalt API。" | jobs_intro_style body
  print -r -- "运行策略：download URL 保持原 yt-dlp 体验；download --cobalt URL 可强制 cobalt。" | jobs_intro_style body
  print -r -- "影响范围：会在当前目录写入下载文件，并访问目标站点或配置的 API。" | jobs_intro_style body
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
  download --backend auto <url>
  download --backend yt-dlp <url> [yt-dlp 参数...]
  download --backend cobalt <url>
  download --cobalt <url>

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
  jobs_download_normalize_backend
}
# 从透传参数中提取第一个 http/https URL，供 cobalt API 使用。
jobs_download_pick_source_url() {
  emulate -L zsh

  local item
  for item in "${JOBS_DOWNLOAD_FORWARD_ARGS[@]}"; do
    case "$item" in
      http://*|https://*)
        JOBS_DOWNLOAD_SOURCE_URL="$item"
        return 0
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
    warn_echo "已按 JOBS_DOWNLOAD_ALLOW_PUBLIC_COBALT=1 使用公开 cobalt API；官方不建议把公开实例作为项目默认后端。"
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
    curl -fL --retry 2 --connect-timeout 15 -o "$item_dir/media" -- "$url" || return $?
    staged_file="$item_dir/media"
  else
    info_echo "cobalt: 下载远端文件名"
    curl -fL --retry 2 --connect-timeout 15 --output-dir "$item_dir" -OJ -- "$url" || return $?
    files=( "$item_dir"/*(DN.) )
    if (( ${#files} != 1 )); then
      error_echo "cobalt: 无法确定下载完成的文件"
      return 1
    fi
    staged_file="${files[1]}"
    safe_filename="${staged_file:t}"
  fi

  while true; do
    target_path="$(jobs_download_unique_path "$PWD/$safe_filename")"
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
  command cat > "$plugin_dir/jobs_download_staging.py" <<'EOFPLUGIN'
import os
import signal
import tempfile

from yt_dlp.postprocessor.common import PostProcessor


class JobsDownloadStagingPP(PostProcessor):
    def __init__(self, downloader):
        super().__init__(downloader)
        self.output_path = downloader.get_output_path
        self.stages = {}
        self.registry = os.path.join(os.environ['JOBS_DOWNLOAD_WORK'], 'stages')
        downloader.get_output_path = self.staged_output_path
        signal.signal(signal.SIGINT, self.interrupt)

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
                record = os.fsencode(stage) + f'\0{identity.st_dev}:{identity.st_ino}\0'.encode()
                with open(self.registry, 'ab', buffering=0) as registry:
                    registry.write(record)
            except BaseException:
                os.rmdir(stage)
                raise
            self.stages[directory] = stage
        return os.path.join(self.stages[directory], name)

    def run(self, info):
        return [], info
EOFPLUGIN
}
# 调用 yt-dlp，并自动使用默认浏览器 cookies。
jobs_download_run_ytdlp() {
  emulate -L zsh

  if ! command -v yt-dlp >/dev/null 2>&1; then
    error_echo "download: yt-dlp not found"
    warn_echo "install: brew install yt-dlp"
    return 127
  fi

  local browser
  browser="$(jobs_detect_default_browser_for_ytdlp)"
  if [[ -z "$browser" ]]; then
    warn_echo "download: 未识别默认浏览器，回退使用 chrome cookies"
    browser="chrome"
  fi
  info_echo "download: using yt-dlp cookies from browser: $browser"
  if ! jobs_download_prepare_ytdlp_plugin; then
    error_echo "download: 无法准备 yt-dlp 下载暂存"
    return 1
  fi
  JOBS_DOWNLOAD_WORK="$download_work" yt-dlp --cookies-from-browser "$browser" "$@" \
    --plugin-dirs "$download_work/plugins" --use-postprocessor JobsDownloadStaging:when=video
}
# 调用已配置的 cobalt API，并把响应里的媒体文件下载到当前目录。
jobs_download_run_cobalt() {
  emulate -L zsh

  if [[ -z "$JOBS_DOWNLOAD_SOURCE_URL" ]]; then
    error_echo "cobalt: 需要传入 http/https URL"
    return 2
  fi
  if ! command -v curl >/dev/null 2>&1; then
    error_echo "cobalt: curl 不存在，无法调用 API"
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

  info_echo "cobalt: POST ${api}"
  curl "${curl_args[@]}"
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

  local ytdlp_status
  if command -v yt-dlp >/dev/null 2>&1; then
    jobs_download_run_ytdlp "$@"
    ytdlp_status=$?
    (( ytdlp_status == 0 )) && return 0
    case "$ytdlp_status" in
      129|130|143) return "$ytdlp_status" ;;
    esac
    warn_echo "download: yt-dlp 下载失败，exit=${ytdlp_status}"
  else
    ytdlp_status=127
    warn_echo "download: 未检测到 yt-dlp"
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
# 在独立子 Shell 执行下载，退出清理不会改动调用方的信号处理。
download() (
  emulate -L zsh

  local download_work="" cobalt_stage=""
  jobs_download_parse_args "$@" || return $?
  if [[ "$JOBS_DOWNLOAD_SHOW_HELP" == 1 || ${#JOBS_DOWNLOAD_FORWARD_ARGS} == 0 ]]; then
    jobs_download_dispatch
    return $?
  fi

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
