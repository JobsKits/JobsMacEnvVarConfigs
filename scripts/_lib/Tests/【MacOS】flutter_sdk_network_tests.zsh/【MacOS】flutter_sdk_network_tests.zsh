#!/bin/zsh
# 脚本自述：隔离验证SDK适配、真实BrewURL、source安全和失败传播；不联网、不运行真实SDK。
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

setopt NO_NOMATCH
TEST_DIR="${${(%):-%x}:A:h}"
LIB_ROOT="${TEST_DIR:h:h}"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp/}JobsFlutterSDKAdapter.XXXXXXXX")" || exit 1
TEST_COUNT=0
TEST_ASSERTIONS=0
TEST_FAILURES=0
# 仅清理本夹具创建的目录。
TRAPEXIT() { [[ -d "$TEST_ROOT" && "${TEST_ROOT:t}" == JobsFlutterSDKAdapter.* ]] && /bin/rm -r -- "$TEST_ROOT"; }
# 每个用例复制资源到中文空格路径。真实选路用例也替换所有联网操作。
fixture() {
  export TEST_CASE="$TEST_ROOT/中文 空格/$TEST_COUNT" TEST_TRACE="$TEST_ROOT/trace-$TEST_COUNT"
  /bin/mkdir -p "$TEST_CASE/Scripts/【MacOS】FlutterSDK网络选路.zsh" "$TEST_CASE/Scripts/【MacOS】FlutterSDK命令适配.sh" "$TEST_CASE/Scripts/【MacOS】SDK获取重试.zsh" "$TEST_CASE/sdk/bin/internal" "$TEST_CASE/sdk/bin/cache/dart-sdk/bin" "$TEST_CASE/bin" "$TEST_CASE/project"
  /bin/cp "$LIB_ROOT/【MacOS】FlutterSDK命令适配.sh/【MacOS】FlutterSDK命令适配.sh" "$TEST_CASE/Scripts/【MacOS】FlutterSDK命令适配.sh/"
  TEST_ADAPTER="$TEST_CASE/Scripts/【MacOS】FlutterSDK命令适配.sh/【MacOS】FlutterSDK命令适配.sh"
  : > "$TEST_TRACE"
  export JOBS_FLUTTER_ROUTE_LOG="$TEST_CASE/sdk.log" MOCK_BUSINESS_STATUS=0 MOCK_INITIAL_STATUS=0 MOCK_METADATA_FAIL_ONCE=0 MOCK_METADATA_FATAL=0 MOCK_DART_PREFIX_MISSING=0 MOCK_FVM_RUNTIME_STATUS=0 MOCK_CHECK_LOG_OFFSET=0
  unset JOBS_FLUTTER_ROUTE_SDK_ROOT JOBS_FLUTTER_ROUTE_VERSION FLUTTER_PREBUILT_ENGINE_VERSION FLUTTER_TOOL_ARGS
  /bin/cat > "$TEST_CASE/Scripts/【MacOS】FlutterSDK网络选路.zsh/【MacOS】FlutterSDK网络选路.zsh" <<'NETWORK'
#!/bin/zsh
if [[ "$ZSH_EVAL_CONTEXT" != toplevel ]]; then
  function jfs_fvm_timed() { "$@"; }
  function jfs_route_note() { print -r -- "$2" >> "$1"; }
  function jfs_route_region() { JFS_REGION="${JOBS_DOWNLOAD_REGION:-unknown}"; }
  function jfs_route_stop_tree() { kill -TERM "$1" 2>/dev/null || true; }
  function jobs_flutter_sdk_retry() {
    print -r -- "source-route|${JOBS_FLUTTER_ROUTE_MODE:-dart}|${JOBS_FLUTTER_ROUTE_SOURCE_URL:-}|$4" >> "$TEST_TRACE"
    export JOBS_FLUTTER_ROUTE_OBJECT_PATH=flutter_infra_release/releases/stable/macos/fixture.zip
    export JOBS_FLUTTER_ROUTE_EXPECTED_SHA256="${MOCK_ARCHIVE_SHA:-}"
    JFS_SIZE="${MOCK_ARCHIVE_SIZE:-0}"
    shift 4
    "$@"
  }
  function jobs_flutter_route_prepare() { print -r -- "provider-probe|$JOBS_FLUTTER_ROUTE_SOURCE_URL" >> "$TEST_TRACE"; return 75; }
  function jobs_flutter_route_invalidate() { :; }
  return 0
fi
if [[ "$1" == --fvm-runtime ]]; then print -r -- 'runtime-gate' >> "$TEST_TRACE"; exit "$MOCK_FVM_RUNTIME_STATUS"; fi
if [[ "$1" == --releases ]]; then
  print -r -- "route|--releases|${FLUTTER_STORAGE_BASE_URL-unset}" >> "$TEST_TRACE"
  shift 2
  "$@"
  exit $?
fi
if [[ "$1" == --cache-dir ]]; then
  dir="$(mktemp -d "$TEST_CASE/cache.XXXXXX")" || exit 1
  /bin/chmod 700 "$dir"; : > "$dir/.jobs-sdk-route"; print -r -- "$dir"; exit 0
fi
[[ "${MOCK_CHECK_LOG_OFFSET:-0}" != 1 ]] || print -r -- "log-offset|${JOBS_SDK_LOG_REPLACED:-unset}" >> "$TEST_TRACE"
print -r -- "route|$1|${JOBS_FLUTTER_ROUTE_MODE:-dart}|${JOBS_FLUTTER_ROUTE_SOURCE_URL:-}|${JOBS_FLUTTER_ROUTE_CAPTURE_OUTPUT:-0}" >> "$TEST_TRACE"
[[ -z "${JOBS_FLUTTER_ROUTE_CURL_CONFIG:-}" ]] || print -r -- "provider|$JOBS_FLUTTER_ROUTE_CURL_CONFIG|${JOBS_FLUTTER_ROUTE_PREPARE_ONCE:-0}" >> "$TEST_TRACE"
if [[ "$1" == --fvm-install ]]; then
  shift 3
  manager=$1 version=$2
  shift 2
  "$manager" install "$version" "$@"
else
  shift 5
  "$@"
fi
NETWORK
  /bin/cat > "$TEST_CASE/Scripts/【MacOS】SDK获取重试.zsh/【MacOS】SDK获取重试.zsh" <<'RETRY'
#!/bin/zsh
function jobs_sdk_retry() { shift 2; "$@"; }
RETRY
  /bin/cat > "$TEST_CASE/bin/curl" <<'CURL'
#!/bin/zsh
while (( $# )); do
 if [[ "$1" == --output ]]; then shift; /bin/cp "$MOCK_ARCHIVE_PAYLOAD" "$1"; exit 0; fi
 shift
done
exit 99
CURL
  /bin/chmod +x "$TEST_CASE/bin/curl"
  /bin/cat > "$TEST_CASE/sdk/bin/flutter" <<'FLUTTER'
#!/bin/zsh
print -r -- "flutter|${(j:|:)@}" >> "$TEST_TRACE"
if [[ "${MOCK_QUERY_OUTPUT:-0}" == 1 && "$*" == '--version --machine' ]]; then
  print -r -- '{"frameworkVersion":"3.38.4"}'
fi
[[ "$1" != --version ]] || exit "$MOCK_INITIAL_STATUS"
if [[ "$1" == run && "$2" == --stdin ]]; then IFS= read -r line; print -r -- "stdin|$line" >> "$TEST_TRACE"; fi
exit "$MOCK_BUSINESS_STATUS"
FLUTTER
  /bin/cat > "$TEST_CASE/sdk/bin/dart" <<'DART'
#!/bin/zsh
print -r -- "dart|${(j:|:)@}" >> "$TEST_TRACE"
if [[ "$*" == 'pub global activate fvm' ]]; then print -r -- "pub|${PUB_HOSTED_URL-unset}" >> "$TEST_TRACE"; fi
exit "$MOCK_BUSINESS_STATUS"
DART
  /bin/cat > "$TEST_CASE/bin/fvm" <<'FVM'
#!/bin/zsh
if [[ "$1 $2" == 'api context' ]]; then
  print -r -- 'fvm-context' >> "$TEST_TRACE"
  printf '{"context":{"versionsCachePath":"%s/cache","environment":{"SECRET":"never-persist-me"}}}\n' "$TEST_CASE"
  exit 0
fi
print -r -- "fvm|${(j:|:)@}" >> "$TEST_TRACE"
[[ "$1 $2" != 'flutter --version' ]] || exit "$MOCK_INITIAL_STATUS"
[[ "$1" != install ]] || exit 0
exit "$MOCK_BUSINESS_STATUS"
FVM
  /bin/cat > "$TEST_CASE/bin/brew" <<'BREW'
#!/bin/zsh
if [[ "$1" == ruby ]]; then print -r -- 'https://bottles.example.invalid/dart-exact.tar.gz'; exit 0; fi
if [[ "$1 $2" == '--prefix dart' ]]; then
  if [[ "$MOCK_DART_PREFIX_MISSING" == 1 ]]; then print -r -- "$TEST_CASE/missing"; else print -r -- "$TEST_CASE/sdk"; fi
  exit 0
fi
if [[ "$1" == info && "${@: -1}" == dart ]]; then
 print -r -- '{"formulae":[{"name":"dart","versions":{"stable":"3.10.3"},"urls":{"stable":{"url":"https://dart.example.invalid/source.zip"}},"bottle":{"stable":{"files":{"arm64_test":{"url":"https://bottles.example.invalid/dart-exact.tar.gz"}}}}}]}'
 exit 0
fi
if [[ "$1" == --prefix && "${MOCK_PUBLIC_BREW:-0}" == 1 ]]; then print -r -- "$TEST_CASE/brew-prefix"; exit 0; fi
if [[ "$1" == info ]]; then
  print -r -- "api|${HOMEBREW_API_DOMAIN-unset}" >> "$TEST_TRACE"
  print -r -- metadata >> "$TEST_CASE/metadata-calls"
  if [[ "$MOCK_METADATA_FATAL" == 1 ]]; then print -u2 'Error: No available Cask with the name flutter'; exit 1; fi
  if [[ "$MOCK_METADATA_FAIL_ONCE" == 1 && ! -f "$TEST_CASE/metadata-tried" ]]; then
    : > "$TEST_CASE/metadata-tried"
    print -u2 'curl: (28) Operation timed out'
    exit 1
  fi
  print -r -- '{"casks":[{"url":"https://example.invalid/original/flutter.zip?real=1","version":"3.38.4"}]}'
  exit 0
fi
print -r -- "brew|${(j:|:)@}" >> "$TEST_TRACE"
exit "$MOCK_BUSINESS_STATUS"
BREW
  /bin/chmod +x "$TEST_CASE/sdk/bin/flutter" "$TEST_CASE/sdk/bin/dart" "$TEST_CASE/bin/fvm" "$TEST_CASE/bin/brew"
  print -r -- a5cb96369ef86c7e85abf5d662a1ca5d89775053 > "$TEST_CASE/sdk/bin/internal/engine.version"
  : > "$TEST_CASE/sdk/bin/internal/update_dart_sdk.sh"
  print -r -- 'name: fixture' > "$TEST_CASE/project/pubspec.yaml"
  /bin/mkdir -p "$TEST_CASE/cache/3.38.4"
}
# 明确比较调用内容，避免只验证字符串存在于注释。
assert_has() { (( TEST_ASSERTIONS++ )); /usr/bin/grep -Fxq -- "$1" "$TEST_TRACE"; }
assert_count() { (( TEST_ASSERTIONS++ )); [[ "$(/usr/bin/grep -Fxc -- "$1" "$TEST_TRACE")" == "$2" ]]; }
assert_equal() { (( TEST_ASSERTIONS++ )); [[ "$1" == "$2" ]]; }
# 构造可核对 Git 提交、Dart engine 和工具快照的本地 SDK 缓存。
fixture_warm_flutter() {
  local sdk="$TEST_CASE/sdk"
  local tool_dir="$sdk/packages/flutter_tools"
  local revision=''
  local -a fixture_git=(/usr/bin/env -i PATH=/usr/bin:/bin HOME="$TEST_CASE" GIT_CONFIG_NOSYSTEM=1
    /usr/bin/git -C "$sdk" -c init.templateDir= -c core.hooksPath=/dev/null)
  "${fixture_git[@]}" init -q || return 1
  "${fixture_git[@]}" add -f bin/internal/engine.version || return 1
  "${fixture_git[@]}" -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit -qm 'Fixture SDK' || return 1
  revision="$("${fixture_git[@]}" rev-parse HEAD)" || return 1
  /bin/mkdir -p "$tool_dir" || return 1
  : > "$sdk/bin/internal/shared.sh"
  /bin/cp "$sdk/bin/dart" "$sdk/bin/cache/dart-sdk/bin/dart" || return 1
  /bin/cp "$sdk/bin/internal/engine.version" "$sdk/bin/cache/engine-dart-sdk.stamp" || return 1
  print -r -- 'name: flutter_tools' > "$tool_dir/pubspec.yaml"
  print -r -- 'packages: {}' > "$tool_dir/pubspec.lock"
  print -r -- snapshot > "$sdk/bin/cache/flutter_tools.snapshot"
  print -r -- "$revision:${FLUTTER_TOOL_ARGS:-}" > "$sdk/bin/cache/flutter_tools.stamp"
}
# 保持原生 JSON 与退出码，并确认版本查询只执行一次。
test_warm_flutter_version() {
  local output='' result=0
  fixture_warm_flutter || return 1
  export MOCK_QUERY_OUTPUT=1 MOCK_INITIAL_STATUS=17
  /bin/ln -s "$TEST_CASE/sdk/bin/flutter" "$TEST_CASE/bin/flutter" || return 1
  output="$(/bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/flutter" --version --machine)" || result=$?
  assert_equal "$result" 17 &&
    assert_equal "$output" '{"frameworkVersion":"3.38.4"}' &&
    assert_count 'flutter|--version|--machine' 1 &&
    assert_count 'flutter|--version' 0 &&
    ! /usr/bin/grep -q '^route|' "$TEST_TRACE"
}
# 单独 -v、全局帮助及无参数继续使用 Flutter 原生行为。
test_warm_flutter_help() {
  local flutter="$TEST_CASE/sdk/bin/flutter"
  fixture_warm_flutter || return 1
  /bin/sh "$TEST_ADAPTER" "$flutter" -v || return 1
  /bin/sh "$TEST_ADAPTER" "$flutter" --help -v || return 1
  /bin/sh "$TEST_ADAPTER" "$flutter" || return 1
  assert_count 'flutter|-v' 1 &&
    assert_count 'flutter|--help|-v' 1 &&
    assert_count 'flutter|' 1 &&
    assert_count 'flutter|--version' 0 &&
    ! /usr/bin/grep -q '^route|' "$TEST_TRACE"
}
# FVM 仍检查自身运行时并解析项目版本，健康的目标 SDK 可直接查询。
test_warm_fvm_flutter_version() {
  local result=0
  fixture_warm_flutter || return 1
  /bin/rmdir "$TEST_CASE/cache/3.38.4" || return 1
  /bin/ln -s "$TEST_CASE/sdk" "$TEST_CASE/cache/3.38.4" || return 1
  print -r -- '{"flutter":"3.38.4"}' > "$TEST_CASE/project/.fvmrc"
  builtin cd "$TEST_CASE/project" || return 1
  export MOCK_INITIAL_STATUS=17
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" flutter --version --machine || result=$?
  assert_equal "$result" 17 &&
    assert_has runtime-gate &&
    assert_has fvm-context &&
    assert_count 'fvm|flutter|--version|--machine' 1 &&
    assert_count 'fvm|install|3.38.4' 0 &&
    ! /usr/bin/grep -q '^route|' "$TEST_TRACE"
}
# 工具快照的编译参数变化时，版本查询仍由 SDK 准备流程接管。
test_stale_flutter_version() {
  local flutter="$TEST_CASE/sdk/bin/flutter"
  fixture_warm_flutter || return 1
  FLUTTER_TOOL_ARGS=--fixture-flag /bin/sh "$TEST_ADAPTER" "$flutter" --version --machine || return 1
  assert_has 'route|--run|dart||1' &&
    assert_count 'flutter|--version|--machine' 1
}
# 冷 SDK 先补齐，准备失败时不输出之后的原生帮助。
test_cold_flutter_help() {
  local result=0
  export MOCK_INITIAL_STATUS=143
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" -v || result=$?
  assert_equal "$result" 143 &&
    assert_has 'route|--run|dart||1' &&
    assert_count 'flutter|--version' 1 &&
    assert_count 'flutter|-v' 0
}
# 带 doctor 子命令时，-v 作为业务参数保留，业务仍只调用一次。
test_warm_flutter_business() {
  local result=0
  fixture_warm_flutter || return 1
  export MOCK_BUSINESS_STATUS=7
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" -v doctor || result=$?
  assert_equal "$result" 7 &&
    assert_has 'route|--once|dart||0' &&
    assert_count 'flutter|-v|doctor' 1
}
# 验证业务参数和退出码原样传递，构建只执行一次。
test_business_once() {
  export MOCK_BUSINESS_STATUS=7
  local result=0
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" build 'a b' || result=$?
  assert_equal "$result" 7 && assert_count 'flutter|--version' 1 && assert_count 'flutter|build|a b' 1 &&
    assert_has 'route|--run|dart||1' && assert_has 'route|--once|dart||0'
}
test_initial_failure() {
  export MOCK_INITIAL_STATUS=143
  local result=0
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" run || result=$?
  assert_equal "$result" 143 && assert_count 'flutter|run' 0
}
test_precache_platform() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" precache --ios || return 1
  assert_has 'route|--run|platform||1' && assert_count 'flutter|precache|--ios' 1
}
test_upgrade_public_interface() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" upgrade --force || return 1
  assert_has 'route|--flutter-upgrade|dart||1' && assert_has 'flutter|upgrade|--force' &&
    assert_count 'flutter|--version' 1
}
test_stdin_preserved() {
  print -r -- '用户 输入' | /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" run --stdin || return 1
  assert_has 'stdin|用户 输入'
}
test_fvm_install_args() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" install 3.38.4 --skip-pub-get || return 1
  assert_has 'route|--fvm-install|dart||0' && assert_has 'fvm|install|3.38.4|--skip-pub-get'
}
test_fvm_use_once() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" use 3.38.4 --force || return 1
  assert_count 'fvm|install|3.38.4' 1 && assert_count 'fvm|use|3.38.4|--force' 1 &&
    ! /usr/bin/grep -q 'never-persist-me' "$TEST_TRACE"
}
test_warm_fvm_use() {
  /bin/mkdir -p "$TEST_CASE/cache/3.38.4/bin/internal" "$TEST_CASE/cache/3.38.4/bin/cache/dart-sdk/bin"
  /bin/cp "$TEST_CASE/sdk/bin/internal/engine.version" "$TEST_CASE/cache/3.38.4/bin/internal/engine.version"
  /bin/cp "$TEST_CASE/sdk/bin/internal/engine.version" "$TEST_CASE/cache/3.38.4/bin/cache/engine-dart-sdk.stamp"
  [[ -z "${FLUTTER_PREBUILT_ENGINE_VERSION:-}" ]] || print -r -- "$FLUTTER_PREBUILT_ENGINE_VERSION" > "$TEST_CASE/cache/3.38.4/bin/cache/engine-dart-sdk.stamp"
  /bin/cp "$TEST_CASE/sdk/bin/dart" "$TEST_CASE/cache/3.38.4/bin/cache/dart-sdk/bin/dart"
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" use 3.38.4 --force || return 1
  assert_count 'fvm|install|3.38.4' 0 && assert_count 'fvm|use|3.38.4|--force' 1 &&
    assert_count 'route|--fvm-install|dart||0' 0
}
test_custom_engine_warm_use() {
  export FLUTTER_PREBUILT_ENGINE_VERSION=1111111111111111111111111111111111111111
  test_warm_fvm_use
}
test_fvm_dart() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" dart fix --apply || return 1
  assert_has 'fvm|flutter|--version' && assert_count 'fvm|dart|fix|--apply' 1
}
test_direct_dart() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/dart" run 'file space.dart' || return 1
  assert_has 'flutter|--version' && assert_has 'dart|run|file space.dart'
}
test_fvm_releases() {
  FLUTTER_STORAGE_BASE_URL=https://owned.invalid /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" releases || return 1
  assert_has 'route|--releases|https://owned.invalid' && assert_count 'fvm|releases' 1
}
test_brew_original_url() {
  local original="${FLUTTER_STORAGE_BASE_URL-unset}"
  /bin/sh "$TEST_ADAPTER" --brew-cask "$TEST_CASE/bin/brew" install || return 1
  assert_has 'route|--run|source|https://example.invalid/original/flutter.zip?real=1|1' && assert_has 'brew|install|--cask|flutter' &&
    assert_equal "${FLUTTER_STORAGE_BASE_URL-unset}" "$original"
}
test_brew_metadata_regions() {
  local key
  for key in FLUTTER_STORAGE_BASE_URL FLUTTER_REALM FLUTTER_PREBUILT_ENGINE_VERSION HOMEBREW_API_DOMAIN HOMEBREW_BOTTLE_DOMAIN HOMEBREW_ARTIFACT_DOMAIN HOMEBREW_NO_INSTALL_FROM_API HOMEBREW_CURLRC HOMEBREW_CURL_PATH HOMEBREW_CURL_SPEED_LIMIT HOMEBREW_CURL_SPEED_TIME HOMEBREW_DOCKER_REGISTRY_BASIC_AUTH_TOKEN HOMEBREW_DOCKER_REGISTRY_TOKEN HOMEBREW_BREW_GIT_REMOTE HOMEBREW_CORE_GIT_REMOTE; do unset "$key"; done
  export MOCK_PUBLIC_BREW=1 JOBS_DOWNLOAD_REGION=CN
  MOCK_METADATA_FAIL_ONCE=1 /bin/sh "$TEST_ADAPTER" --brew-cask-once "$TEST_CASE/bin/brew" upgrade || return 1
  assert_has 'api|https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api' &&
    assert_has 'api|https://mirrors.ustc.edu.cn/homebrew-bottles/api' &&
    assert_count 'brew|upgrade|--cask|flutter' 1 || return 1
  JOBS_DOWNLOAD_REGION=US /bin/sh "$TEST_ADAPTER" --brew-cask "$TEST_CASE/bin/brew" install || return 1
  assert_has 'api|unset' || return 1
  local region result
  for region in US unknown; do
    /bin/rm -f "$TEST_CASE/metadata-tried"
    result=0
    JOBS_DOWNLOAD_REGION="$region" MOCK_METADATA_FAIL_ONCE=1 /bin/sh "$TEST_ADAPTER" --brew-cask-once "$TEST_CASE/bin/brew" upgrade || result=$?
    assert_equal "$result" 1 || return 1
  done
  assert_count 'api|unset' 3 &&
    assert_count 'api|https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api' 1 &&
    assert_count 'api|https://mirrors.ustc.edu.cn/homebrew-bottles/api' 1 || return 1
  HOMEBREW_API_DOMAIN='' /bin/sh "$TEST_ADAPTER" --brew-cask "$TEST_CASE/bin/brew" install || return 1
  /usr/bin/grep -Fxq 'api|' "$TEST_TRACE"
}
test_brew_metadata_retry() {
  export MOCK_METADATA_FAIL_ONCE=1
  /bin/sh "$TEST_ADAPTER" --brew-cask "$TEST_CASE/bin/brew" install || return 1
  assert_equal "$(/usr/bin/grep -c metadata "$TEST_CASE/metadata-calls")" 2 &&
    assert_count 'brew|install|--cask|flutter' 1
}
test_brew_metadata_returns_to_ip_fallback() {
  export MOCK_METADATA_FAIL_ONCE=1
  local result=0
  /bin/sh "$TEST_ADAPTER" --brew-cask-once "$TEST_CASE/bin/brew" upgrade || result=$?
  assert_equal "$result" 1 && assert_count 'brew|upgrade|--cask|flutter' 0 || return 1
  /bin/sh "$TEST_ADAPTER" --brew-cask-once "$TEST_CASE/bin/brew" upgrade || return 1
  assert_equal "$(/usr/bin/grep -c metadata "$TEST_CASE/metadata-calls")" 2 && assert_count 'brew|upgrade|--cask|flutter' 1
}
test_brew_provider_config() {
  print -r -- ipv6 > "$TEST_CASE/brew curlrc"
  HOMEBREW_CURLRC="$TEST_CASE/brew curlrc" /bin/sh "$TEST_ADAPTER" --brew-cask-once "$TEST_CASE/bin/brew" upgrade || return 1
  assert_has "provider|$TEST_CASE/brew curlrc|1" && assert_count 'brew|upgrade|--cask|flutter' 1
}
test_brew_metadata_fatal() {
  export MOCK_METADATA_FATAL=1
  local result=0
  /bin/sh "$TEST_ADAPTER" --brew-cask "$TEST_CASE/bin/brew" install || result=$?
  assert_equal "$result" 1 && assert_equal "$(/usr/bin/grep -c metadata "$TEST_CASE/metadata-calls")" 1 &&
    assert_count 'brew|install|--cask|flutter' 0
}
test_brew_once_failure() {
  export MOCK_BUSINESS_STATUS=9
  local result=0
  /bin/sh "$TEST_ADAPTER" --brew-cask-once "$TEST_CASE/bin/brew" upgrade || result=$?
  assert_equal "$result" 9 && assert_count 'brew|upgrade|--cask|flutter' 1 &&
    assert_has 'route|--once|source|https://example.invalid/original/flutter.zip?real=1|0'
}
test_symlink_sdk() {
  /bin/ln -s "$TEST_CASE/sdk/bin/flutter" "$TEST_CASE/bin/flutter"
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/flutter" analyze || return 1
  assert_has 'flutter|--version' && assert_has 'flutter|analyze'
}
# 加载库与向上定位已有 FVM 工程时均不运行 SDK。
test_library_source_and_project_root() {
  local before="${HTTPS_PROXY-unset}"
  source "$LIB_ROOT/【MacOS】jobs_flutter_lib.zsh/【MacOS】jobs_flutter_lib.zsh" || return 1
  assert_equal "${HTTPS_PROXY-unset}" "$before" && [[ ! -s "$TEST_TRACE" ]] || return 1
  /bin/mkdir -p "$TEST_CASE/project/.fvm" "$TEST_CASE/project/lib/src" || return 1
  /bin/ln -s "$TEST_CASE/sdk" "$TEST_CASE/project/.fvm/flutter_sdk" || return 1
  builtin cd "$TEST_CASE/project/lib/src" || return 1
  assert_equal "$(jobs_flutter_project_root)" "$TEST_CASE/project" && [[ ! -s "$TEST_TRACE" ]]
}
test_official_archive_sha() {
  export MOCK_ARCHIVE_PAYLOAD="$TEST_CASE/payload" JOBS_FLUTTER_ROUTE_CURL="$TEST_CASE/bin/curl"
  print -r -- 'PK-fixture-archive' > "$MOCK_ARCHIVE_PAYLOAD"
  export MOCK_ARCHIVE_SHA="$(/usr/bin/shasum -a 256 "$MOCK_ARCHIVE_PAYLOAD" | /usr/bin/awk '{print $1}')"
  : > "$TEST_CASE/download"
  /bin/sh "$TEST_ADAPTER" --official-archive stable "$TEST_CASE/download" || return 1
  /usr/bin/cmp -s "$MOCK_ARCHIVE_PAYLOAD" "$TEST_CASE/download" && assert_has 'source-route|archive||stable'
}
test_official_archive_rejects_corruption() {
  export MOCK_ARCHIVE_PAYLOAD="$TEST_CASE/payload" JOBS_FLUTTER_ROUTE_CURL="$TEST_CASE/bin/curl"
  print -r -- 'corrupted fixture' > "$MOCK_ARCHIVE_PAYLOAD"
  export MOCK_ARCHIVE_SHA=1111111111111111111111111111111111111111111111111111111111111111
  : > "$TEST_CASE/download"
  local result=0
  /bin/sh "$TEST_ADAPTER" --official-archive stable "$TEST_CASE/download" || result=$?
  assert_equal "$result" 1 && [[ ! -s "$TEST_CASE/download" ]]
}
test_dart_brew_actual_supplier() {
  /bin/sh "$TEST_ADAPTER" --brew-dart "$TEST_CASE/bin/brew" install || return 1
  assert_has 'provider-probe|https://bottles.example.invalid/dart-exact.tar.gz' && assert_has 'brew|install|dart'
}
test_dart_brew_requires_native_binary() {
  export MOCK_DART_PREFIX_MISSING=1
  local result=0
  /bin/sh "$TEST_ADAPTER" --brew-dart "$TEST_CASE/bin/brew" install || result=$?
  assert_equal "$result" 1 && assert_has 'brew|install|dart'
}
test_channel_preserves_ref_and_arguments() {
  /usr/bin/git -C "$TEST_CASE/sdk" init -q -b stable || return 1
  /usr/bin/git -C "$TEST_CASE/sdk" remote add origin https://example.invalid/jobs/flutter-fork.git || return 1
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" channel beta || return 1
  assert_has 'source-route|git|https://example.invalid/jobs/flutter-fork.git|beta' && assert_has 'flutter|channel|beta' &&
    assert_count 'flutter|--version' 1 && assert_equal "$(/usr/bin/head -n1 "$TEST_TRACE")" 'route|--run|dart||1'
}
test_channel_current_sdk_failure_blocks_git_and_channel() {
  export MOCK_INITIAL_STATUS=143
  local result=0
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" channel beta || result=$?
  assert_equal "$result" 143 && assert_count 'flutter|--version' 1 && assert_count 'flutter|channel|beta' 0 &&
    assert_count 'source-route|git|https://example.invalid/jobs/flutter-fork.git|beta' 0
}
test_append_log_does_not_inherit_replaced_flag() {
  JOBS_SDK_LOG_REPLACED=1 MOCK_CHECK_LOG_OFFSET=1 /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/flutter" --version || return 1
  assert_has 'log-offset|0' && assert_count 'flutter|--version' 1
}
test_fvm_runtime_before_context() {
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" use 3.38.4 --force || return 1
  assert_equal "$(/usr/bin/head -n1 "$TEST_TRACE")" runtime-gate && assert_has fvm-context
}
test_fvm_runtime_cancel_stops_context() {
  export MOCK_FVM_RUNTIME_STATUS=143
  local result=0
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/bin/fvm" use 3.38.4 --force || result=$?
  assert_equal "$result" 143 && assert_count fvm-context 0 && assert_count 'fvm|install|3.38.4' 0
}
# 使用真实选路、缓存和地区解析，同一任务切换出口。请求与 Git 均用本地替身。
test_sdk_region_switch() {
  source "$LIB_ROOT/【MacOS】FlutterSDK网络选路.zsh/【MacOS】FlutterSDK网络选路.zsh" || return 1
  unset FLUTTER_STORAGE_BASE_URL FLUTTER_REALM JOBS_DOWNLOAD_REGION JOBS_FLUTTER_ROUTE_SOURCE_URL JFS_ROUTE_CACHE_DIR JOBS_FLUTTER_ROUTE_CACHE_DIR
  export TMPDIR="$TEST_CASE/" JOBS_FLUTTER_ROUTE_PREPARE_ONCE=1 JOBS_FLUTTER_ROUTE_CURL="$TEST_CASE/bin/trace-curl"
  /bin/cat > "$JOBS_FLUTTER_ROUTE_CURL" <<'CURL'
#!/bin/zsh
print -r -- "location|${@[-1]}" >> "$TEST_TRACE"
[[ "${@[-1]}" == https://www.cloudflare.com/cdn-cgi/trace && "$MOCK_REGION" != offline ]] || exit 28
print -r -- "loc=$MOCK_REGION"
CURL
  /bin/chmod +x "$JOBS_FLUTTER_ROUTE_CURL"
  function jfs_route_candidates() { JFS_PROXY_MODES=(env); JFS_PROXY_URLS=(''); }
  function jfs_route_note() { print -r -- "$2" >> "$1"; }
  function jfs_route_fetch_json() {
    print -r -- "metadata|$1" >> "$TEST_TRACE"
    [[ "$1" == *releases_macos.json* && "$1" != https://storage.googleapis.com/* ]] || return 1
    printf '{"releases":[{"version":"3.38.4","dart_sdk_arch":"%s","archive":"flutter_macos_%s_test.zip","sha256":"%064d"}]}' "$JFS_ARCH" "$JFS_ARCH" 1 > "$2"
  }
  function jfs_route_probe() {
    print -r -- "probe|$2" >> "$TEST_TRACE"
    [[ "$JFS_MODE" != git ]] || return 28
    local speed=350000
    [[ "$2" != https://storage.googleapis.com ]] || speed=1024
    print -r -- sample > "$JFS_PROBE_DIR/probe.$1.body"
    printf '%d\t0.1\t128\n' "$speed" > "$JFS_PROBE_DIR/probe.$1.valid"
  }
  function jfs_fvm_seed_verified_release() { print -r -- git-mirror >> "$TEST_TRACE"; return 1; }
  function jfs_fvm_timed() { return 28; }

  local region result
  export MOCK_REGION=CN
  jobs_flutter_route_prepare "$TEST_CASE/sdk" 3.38.4 "$JOBS_FLUTTER_ROUTE_LOG" archive || return 1
  assert_equal "$FLUTTER_STORAGE_BASE_URL" https://storage.flutter-io.cn || return 1
  for region in US offline; do
    : > "$TEST_TRACE"
    unset FLUTTER_STORAGE_BASE_URL JOBS_FLUTTER_ROUTE_SOURCE_URL
    export MOCK_REGION="$region"
    jobs_flutter_route_prepare "$TEST_CASE/sdk" 3.38.4 "$JOBS_FLUTTER_ROUTE_LOG" archive || return 1
    assert_equal "$FLUTTER_STORAGE_BASE_URL" https://storage-download.googleapis.com &&
      assert_has 'metadata|https://www.googleapis.com/storage/v1/b/flutter_infra_release/o/releases%2Freleases_macos.json?alt=media' &&
      assert_has 'probe|https://storage.googleapis.com' && assert_has 'probe|https://storage-download.googleapis.com' || return 1

    unset FLUTTER_STORAGE_BASE_URL
    local JFS_FVM_MIRROR_ELIGIBLE=1
    export JOBS_FLUTTER_ROUTE_SOURCE_URL=https://github.com/flutter/flutter.git
    result=0
    jobs_flutter_route_prepare "$TEST_CASE/sdk" 3.38.4 "$JOBS_FLUTTER_ROUTE_LOG" git || result=$?
    assert_equal "$result" 75 || return 1
    result=0
    jfs_fvm_combined_once "$JOBS_FLUTTER_ROUTE_LOG" "$TEST_CASE/sdk" /usr/bin/false 3.38.4 "$JOBS_FLUTTER_ROUTE_SOURCE_URL" HEAD || result=$?
    assert_equal "$result" 28 && assert_count git-mirror 0 && ! /usr/bin/grep -q '\.cn' "$TEST_TRACE" || return 1
  done
  : > "$TEST_TRACE"
  unset JOBS_FLUTTER_ROUTE_SOURCE_URL
  export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn MOCK_REGION=US
  jobs_flutter_route_prepare "$TEST_CASE/sdk" 3.38.4 "$JOBS_FLUTTER_ROUTE_LOG" archive || return 1
  assert_has 'probe|https://storage.flutter-io.cn' && assert_count 'location|https://www.cloudflare.com/cdn-cgi/trace' 0
}
test_fvm_package_regions() {
  unset PUB_HOSTED_URL
  export PUB_CACHE="$TEST_CASE/pub-cache" JOBS_FLUTTER_ROUTE_CURL="$TEST_CASE/bin/pub-curl"
  /bin/mkdir -p "$PUB_CACHE/bin"
  /bin/cp "$TEST_CASE/bin/fvm" "$PUB_CACHE/bin/fvm"
  /bin/cat > "$JOBS_FLUTTER_ROUTE_CURL" <<'CURL'
#!/bin/zsh
output='' url='' duration=0.05 sha=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
while (( $# )); do
  case "$1" in
    --output) output=$2; shift 2 ;;
    https://*) url=$1; shift ;;
    *) shift ;;
  esac
done
print -r -- "pub-probe|$url" >> "$TEST_TRACE"
if [[ "$url" == https://pub.flutter-io.cn/api/packages/fvm ]]; then
  duration=0.40
  [[ "${MOCK_PUB_MISMATCH:-0}" != 1 ]] || sha="${sha:u}"
  [[ "${MOCK_PUB_MISMATCH:-0}" != 1 ]] || sha="9${sha[2,-1]}"
elif [[ "$url" == https://pub.dev/api/packages/fvm ]]; then
  duration="${MOCK_PUB_DIRECT_TIME:-0.05}"
else
  exit 99
fi
printf '{"name":"fvm","latest":{"pubspec":{"name":"fvm"},"version":"3.0.0","archive_sha256":"%s"}}' "$sha" > "$output"
print -rn -- "$duration"
CURL
  /bin/chmod +x "$JOBS_FLUTTER_ROUTE_CURL"
  local adapter_launch=(/bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/dart" pub global activate fvm)
  JOBS_DOWNLOAD_REGION=CN "${adapter_launch[@]}" || return 1
  assert_count 'pub|https://pub.flutter-io.cn' 1 || return 1
  JOBS_DOWNLOAD_REGION=overseas "${adapter_launch[@]}" || return 1
  assert_count 'pub|https://pub.dev' 1 || return 1
  JOBS_DOWNLOAD_REGION=overseas MOCK_PUB_DIRECT_TIME=4 "${adapter_launch[@]}" || return 1
  JOBS_DOWNLOAD_REGION=unknown MOCK_PUB_DIRECT_TIME=4 "${adapter_launch[@]}" || return 1
  assert_count 'pub|https://pub.dev' 3 && assert_count 'pub-probe|https://pub.flutter-io.cn/api/packages/fvm' 1 || return 1
  JOBS_DOWNLOAD_REGION=CN MOCK_PUB_MISMATCH=1 "${adapter_launch[@]}" || return 1
  assert_count 'pub|https://pub.dev' 4 || return 1
  PUB_HOSTED_URL='' "${adapter_launch[@]}" || return 1
  PUB_HOSTED_URL=https://custom.invalid "${adapter_launch[@]}" || return 1
  JOBS_DOWNLOAD_REGION=US PUB_HOSTED_URL=https://pub.flutter-io.cn "${adapter_launch[@]}" || return 1
  assert_count 'pub-probe|https://pub.dev/api/packages/fvm' 5 && assert_has 'pub|https://custom.invalid' &&
    assert_count 'pub|https://pub.flutter-io.cn' 2 && assert_count 'pub-probe|https://pub.flutter-io.cn/api/packages/fvm' 2 &&
    /usr/bin/grep -Fxq 'pub|' "$TEST_TRACE" && (( ! ${+PUB_HOSTED_URL} ))
}
test_fvm_package_prerequisite() {
  export PUB_CACHE="$TEST_CASE/pub-cache" JOBS_FLUTTER_ROUTE_CURL="$TEST_CASE/bin/curl"
  /bin/mkdir -p "$PUB_CACHE/bin"
  /bin/cp "$TEST_CASE/bin/fvm" "$PUB_CACHE/bin/fvm"
  /bin/sh "$TEST_ADAPTER" "$TEST_CASE/sdk/bin/dart" pub global activate fvm || return 1
  assert_count 'dart|pub|global|activate|fvm' 1
}
# 安装入口只给Flutter cask包SDK预检，其它工具维持原流程。
test_install_flutter_scope() {
  export JOBS_MAC_ENV_SOURCE_MODE=1
  source "${LIB_ROOT:h}/【MacOS】install.command/【MacOS】install.command" || return 1
  export PATH="$TEST_CASE/bin:$PATH"
  function progress_step() { :; }
  function require_brew_or_skip() { return 0; }
  function brew_cask_installed() { return 1; }
  function brew_cask_local_app_exists() { return 1; }
  function confirm_execute() { return 0; }
  function run_cmd() { shift; "$@"; }
  function jobs_flutter_sdk_command() { print -r -- "adapter|${(j:|:)@}" >> "$TEST_TRACE"; }
  function brew_cask_after_install() { print -r -- "after|$1" >> "$TEST_TRACE"; }
  component_brew_cask flutter || return 1
  component_brew_cask other-tool || return 1
  assert_has "adapter|--brew-cask|$TEST_CASE/bin/brew|install" && assert_has 'after|flutter' &&
    assert_has 'brew|install|--cask|other-tool'
}
test_install_flutter_cancel() {
  test_install_flutter_scope || return 1
  : > "$TEST_TRACE"
  function jobs_flutter_sdk_command() { return 130; }
  local result=0
  component_brew_cask flutter || result=$?
  assert_equal "$result" 130 && assert_count 'after|flutter' 0
}
test_install_cancel_stops_remaining_items() {
  export JOBS_MAC_ENV_SOURCE_MODE=1
  source "${LIB_ROOT:h}/【MacOS】install.command/【MacOS】install.command" || return 1
  function prepare_menu_runtime() { return 0; }
  function choose_menu_items() { RUN_ITEMS=('brew cask：flutter' 'brew cask：other-tool'); }
  function run_selected_item() { print -r -- "item|$1" >> "$TEST_TRACE"; return 130; }
  function finish_summary() { print -r -- summary >> "$TEST_TRACE"; }
  local result=0
  install || result=$?
  assert_equal "$result" 130 && assert_count 'item|brew cask：other-tool' 0 && assert_count summary 0
}
# 原双栈函数的统计留在父Shell；只有SDK网络失败进入下一轮。
test_update_brew_network_retry() {
  export JOBS_MAC_ENV_SOURCE_MODE=1
  source "${LIB_ROOT:h}/【MacOS】update.command/【MacOS】update.command" || return 1
  export PATH="$TEST_CASE/bin:$PATH"
  JOBS_FLUTTER_NETWORK_RESOURCE_ROOT="$TEST_CASE/Scripts"
  JOBS_FLUTTER_NETWORK_TASK_CACHE="$TEST_CASE/cache-task"
  /bin/mkdir -p "$JOBS_FLUTTER_NETWORK_TASK_CACHE"
  TEST_ATTEMPTS=0
  function jobs_update_run_brew_adaptive_cmd() {
    (( TEST_ATTEMPTS++ ))
    [[ " $* " == *' --brew-cask-once '* ]] || return 97
    JOBS_UPDATE_LAST_BREW_OUTPUT_FILE="$TEST_CASE/brew-output"
    if (( TEST_ATTEMPTS == 1 )); then print -r -- 'curl: (28) Operation timed out' > "$JOBS_UPDATE_LAST_BREW_OUTPUT_FILE"; return 1; fi
    : > "$JOBS_UPDATE_LAST_BREW_OUTPUT_FILE"
    return 0
  }
  function jobs_update_record_failure() { print -r -- "failure|$*" >> "$TEST_TRACE"; }
  jobs_update_flutter_cask_sdk || return 1
  assert_equal "$TEST_ATTEMPTS" 2 && assert_count 'failure|' 0
}
# 明确本地权限错误应原码返回，不能无限重跑。
test_update_brew_local_error() {
  export JOBS_MAC_ENV_SOURCE_MODE=1
  source "${LIB_ROOT:h}/【MacOS】update.command/【MacOS】update.command" || return 1
  JOBS_FLUTTER_NETWORK_RESOURCE_ROOT="$TEST_CASE/Scripts"
  JOBS_FLUTTER_NETWORK_TASK_CACHE="$TEST_CASE/cache-task"
  TEST_ATTEMPTS=0
  function jobs_update_run_brew_adaptive_cmd() {
    (( TEST_ATTEMPTS++ ))
    JOBS_UPDATE_LAST_BREW_OUTPUT_FILE="$TEST_CASE/brew-output"
    print -r -- 'Permission denied' > "$JOBS_UPDATE_LAST_BREW_OUTPUT_FILE"
    return 9
  }
  function jobs_update_record_failure() { print -r -- "failure|$2" >> "$TEST_TRACE"; }
  local result=0
  jobs_update_flutter_cask_sdk || result=$?
  assert_equal "$result" 9 && assert_equal "$TEST_ATTEMPTS" 1 && assert_has 'failure|9'
}
# 保留失败上下文，所有路径固定在夹具临时根。
run_test() {
  (( TEST_COUNT++ ))
  if (fixture && "$1"); then print -r -- "PASS $1"; else (( TEST_FAILURES++ )); print -u2 -r -- "FAIL $1"; /bin/cat "$TEST_TRACE" >&2; fi
}
# 首屏声明隔离测试的真实边界。
show_sdk_test_intro() {
  print -r -- 'SDK网络适配隔离回归：假网络模块、假SDK、假Brew；不运行真实网络或安装。'
}
# 按既有顺序执行全部假网络和 SDK 用例，不进入真实安装。
run_sdk_network_cases() {
  local test
  for test in test_warm_flutter_version test_warm_flutter_help test_warm_fvm_flutter_version test_stale_flutter_version test_cold_flutter_help test_warm_flutter_business \
    test_business_once test_initial_failure test_precache_platform test_upgrade_public_interface test_stdin_preserved test_fvm_install_args test_fvm_use_once test_warm_fvm_use test_custom_engine_warm_use test_fvm_dart test_direct_dart test_fvm_releases test_brew_original_url test_brew_metadata_regions test_brew_metadata_retry test_brew_metadata_returns_to_ip_fallback test_brew_provider_config test_brew_metadata_fatal test_brew_once_failure test_symlink_sdk test_library_source_and_project_root test_official_archive_sha test_official_archive_rejects_corruption test_dart_brew_actual_supplier test_dart_brew_requires_native_binary test_channel_preserves_ref_and_arguments test_sdk_region_switch test_fvm_package_regions test_fvm_package_prerequisite test_channel_current_sdk_failure_blocks_git_and_channel test_append_log_does_not_inherit_replaced_flag test_fvm_runtime_before_context test_fvm_runtime_cancel_stops_context test_install_flutter_scope test_install_flutter_cancel test_install_cancel_stops_remaining_items test_update_brew_network_retry test_update_brew_local_error; do
    run_test "$test"
  done
}
# 汇总原测试计数并保留失败状态。
finish_sdk_network_cases() {
  print -r -- "结果：${TEST_COUNT}项，失败${TEST_FAILURES}。"
  (( TEST_FAILURES == 0 ))
}
# 测试入口只编排说明、用例和结果。
main() {
  show_sdk_test_intro # 声明只有临时替身。
  run_sdk_network_cases # 按固定顺序逐项创建隔离夹具。
  finish_sdk_network_cases # 按实际断言返回成功或失败。
}
main "$@"
