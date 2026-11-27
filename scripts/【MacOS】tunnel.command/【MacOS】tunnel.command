#!/bin/zsh -f
# 用途：将用户选定的本地 HTTP(S) 服务或文件夹临时映射到公网。
# 影响：在当前 macOS 登录会话启动独立 ngrok 任务；可保留后台或主动停止。
# 运行提示：关窗后在桌面选择是否结束共享，关机或重启后须手动重新开启。
# shell: zsh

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
  local jobs_list_key='' jobs_list_prefix='' jobs_list_direction=''
  [[ -t 0 ]] || return 130
  show_prompt '按回车继续；← 返回功能菜单；Esc / Ctrl+C 取消：' >&2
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
  if [[ -t 0 && -t 1 && -n "${TERM:-}" && "$TERM" != dumb && ! -v NO_COLOR ]]; then
    USE_COLOR=1
    printf '\033[1;31m%s\033[0m\n' '脚本名称：【MacOS】tunnel.command'
    printf '\033[0;34m%s\033[0m\n' '用途：将本地 HTTP(S) 服务或选定文件夹临时映射到公网。' \
      '关闭终端可选择保留或结束共享，关机或重启后需重新开启。'
  else
    print -rl -- '脚本名称：【MacOS】tunnel.command' \
      '用途：将本地 HTTP(S) 服务或选定文件夹临时映射到公网。' \
      '关闭终端可选择保留或结束共享，关机或重启后需重新开启。'
  fi
  printf '状态与日志目录：%s\n' "$HOME/Library/Caches/JobsMacEnv/tunnel"
  if [[ ! -t 0 || ! -t 1 || $# -ne 0 ]]; then
    print -u2 -r -- '请在交互终端运行 tunnel。'
    return 1
  fi

  local answer=""
  if [[ "${JOBS_LIST_PARENT_MENU:-}" != list ]]; then
    show_prompt '按回车继续，Ctrl+C 取消：'
  fi
  IFS= jobs_list_intro_read -r answer && [[ -z "$answer" ]]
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
# 查找可运行的 ngrok 和默认账号配置，避免读取或落盘凭据值。
find_ngrok_config() {
  JQ_BIN="$(whence -p jq)" && JQ_BIN="${JQ_BIN:A}" || {
    print -u2 -r -- '开启共享需要 jq，可使用 brew install jq 安装。'
    return 1
  }
  NGROK_BIN="$(whence -p ngrok)" || NGROK_BIN=""
  if [[ -z "$NGROK_BIN" ]]; then
    local candidate
    for candidate in /opt/homebrew/bin/ngrok /usr/local/bin/ngrok; do
      if [[ -x "$candidate" ]]; then
        NGROK_BIN="$candidate"
        break
      fi
    done
  fi
  if [[ -z "$NGROK_BIN" ]] || ! "$NGROK_BIN" version >/dev/null 2>&1; then
    print -u2 -r -- '需要 ngrok CLI。安装命令为 brew install --cask ngrok。'
    return 1
  fi
  NGROK_BIN="${NGROK_BIN:A}"
  local config_report=""
  config_report="$("$NGROK_BIN" config check 2>/dev/null)" || {
    print -u2 -r -- 'ngrok 配置不可用。首次使用请在终端执行 ngrok config add-authtoken。'
    return 1
  }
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
  local action="" id=""
  while true; do
    show_prompt '[1] 开启共享  [2] 查看共享  [3] 结束共享  [回车] 返回：'
    IFS= read -r action || return 0
    case "$action" in
      1)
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
