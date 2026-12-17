#!/bin/zsh
# 脚本自述：
# - 脚本名称：【MacOS】homebrew_network_tests.zsh
# - 核心用途：隔离验证 Homebrew 慢速下载、有限重试与 Python 共用索引更新。
# - 影响范围：仅使用临时文件与假 brew，不联网、不安装、不升级。
# - 运行提示：自动执行回归，按 Ctrl+C 可取消。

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

TEST_SCRIPT_DIR="${${(%):-%x}:A:h:h}"
TEST_ROOT=''
TEST_PASSED=0
TEST_FAILED=0
TEST_LOCK_HOLDER_PID=''
# 仅回收本测试创建的目录和网络策略临时文件。
cleanup_tests() {
  if [[ -n "$TEST_LOCK_HOLDER_PID" ]]; then
    wait "$TEST_LOCK_HOLDER_PID" 2>/dev/null || true
  fi
  jobs_update_cleanup_network_strategy 2>/dev/null || true
  if [[ -d "$TEST_ROOT" && "${TEST_ROOT:t}" == jobs-brew-tests.* ]]; then
    /bin/rm -r -- "$TEST_ROOT"
  fi
}
# 建立只输出预定错误的假命令，杜绝真实包管理器调用。
initialize_tests() {
  print -r -- 'Homebrew 下载与索引隔离回归；不联网、不安装、不升级。Ctrl+C 可取消。'
  TEST_ROOT="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-brew-tests.XXXXXXXX")" || return 1
  /bin/mkdir -p "$TEST_ROOT/bin" "$TEST_ROOT/runtime" "$TEST_ROOT/prefix/var/homebrew/locks"
  export MOCK_ROOT="$TEST_ROOT" TMPDIR="$TEST_ROOT/runtime"
  export PATH="$TEST_ROOT/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  /bin/cat > "$TEST_ROOT/bin/brew" <<'MOCK_BREW'
#!/bin/zsh
case "$*" in
  'outdated --cask --json=v2')
    if [[ -n "${MOCK_INVENTORY:-}" ]]; then
      print -r -- "$MOCK_INVENTORY"
    else
      print -r -- '{"casks":[{"name":"extra-app","pinned":false}]}'
    fi
    exit "${MOCK_INVENTORY_RC:-0}" ;;
  'outdated --cask --quiet') [[ -z "${MOCK_ARTIFACT_DIR:-}" ]] || print -r -- motrix; exit 0 ;;
  '--cache') print -r -- "${MOCK_ARTIFACT_DIR:-}"; exit 0 ;;
  'info --cask --json=v2 motrix') /bin/cat "$MOCK_ARTIFACT_DIR/info"; exit $? ;;
esac
if [[ "${MOCK_BREW_MODE:-}" == manual-app ]]; then
  print -r -- "$*" >> "$MOCK_ROOT/calls"
  case "$1" in
    update) exit 0 ;;
    list) [[ "$*" == 'list --cask -1' ]]; exit $? ;;
    info) /bin/cat "$MOCK_ROOT/cask.json"; exit 0 ;;
    *) exit 99 ;;
  esac
fi
if [[ "${MOCK_BREW_MODE:-}" == cask-* ]]; then
  print -r -- "$*" >> "$MOCK_ROOT/calls"
  case "$*" in
    update) exit 0 ;;
    'list --cask --versions jtool2') exit 1 ;;
    'list --cask --versions qlcolorcode') [[ "$MOCK_BREW_MODE" != cask-inventory-conflict ]]; exit $? ;;
    'list --cask --versions temurin@17') exit 0 ;;
    'list --cask -1') printf '%s\n' qlcolorcode 'temurin@17'; exit 0 ;;
    'upgrade --cask qlcolorcode')
      print -u2 -r -- 'Warning: Not upgrading qlcolorcode, it is disabled because it no longer meets the criteria for acceptable casks!'
      if [[ "$MOCK_BREW_MODE" == cask-upgrade-failure ]]; then
        print -u2 -r -- 'Error: Permission denied'
      fi
      exit 0
      ;;
    'upgrade --cask temurin@17')
      print -u2 -r -- 'Warning: Not upgrading temurin@17, the latest version is already installed'
      exit 0
      ;;
    *) exit 99 ;;
  esac
fi
if [[ "$1" == --prefix ]]; then
  print -r -- "$MOCK_ROOT/prefix"
  exit 0
fi
print -r -- "$*" >> "$MOCK_ROOT/calls"
print -r -- "${HOMEBREW_API_DOMAIN-unset}|${HOMEBREW_BOTTLE_DOMAIN-unset}|${HTTPS_PROXY-unset}" >> "$MOCK_ROOT/routes"
print -r -- "${HOMEBREW_CURL_SPEED_LIMIT:-}|${HOMEBREW_CURL_SPEED_TIME:-}|${HOMEBREW_NO_AUTO_UPDATE:-}|${HOMEBREW_NO_INSTALL_CLEANUP:-}|${GIT_TERMINAL_PROMPT:-}" >> "$MOCK_ROOT/env"
print -r -- "${HOMEBREW_GIT_PATH-unset}|${GIT_EXECUTABLE-unset}" >> "$MOCK_ROOT/git-env"
[[ -f "${HOMEBREW_CURLRC:-}" ]] && /bin/cat "$HOMEBREW_CURLRC" >> "$MOCK_ROOT/configs"
integer attempt=0
[[ -f "$MOCK_ROOT/attempt" ]] && read -r attempt < "$MOCK_ROOT/attempt"
(( attempt += 1 ))
print -r -- "$attempt" > "$MOCK_ROOT/attempt"
if [[ -n "${MOCK_GIT_REPO:-}" ]]; then
  /usr/bin/git -C "$MOCK_GIT_REPO" remote get-url origin >> "$MOCK_ROOT/git-routes" || exit 99
  /usr/bin/git -C "$MOCK_GIT_REPO/tap" remote get-url origin >> "$MOCK_ROOT/tap-routes" || exit 99
  /usr/bin/git -C "$MOCK_GIT_REPO" config --get jobs.existing >> "$MOCK_ROOT/git-existing" || exit 99
fi
case "${MOCK_BREW_MODE:-ok}" in
  slow) (( attempt > 1 )) && exit 0; print -u2 'curl: (28) Operation too slow'; exit 28 ;;
  recover) (( attempt > 1 )) && exit 0 ;;
  api-recover) [[ "${HOMEBREW_NO_INSTALL_FROM_API:-}" == 1 ]] && exit 0 ;;
  ok) exit 0 ;;
  permission) print -r -- 'Error: Permission denied' >&2; exit 1 ;;
  sudo-required)
    print -u2 -rl -- 'sudo: a password is required' 'Warning: Temporary files retained at:' 'Error: jdownloader: Failure while executing'
    exit 1 ;;
  certificate) print -r -- 'curl: (60) SSL certificate problem: certificate verify failed' >&2; exit 60 ;;
  locked|lock-recover)
    if [[ "$MOCK_BREW_MODE" == locked ]] || (( attempt == 1 )); then
      print -r -- 'lockf: 200: already locked' >&2
      print -r -- 'Error: Another `brew update` process is already running.' >&2
      exit 1
    fi
    /usr/bin/lockf -k -s -t 0 "$MOCK_ROOT/prefix/var/homebrew/locks/update" /usr/bin/true || exit 1
    exit 0
    ;;
  upgrade-failure)
    case "$1" in
      update|doctor|-v) exit 0 ;;
    esac
    ;;
  resource-*)
    [[ "$MOCK_BREW_MODE" == resource-recover && "$attempt" == 2 ]] && exit 0
    print -u2 -r -- 'Error: Failed to download resource "mysql"'
    case "$MOCK_BREW_MODE" in
      resource-disk) print -u2 -r -- 'No space left on device'; exit 23 ;;
      resource-cancel) exit 130 ;;
      resource-reset) print -u2 -r -- 'curl: (56) Recv failure: Connection reset by peer'; exit 56 ;;
    esac
    print -u2 -r -- 'curl: (92) HTTP/2 stream 1 was not closed cleanly: PROTOCOL_ERROR (err 1)'
    print -u2 -r -- 'Error: Failed to download resource "mysql"'
    print -r -- '==> Not upgrading mysql: installed runtime dependencies satisfy bottle metadata'
    exit 0
    ;;
  batch-*)
    [[ "$1" == update ]] && exit 0
    [[ "$*" == 'upgrade --cask extra-app' || "$*" == 'upgrade --cask motrix' ]] || exit 99
    print -u2 -rl -- 'Warning: The following taps are not trusted:' '  pot-app/tap'
    print -u2 -r -- 'Warning: Not upgrading temurin@17, the latest version is already installed'
    print -u2 -r -- 'Warning: Not upgrading qlcolorcode, it is disabled because it no longer meets the criteria for acceptable casks! It was disabled on 2026-09-27.'
    if [[ "$MOCK_BREW_MODE" == batch-error || "$attempt" == 1 ]]; then
      print -u2 -r -- "Error: Download failed on Cask 'codex' with message: Download failed: https://example.invalid/codex"
      print -u2 -r -- 'curl: (28) Failed to connect to github.com port 443 after 10001 ms: Timeout was reached'
      exit 28
    fi
    exit 0
    ;;
  masked) print -r -- 'Error: Failed to download resource "qtwebengine"' >&2; exit 0 ;;
esac
if [[ "${MOCK_BREW_MODE:-}" == api-recover ]]; then
  print -r -- 'Error: Failed to download https://formulae.brew.sh/api/formula.jws.json' >&2
else
  print -r -- "fatal: unable to access 'https://github.com/Homebrew/brew/': Failed to connect" >&2
fi
exit 128
MOCK_BREW
  /bin/chmod +x "$TEST_ROOT/bin/brew"
}
# 覆盖环境探测，所有网络请求和包管理器均留在隔离夹具内。
install_safe_wrappers() {
  functions[fixture_region_probe]="${functions[jobs_brew_region]//\/usr\/bin\/curl/fixture_geo_curl}"
  function jobs_brew_region() { print -r -- "$MOCK_REGION"; }
  function jobs_brew_object() { return 0; }
  function jobs_brew_sample() {
    print -r -- "$2 $1" >> "$MOCK_ROOT/probes"
    case "$1" in
      https://mirrors.tuna.*) print -r -- "$MOCK_TUNA" ;;
      https://mirrors.ustc.*) print -r -- "$MOCK_USTC" ;;
      *) [[ "$2" == ipv6 ]] && print -r -- "$MOCK_DIRECT" || print -r -- 70000 ;;
    esac
  }
  function find_brew_bin() { print -r -- "$MOCK_ROOT/bin/brew"; }
  function require_brew_or_skip() { return 0; }
  function jobs_update_trust_configured_brew_taps() { return 0; }
  function _jobs_python_has_authorization() { return 0; }
  function jobs_brew_activate() { return 0; }
  function brew_cask_local_app_path() {
    [[ "$1" == iina ]] && print -r -- "$MOCK_ROOT/IINA.app"
  }
}
# 脚本退出时清理；不在初始化函数内注册局部 EXIT trap。
TRAPEXIT() {
  cleanup_tests
}
# 每个用例清空状态，保留原命令和网络策略函数供实际调用。
reset_fixture() {
  jobs_update_cleanup_network_strategy
  unset HOMEBREW_CURLRC HOMEBREW_GIT_PATH GIT_EXECUTABLE
  unset JOBS_UPDATE_BREW_LOCK_TIMEOUT_SECONDS
  JOBS_UPDATE_BREW_CURLRC=''
  JOBS_UPDATE_LAST_BREW_OUTPUT_FILE=''
  JOBS_UPDATE_NETWORK_READY=0
  JOBS_UPDATE_BREW_UPDATE_RESULTS=()
  JOBS_UPDATE_DISABLED_CASKS=()
  JOBS_UPDATE_PINNED_CASKS=()
  JOBS_UPDATE_BREW_CLEANUP_PENDING=0
  unset MOCK_INVENTORY MOCK_INVENTORY_RC
  JOBS_UPDATE_UNTRUSTED_TAPS=()
  JOBS_UPDATE_FAILURE_COUNT=0
  JOBS_UPDATE_SKIP_COUNT=0
  JOBS_UPDATE_BLOCKING_SKIP_COUNT=0
  JOBS_UPDATE_COMMAND_COUNT=0
  JOBS_UPDATE_FAILED_STEPS=0
  JOBS_UPDATE_FAILED_DESCRIPTIONS=()
  JOBS_UPDATE_DEFER_BREW_FAILURE=0
  unset HOMEBREW_BOTTLE_DOMAIN HOMEBREW_API_DOMAIN HOMEBREW_ARTIFACT_DOMAIN HOMEBREW_DOCKER_REGISTRY_TOKEN JOBS_DOWNLOAD_REGION
  export MOCK_REGION=US MOCK_DIRECT=460000 MOCK_TUNA=0 MOCK_USTC=0
  export MOCK_BREW_MODE=ok
  : > "$TEST_ROOT/probes"
  : > "$TEST_ROOT/routes"
  export JOBS_HOMEBREW_BIN="$TEST_ROOT/bin/brew"
  LOG_FILE="$TEST_ROOT/run.log"
  : > "$LOG_FILE"
  : > "$TEST_ROOT/calls"
  : > "$TEST_ROOT/env"
  : > "$TEST_ROOT/configs"
  : > "$TEST_ROOT/git-env"
  print -r -- 0 > "$TEST_ROOT/attempt"
  unset _JOBS_PYTHON_UPDATED_BREWS
}
# 只创建临时 App 元数据，不能碰真实 /Applications。
prepare_manual_app_fixture() {
  export MOCK_BREW_MODE=manual-app
  /bin/mkdir -p "$TEST_ROOT/IINA.app/Contents"
  /bin/cat > "$TEST_ROOT/IINA.app/Contents/Info.plist" <<'APP_PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleShortVersionString</key><string>1.5.1</string>
<key>CFBundleVersion</key><string>1.5.1</string>
</dict></plist>
APP_PLIST
  print -r -- '{"casks":[{"token":"iina","version":"1.5.1","bundle_version":null,"bundle_short_version":null,"artifacts":[{"app":["IINA.app"],"target":"/Applications/IINA.app"}]}]}' > "$TEST_ROOT/cask.json"
}
# 检查调用次数与最终状态，避免只匹配展示文案。
assert_equal() {
  [[ "$1" == "$2" ]] && return 0
  print -u2 -r -- "期望[$1]，实际[$2]"
  return 1
}
# 使用合成缓存名、真实 JSON 解析器和内存里的假 brew，避免测错 API 或其他版本的包。
test_bottle_target() (
  [[ -x /usr/bin/jq ]] || return 0
  local direct="" mirror_path=""
  local digest=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
  local blob_url="https://ghcr.io/v2/homebrew/core/qtwebengine/blobs/sha256:$digest"
  local HOMEBREW_CACHE="$TEST_ROOT/empty-cache"
  setopt NO_NOMATCH
  mock_formula() {
    case "$1" in
      outdated) print -r -- qtwebengine ;;
      --cache) print -r -- "$TEST_ROOT/$digest--qtwebengine--6.140.1.arm64_sonoma.bottle.tar.gz" ;;
      info) printf '{"formulae":[{"tap":"homebrew/core","name":"qtwebengine","bottle":{"stable":{"files":{"arm64_sonoma":{"url":"%s","sha256":"%s"}}}}}]}\n' "$blob_url" "$digest" ;;
      *) return 1 ;;
    esac
  }
  original_brew_object mock_formula upgrade --formula || return 1
  [[ "$direct" == "$blob_url" && "$mirror_path" == qtwebengine-6.140.1.arm64_sonoma.bottle.tar.gz ]] || return 1
  direct="" mirror_path=""
  blob_url=https://fixture.invalid/private
  original_brew_object mock_formula install qtwebengine || return 1
  [[ -z "$direct$mirror_path" ]]
)
test_private_tap_and_dry_run() (
  local item
  for item in company/private/demo --dry-run; do
    [[ "$(jobs_brew_routes "$JOBS_HOMEBREW_BIN" install "$item")" == pinned ]] || return 1
  done
  [[ ! -s "$TEST_ROOT/probes" ]]
)
# 内地先选可用镜像，境外先走直链，未知地区实测择优。
test_region_response() (
  local trace='' rc=0
  function fixture_geo_curl() { print -r -- "$trace"; return "$rc"; }
  for trace in 'loc=XX' 'loc=cn' 'loc=CN1' 'loc=T1' '' $'loc=CN\nloc=US' $'loc=HK\nloc=CN'; do
    assert_equal unknown "$(fixture_region_probe)" || return 1
  done
  trace=$'fl=test\nloc=CN\ntls=TLSv1.3'
  assert_equal CN "$(fixture_region_probe)" || return 1
  rc=28
  assert_equal unknown "$(fixture_region_probe)"
)
test_region_routes() (
  export MOCK_REGION=CN MOCK_TUNA=200000 MOCK_USTC=650000 HTTPS_PROXY=http://fixture.invalid:9080
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  /usr/bin/grep -Fxq 'https://mirrors.ustc.edu.cn/homebrew-bottles/api|unset|http://fixture.invalid:9080' "$TEST_ROOT/routes" || return 1
  jobs_update_run_brew_upgrade || return 1
  /usr/bin/grep -Fxq 'unset|https://mirrors.ustc.edu.cn/homebrew-bottles|http://fixture.invalid:9080' "$TEST_ROOT/routes" || return 1
  ! /usr/bin/grep -Fq formulae.brew.sh "$TEST_ROOT/probes" || return 1
  (( ! ${+HOMEBREW_BOTTLE_DOMAIN} && ! ${+HOMEBREW_API_DOMAIN} )) || return 1
  reset_fixture
  MOCK_TUNA=700000
  jobs_update_run_brew_upgrade || return 1
  ! /usr/bin/grep -Fq mirrors "$TEST_ROOT/probes" || return 1
  MOCK_REGION=unknown
  jobs_update_run_brew_upgrade || return 1
  ! /usr/bin/grep -Fq mirrors "$TEST_ROOT/probes" "$TEST_ROOT/routes"
)
test_slow_routes() {
  export MOCK_DIRECT=38000 MOCK_TUNA=510000
  jobs_update_run_brew_upgrade || return 1
  ! /usr/bin/grep -Fq mirrors "$TEST_ROOT/probes" "$TEST_ROOT/routes" || return 1
  reset_fixture
  export MOCK_TUNA=610000 MOCK_BREW_MODE=slow
  jobs_update_run_brew_upgrade || return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  ! /usr/bin/grep -Fq mirrors "$TEST_ROOT/probes" "$TEST_ROOT/routes" || return 1
  reset_fixture
  export MOCK_REGION=CN MOCK_USTC=0 MOCK_TUNA=0
  jobs_update_run_brew_upgrade || return 1
  /usr/bin/grep -Fq 'unset|unset|' "$TEST_ROOT/routes"
}
test_pinned_routes() (
  local key
  for key in HOMEBREW_API_DOMAIN HOMEBREW_BOTTLE_DOMAIN HOMEBREW_ARTIFACT_DOMAIN HOMEBREW_CURLRC HOMEBREW_DOCKER_REGISTRY_TOKEN; do
    reset_fixture
    export "$key=" MOCK_REGION=CN MOCK_TUNA=710000
    jobs_update_run_brew_upgrade || return 1
    [[ ! -s "$TEST_ROOT/probes" && ! -s "$TEST_ROOT/configs" ]] || return 1
  done
  reset_fixture
  mkdir -p "$TEST_ROOT/prefix/etc/homebrew"
  print -r -- 'HOMEBREW_BOTTLE_DOMAIN=' > "$TEST_ROOT/prefix/etc/homebrew/brew.env"
  jobs_update_run_brew_upgrade || return 1
  /bin/rm -f "$TEST_ROOT/prefix/etc/homebrew/brew.env"
  [[ ! -s "$TEST_ROOT/probes" ]]
)
test_stall_guard() {
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade || return 1
  /usr/bin/grep -Fxq '65536|20|1|1|0' "$TEST_ROOT/env" || return 1
  /usr/bin/grep -Fxq -- '--speed-limit 65536' "$TEST_ROOT/configs"
}
# 首轮失败后恢复不计最终失败，curl 协议会变更。
test_recovered_retry() {
  export MOCK_BREW_MODE=recover
  jobs_update_run_brew_adaptive_cmd fixture yes brew upgrade || return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 0 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  /usr/bin/grep -Fxq -- '--ipv6' "$TEST_ROOT/configs" || return 1
  /usr/bin/grep -Fxq -- '--ipv4' "$TEST_ROOT/configs"
}
# 不可达网络只尝试三次，最终失败只登记一次。
test_offline_bounded() {
  export MOCK_BREW_MODE=offline
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade && return 1
  assert_equal 3 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  /usr/bin/grep -Fxq '8192|45|1|1|0' "$TEST_ROOT/env"
}
# 安装权限错误不能用重复下载处理。
test_cask_missing_authorization() {
  export MOCK_BREW_MODE=sudo-required
  jobs_update_run_brew_cask_upgrade && return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  /usr/bin/grep -Fq 'Homebrew 子命令未取得管理员授权' "$LOG_FILE"
}
test_permission_no_retry() {
  export MOCK_BREW_MODE=permission
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade && return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT"
}
# 证书错误需要修复信任链，不能靠切换 IP 协议重复尝试。
test_certificate_no_retry() {
  export MOCK_BREW_MODE=certificate
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade && return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT"
}
# 命令成功但日志目标无法写入时也必须返回失败。
test_log_write_failure() {
  LOG_FILE="$TEST_ROOT"
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade && return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT"
}
# 明确下载失败即使退出零也不能报告完成。
test_masked_download_failure() {
  export MOCK_BREW_MODE=masked
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade && return 1
  assert_equal 3 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT"
}
# 重复的下载失败即使退出零也要重试，临时的 HTTP/1.1 不泄漏到后续命令。
test_resource_recover() {
  export MOCK_BREW_MODE=resource-recover
  jobs_update_run_brew_upgrade || return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 0 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  assert_equal 2 "$(/usr/bin/grep -Fxc 'upgrade --formula' "$TEST_ROOT/calls")" || return 1
  assert_equal 1 "$(/usr/bin/grep -Fxc -- '--http1.1' "$TEST_ROOT/configs")" || return 1
  ! /usr/bin/grep -Fq -- '--http1.1' "$JOBS_UPDATE_BREW_CURLRC" || return 1
  /usr/bin/grep -Fq '此前下载失败的资源：mysql。本次 Homebrew 命令重试成功' "$LOG_FILE"
}
# 显式配置不被 HTTP 版本回退覆盖，三次断连后保留最后的退出码和资源名。
test_resource_unresolved() {
  export MOCK_BREW_MODE=resource-reset HOMEBREW_CURLRC="$TEST_ROOT/original config"
  print -r -- '--http2' > "$HOMEBREW_CURLRC"
  local result=0
  jobs_update_run_brew_upgrade || result=$?
  assert_equal 56 "$result" || return 1
  assert_equal 3 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  [[ "${JOBS_UPDATE_FAILED_DESCRIPTIONS[1]}" == *mysql* ]] || return 1
  ! /usr/bin/grep -Fq -- '--http1.1' "$TEST_ROOT/configs"
}
# 真实本地故障及用户取消优先于通用的下载失败标题。
test_resource_stop() {
  local mode result
  for mode in resource-disk resource-cancel; do
    reset_fixture
    export MOCK_BREW_MODE="$mode"
    result=0
    jobs_update_run_brew_upgrade || result=$?
    [[ "$mode/$result" == resource-disk/23 || "$mode/$result" == resource-cancel/130 ]] || return 1
    assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
    assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  done
}
# 用临时安装包、真实摘要和独立的 curl 替身检查整条下载链。
prepare_cask_package() {
  local mode="$1" file="$TEST_ROOT/package-$1" digest
  export MOCK_ARTIFACT_DIR="$file" MOCK_REGION=CN MOCK_USTC=650000 MOCK_TUNA=440000
  export MOCK_PACKAGE_URL='https://github.com/agalwood/Motrix/releases/download/v2.6.1/Motrix-2.6.1-arm64.dmg'
  unset HOMEBREW_CASK_OPTS HOMEBREW_GITHUB_API_TOKEN
  /bin/mkdir -p "$file/downloads" || return 1
  /usr/sbin/mkfile -n 524288 "$file/body" || return 1
  digest="$(/usr/bin/shasum -a 256 < "$file/body")" || return 1
  export MOCK_SHA="${digest%% *}"
  digest="$(printf '%s' "$MOCK_PACKAGE_URL" | /usr/bin/shasum -a 256)" || return 1
  export MOCK_ARTIFACT_PATH="$file/downloads/${digest%% *}--${MOCK_PACKAGE_URL:t}"
  : > "$file/probes"
  : > "$file/downloads.log"
  /usr/bin/jq -n --arg url "$MOCK_PACKAGE_URL" --arg sha "$MOCK_SHA" '
    {casks:[{token:"motrix",tap:"homebrew/cask",version:"2.6.1",installed:"2.6.0",url:$url,sha256:$sha,url_specs:{}}]}' > "$file/info" || return 1
  function jobs_update_cask_api_asset() {
    print -r -- "$*" >> "$MOCK_ARTIFACT_DIR/api"
    printf '1234\t524288\n'
  }
  function jobs_update_cask_curl() {
    local arg url="${argv[-1]}" request="$*" output='' headers='' speed=540000
    while (( $# )); do
      case "$1" in
        -o) output="$2"; shift ;;
        -D) headers="$2"; shift ;;
      esac
      shift
    done
    [[ "$output" == "$MOCK_ARTIFACT_DIR/downloads/.jobs-cask."* ]] || return 23
    if [[ -n "$headers" ]]; then
      print -r -- "$url" >> "$MOCK_ARTIFACT_DIR/probes"
      if [[ "$request" == *--ipv6* ]]; then
        [[ "$mode" == offline ]] || return 28
        speed=24000
      fi
      if [[ "$mode" == api* && "$url" != https://api.github.com/* ]]; then return 28; fi
      [[ "$url" != https://dl.motrix.app/* ]] || speed=340000
      [[ "$mode" != slow-direct || "$url" != https://github.com/* ]] || speed=25000
      printf 'HTTP/2 206\r\nContent-Range: bytes 0-262143/524288\r\n' > "$headers"
      if [[ "$mode" == html && "$url" == https://mirrors.* ]]; then
        printf 'Content-Type: text/html\r\n' >> "$headers"
      fi
      /usr/sbin/mkfile -n 262144 "$output"
      print -r -- "206 262144 $speed"
      return 0
    fi
    print -r -- "$url" >> "$MOCK_ARTIFACT_DIR/downloads.log"
    [[ "$request" == *'--speed-limit 65536 --speed-time 20 --max-filesize 524288'* ]] || return 23
    case "$mode" in
      cancel) return 130 ;;
      corrupt) /usr/sbin/mkfile -n 524288 "$output"; printf X | /bin/dd of="$output" conv=notrunc 2>/dev/null; return 0 ;;
      fallback) [[ "$url" != https://mirrors.* ]] || return 28 ;;
      offline) return 28 ;;
      api) [[ "$request" == *'Accept: application/octet-stream'* ]] || return 23 ;;
    esac
    /bin/cp "$MOCK_ARTIFACT_DIR/body" "$output"
  }
}
test_cask_actual_package() (
  local mode=mainland
  prepare_cask_package "$mode" || return 1
  print -r -- original > "$MOCK_ARTIFACT_PATH.incomplete"
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || return 1
  /usr/bin/cmp "$MOCK_ARTIFACT_PATH" "$MOCK_ARTIFACT_DIR/body" || return 1
  assert_equal original "$(<"$MOCK_ARTIFACT_PATH.incomplete")" || return 1
  assert_equal 'https://mirrors.sdu.edu.cn/github-release/agalwood_Motrix/v2.6.1/Motrix-2.6.1-arm64.dmg' "$(<"$MOCK_ARTIFACT_DIR/downloads.log")" || return 1
  [[ ! -e "$MOCK_ARTIFACT_DIR/api" ]] || return 1
  /usr/bin/grep -Fq 'motrix 下载出口 CN · https://mirrors.sdu.edu.cn' "$LOG_FILE" || return 1
  /usr/bin/grep -Fq '索引样本' "$LOG_FILE" || return 1
  /usr/bin/grep -Fxq 'upgrade --cask motrix' "$TEST_ROOT/calls" || return 1
  ! /usr/bin/grep -Eq '^--ipv[46]$' "$TEST_ROOT/configs" || return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")"
)
test_cask_overseas() (
  local mode=direct
  prepare_cask_package "$mode" || return 1
  export MOCK_REGION=US
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || return 1
  assert_equal "$MOCK_PACKAGE_URL" "$(<"$MOCK_ARTIFACT_DIR/downloads.log")" || return 1
  ! /usr/bin/grep -Eq 'sdu|motrix.app' "$MOCK_ARTIFACT_DIR/probes"
)
# 海外和地区未知时，即使整包传输失败也不探测境内站点。
test_cask_non_cn_offline() (
  local mode=offline region result
  for region in US HK unknown XX T1; do
    reset_fixture
    prepare_cask_package "offline-$region" || return 1
    export MOCK_REGION="$region" MOCK_BREW_MODE=batch-error
    result=0
    jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || result=$?
    assert_equal 28 "$result" || return 1
    assert_equal 2 "$(/usr/bin/awk 'END{print NR}' "$MOCK_ARTIFACT_DIR/downloads.log")" || return 1
    ! /usr/bin/grep -Eq 'mirrors|motrix.app' "$MOCK_ARTIFACT_DIR/probes" "$TEST_ROOT/probes" "$TEST_ROOT/routes" || return 1
  done
)
# 故意令所有样本超时，检查索引、安装器及重试没有请求大陆镜像。
test_non_cn_sources() (
  local name region release_remote=official release_ref=tag
  export HOME="$TEST_ROOT/public-only" XDG_CONFIG_HOME="$TEST_ROOT/public-only"
  unset GEMRC RUBYGEMS_HOST GEM_HOST_API_KEY BUNDLE_GEMFILE
  function curl() { print -r -- "$*" >> "$TEST_ROOT/public-sources"; return 28; }
  function fixture_gem() { print -r -- 'https://rubygems.org/'; }
  for name in jobs_brew_installer jobs_gem_source jobs_brew_release_route; do
    functions[$name]="${functions[$name]//\/usr\/bin\/curl/curl}"
  done
  for region in US JP HK unknown; do
    export MOCK_REGION="$region"
    : > "$TEST_ROOT/public-sources"
    jobs_package_source https://registry.npmjs.org https://registry.npmmirror.com npm/latest || return 1
    jobs_gem_source fixture_gem || return 1
    jobs_brew_installer && return 1
    jobs_brew_release_route 5.0.0 2 || return 1
    /usr/bin/grep -Fq registry.npmjs.org "$TEST_ROOT/public-sources" || return 1
    /usr/bin/grep -Fq rubygems.org "$TEST_ROOT/public-sources" || return 1
    /usr/bin/grep -Fq api.github.com/repos/Homebrew/install "$TEST_ROOT/public-sources" || return 1
    ! /usr/bin/grep -Eq 'npmmirror|mirrors\.|/Homebrew/brew/' "$TEST_ROOT/public-sources" || return 1
  done
)
test_cask_real_fallback() (
  local mode
  for mode in slow-direct fallback html api; do
    reset_fixture
    prepare_cask_package "$mode" || return 1
    [[ "$mode" != slow-direct ]] || export MOCK_REGION=US
    jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || return 1
    /usr/bin/cmp "$MOCK_ARTIFACT_PATH" "$MOCK_ARTIFACT_DIR/body" || return 1
    case "$mode" in
      slow-direct)
        ! /usr/bin/grep -Eq 'sdu|motrix.app' "$MOCK_ARTIFACT_DIR/probes" || return 1
        assert_equal 'https://api.github.com/repos/agalwood/Motrix/releases/assets/1234' "$(<"$MOCK_ARTIFACT_DIR/downloads.log")" || return 1 ;;
      fallback) assert_equal 2 "$(/usr/bin/awk 'END{print NR}' "$MOCK_ARTIFACT_DIR/downloads.log")" || return 1
        /usr/bin/grep -q 'dl.motrix.app' "$MOCK_ARTIFACT_DIR/downloads.log" || return 1 ;;
      html) assert_equal 'https://dl.motrix.app/releases/Motrix-2.6.1-arm64.dmg' "$(<"$MOCK_ARTIFACT_DIR/downloads.log")" || return 1 ;;
      api) assert_equal 'https://api.github.com/repos/agalwood/Motrix/releases/assets/1234' "$(<"$MOCK_ARTIFACT_DIR/downloads.log")" || return 1 ;;
    esac
    assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  done
)
test_cask_fail_closed() (
  local mode rc
  for mode in corrupt cancel; do
    reset_fixture
    prepare_cask_package "$mode" || return 1
    rc=0
    jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || rc=$?
    [[ "$rc/$mode" == 65/corrupt || "$rc/$mode" == 130/cancel ]] || return 1
    [[ ! -e "$MOCK_ARTIFACT_PATH" && ! -s "$TEST_ROOT/calls" ]] || return 1
    local -a leftovers=("$MOCK_ARTIFACT_DIR"/downloads/.jobs-cask.*(N))
    (( ! ${#leftovers} && JOBS_UPDATE_FAILURE_COUNT == 1 )) || return 1
  done
)
test_cask_protected_inputs() (
  local mode expr
  for mode in private unchecked token credentials custom cache scoped disabled; do
    reset_fixture
    prepare_cask_package "$mode" || return 1
    expr='.'
    case "$mode" in
      private) expr='.casks[0].tap="private/repo"' ;;
      unchecked) expr='.casks[0].sha256="no_check"' ;;
      token) expr='.casks[0].url+="?secret=1"' ;;
      credentials) expr='.casks[0].url_specs={"header":"private"}' ;;
      custom) export HOMEBREW_API_DOMAIN='' ;;
      cache) print -r -- existing > "$MOCK_ARTIFACT_PATH" ;;
      scoped) expr='.casks[0].token="other"' ;;
      disabled) expr='.casks[0].disabled=true' ;;
    esac
    /usr/bin/jq "$expr" "$MOCK_ARTIFACT_DIR/info" > "$MOCK_ARTIFACT_DIR/changed" || return 1
    /bin/mv "$MOCK_ARTIFACT_DIR/changed" "$MOCK_ARTIFACT_DIR/info"
    jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || return 1
    [[ ! -s "$MOCK_ARTIFACT_DIR/probes" && ! -e "$MOCK_ARTIFACT_DIR/api" ]] || return 1
    if [[ "$mode" == cache ]]; then assert_equal existing "$(<"$MOCK_ARTIFACT_PATH")" || return 1; fi
  done
)
# 两种未完成文件的锁都要生效，不能覆盖并发产生的结果。
test_cask_lock_and_race() (
  local mode=race root key lock
  prepare_cask_package "$mode" || return 1
  root="$TEST_ROOT/prefix/var/homebrew/locks"
  JOBS_UPDATE_ROUTE=official
  for key in "${MOCK_ARTIFACT_PATH:t}" "${${MOCK_ARTIFACT_PATH:t}%%--*}"; do
    lock="$root/$key.incomplete.download.lock"
    (
      jobs_update_cask_lock "$lock" || exit 1
      jobs_update_cask_prepare brew || exit 1
      [[ ! -s "$MOCK_ARTIFACT_DIR/probes" ]] || exit 1
    ) || return 1
  done
  # 已有同一 URL 的其它文件名也让 Homebrew 优先复核。
  local other="${MOCK_ARTIFACT_PATH%%--*}--alternate.dmg"
  print -r -- original > "$other"
  jobs_update_cask_prepare brew || return 1
  [[ ! -s "$MOCK_ARTIFACT_DIR/probes" ]] || return 1
  /bin/rm -f -- "$other"
  function jobs_update_cask_transfer() {
    ( jobs_update_cask_lock "$root/${MOCK_ARTIFACT_PATH:t}.incomplete.download.lock" ) && return 23
    print -r -- winner > "$MOCK_ARTIFACT_PATH"
  }
  jobs_update_cask_prepare brew || return 1
  assert_equal winner "$(<"$MOCK_ARTIFACT_PATH")" || return 1
  ( jobs_update_cask_lock "$root/${MOCK_ARTIFACT_PATH:t}.incomplete.download.lock" )
)
test_cask_api_cancel() (
  local mode=api-cancel rc=0
  prepare_cask_package "$mode" || return 1
  function jobs_update_cask_api_asset() { return 130; }
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || rc=$?
  [[ "$rc" == 130 && ! -s "$TEST_ROOT/calls" && ! -f "$MOCK_ARTIFACT_PATH" ]]
)

test_cask_no_slow_final() (
  local mode=offline result=0
  prepare_cask_package "$mode" || return 1
  export MOCK_BREW_MODE=batch-error
  jobs_update_run_brew_adaptive_cmd fixture plain brew upgrade --cask motrix || result=$?
  assert_equal 28 "$result" || return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  [[ ! -f "$MOCK_ARTIFACT_PATH" ]] || return 1
  assert_equal 4 "$(/usr/bin/awk 'END{print NR}' "$MOCK_ARTIFACT_DIR/downloads.log")" || return 1
  ! /usr/bin/grep -Eq '8192|--speed-time 45' "$TEST_ROOT/configs"
)

# 重试与逐项升级复用本轮明确的停用结果，保留未受信任仓库的原始警告。
test_cask_batch_recover() {
  export MOCK_BREW_MODE=batch-recover
  jobs_update_run_brew_cask_upgrade || return 1
  jobs_update_brew_cask_one qlcolorcode || return 1
  assert_equal 1 "$JOBS_UPDATE_SKIP_COUNT" || return 1
  assert_equal 0 "$JOBS_UPDATE_BLOCKING_SKIP_COUNT" || return 1
  assert_equal 0 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  assert_equal 2 "$(/usr/bin/grep -Fxc 'upgrade --cask extra-app' "$TEST_ROOT/calls")" || return 1
  assert_equal 1 "$(/usr/bin/grep -Fc '忽略未信任的 tap：pot-app/tap' "$LOG_FILE")" || return 1
  /usr/bin/grep -Fq '此前下载失败的资源：codex。' "$LOG_FILE" || return 1
  ! /usr/bin/grep -Eq 'trust|untap|uninstall|qlcolorcode' "$TEST_ROOT/calls"
}
# 默认网络策略不可用的回退路径也不能让停用警告掩盖其它 cask 的失败。
test_cask_batch_fallback() (
  export MOCK_BREW_MODE=batch-error
  function jobs_update_ensure_network_strategy() { return 1; }
  local result=0
  jobs_update_run_brew_cask_upgrade || result=$?
  assert_equal 28 "$result" || return 1
  assert_equal 1 "$JOBS_UPDATE_SKIP_COUNT" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  [[ "${JOBS_UPDATE_FAILED_DESCRIPTIONS[1]}" == *codex* ]]
)
# 全局和 Python 自检共享同一成功索引，避免再次裸 brew update。
test_python_reuses_index() {
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  _jobs_python_update_brew_once || return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")"
}
# 真实 Git 在隔离目录读取本轮映射。两份仓库使用同一 URL，证明映射不会影响 tap。
prepare_git_fixture() {
  export MOCK_GIT_REPO="$TEST_ROOT/模拟 Brew $1"
  export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=jobs.existing GIT_CONFIG_VALUE_0=preserved
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  unset HOMEBREW_GIT_PATH GIT_EXECUTABLE GIT_CONFIG_PARAMETERS GIT_DIR GIT_WORK_TREE
  /bin/mkdir -p "$MOCK_GIT_REPO/bin" "$MOCK_GIT_REPO/tap" || return 1
  JOBS_HOMEBREW_BIN="$MOCK_GIT_REPO/bin/brew"
  /bin/cp "$TEST_ROOT/bin/brew" "$JOBS_HOMEBREW_BIN" || return 1
  local dir
  for dir in "$MOCK_GIT_REPO" "$MOCK_GIT_REPO/tap"; do
    /usr/bin/git -C "$dir" init -q || return 1
    /usr/bin/git -C "$dir" remote add origin https://github.com/Homebrew/brew || return 1
  done
  : > "$TEST_ROOT/git-routes"
  : > "$TEST_ROOT/git-existing"
  : > "$TEST_ROOT/tap-routes"
  : > "$TEST_ROOT/git-probes"
  function jobs_update_brew_git_probe() {
    print -r -- "$1" >> "$TEST_ROOT/git-probes"
    if [[ -n "${MOCK_GIT_CANCEL:-}" ]]; then return 130; fi
    [[ "$1" != "${MOCK_GIT_UNAVAILABLE:-}" ]]
  }
}
test_brew_git_mainland() (
  prepare_git_fixture cn || return 1
  export MOCK_REGION=CN MOCK_TUNA=500000 MOCK_USTC=330000 MOCK_BREW_MODE=recover
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  assert_equal $'https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git\nhttps://mirrors.ustc.edu.cn/brew.git' "$(<"$TEST_ROOT/git-routes")" || return 1
  assert_equal $'preserved\npreserved' "$(<"$TEST_ROOT/git-existing")" || return 1
  assert_equal $'https://github.com/Homebrew/brew\nhttps://github.com/Homebrew/brew' "$(<"$TEST_ROOT/tap-routes")" || return 1
  assert_equal https://github.com/Homebrew/brew "$(/usr/bin/git -C "$MOCK_GIT_REPO" remote get-url origin)" || return 1
  local cfg="$JOBS_UPDATE_BREW_GIT_CONFIG"
  [[ -s "$cfg" && "$GIT_CONFIG_COUNT" == 1 ]] || return 1
  jobs_update_cleanup_network_strategy
  [[ ! -e "$cfg" ]]
)
test_brew_git_overseas() (
  prepare_git_fixture direct || return 1
  export MOCK_REGION=US MOCK_TUNA=0 MOCK_USTC=0 MOCK_BREW_MODE=recover
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  assert_equal $'https://github.com/Homebrew/brew\nhttps://github.com/Homebrew/brew' "$(<"$TEST_ROOT/git-routes")" || return 1
  ! /usr/bin/grep -Fq mirrors "$TEST_ROOT/git-probes" || return 1
  /usr/bin/grep -Fq 'version = HTTP/1.1' "$JOBS_UPDATE_BREW_GIT_CONFIG" || return 1
  jobs_update_cleanup_network_strategy
)
test_brew_git_unreachable() (
  prepare_git_fixture fallback || return 1
  export MOCK_GIT_UNAVAILABLE=https://github.com/Homebrew/brew MOCK_REGION=US
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  assert_equal 'https://github.com/Homebrew/brew' "$(<"$TEST_ROOT/git-routes")" || return 1
  assert_equal 'https://github.com/Homebrew/brew' "$(<"$TEST_ROOT/git-probes")" || return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  jobs_update_cleanup_network_strategy
)
# 新版 Homebrew 筛掉 GIT_*。只留下白名单变量，验证工具内部仍能解析本体与 tap 的不同地址。
test_brew_git_filtered() (
  prepare_git_fixture filtered || return 1
  export MOCK_REGION=CN MOCK_USTC=500000
  unset GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CONFIG_PARAMETERS GIT_CONFIG_NOSYSTEM XDG_CONFIG_HOME
  export HOME="$MOCK_GIT_REPO/用户目录"
  /bin/mkdir -p "$HOME/.homebrew" || return 1
  /usr/bin/git config --file "$HOME/.gitconfig" jobs.original retained || return 1
  /bin/cat > "$JOBS_HOMEBREW_BIN" <<'FILTERED'
#!/bin/zsh
if [[ "$1" == --prefix ]]; then print -r -- "$MOCK_ROOT/prefix"; exit 0; fi
FILTERED_ENV=("HOME=$HOME" "HOMEBREW_CACHE=$HOMEBREW_CACHE" "HOMEBREW_LOGS=$HOMEBREW_LOGS")
exec /usr/bin/env -i "${FILTERED_ENV[@]}" /bin/zsh -f "$MOCK_GIT_REPO/check.zsh" "$MOCK_GIT_REPO"
FILTERED
  /bin/cat > "$MOCK_GIT_REPO/check.zsh" <<'CHECK'
cd "$1" || exit 1
[[ ! -v GIT_CONFIG_COUNT && ! -v GIT_EXECUTABLE ]] || exit 2
[[ "$(/usr/bin/git remote get-url origin)" == https://mirrors.ustc.edu.cn/brew.git ]] || exit 3
[[ "$(/usr/bin/git config --local --get remote.origin.url)" == https://github.com/Homebrew/brew ]] || exit 4
[[ "$(/usr/bin/git -C tap remote get-url origin)" == https://github.com/Homebrew/brew ]] || exit 5
[[ "$(/usr/bin/git config --get jobs.original)" == retained ]] || exit 6
[[ "$(/usr/bin/git config --get http.lowSpeedLimit)" == 65536 ]] || exit 7
[[ "$(/usr/bin/git config --get http.lowSpeedTime)" == 20 ]] || exit 8
[[ -d "$HOME/.homebrew" && "$HOMEBREW_CACHE" != "$HOME"/* && "$HOMEBREW_LOGS" != "$HOME"/* ]] || exit 9
CHECK
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  local scratch="${JOBS_UPDATE_BREW_GIT_CONFIG:h}"
  jobs_update_cleanup_network_strategy
  [[ ! -e "$scratch" && -d "$HOME/.homebrew" && "$(/usr/bin/git -C "$MOCK_GIT_REPO" remote get-url origin)" == https://github.com/Homebrew/brew ]]
)
test_brew_git_custom() (
  prepare_git_fixture custom || return 1
  export MOCK_REGION=CN MOCK_TUNA=500000
  /usr/bin/git -C "$MOCK_GIT_REPO" remote set-url origin https://example.invalid/brew || return 1
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  assert_equal https://example.invalid/brew "$(<"$TEST_ROOT/git-routes")" || return 1
  [[ ! -s "$TEST_ROOT/git-probes" ]] || return 1
  jobs_update_cleanup_network_strategy
)
test_brew_git_cancel() (
  prepare_git_fixture cancel || return 1
  export MOCK_GIT_CANCEL=1
  local rc=0
  jobs_update_run_brew_adaptive_cmd fixture plain "$JOBS_HOMEBREW_BIN" update || rc=$?
  [[ "$rc" == 130 && ! -s "$TEST_ROOT/git-routes" ]] || return 1
  jobs_update_cleanup_network_strategy
)
# Homebrew update 的 Shell Git 必须实际指向入口，并且不向父环境泄漏。
test_update_git_wrapper() {
  local expected_wrapper="${SCRIPT_DIR:h}/_lib/jobs_git_network_strategy/bin/git"
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  /usr/bin/grep -Fxq "$expected_wrapper|$expected_wrapper" "$TEST_ROOT/git-env" || return 1
  (( ! ${+HOMEBREW_GIT_PATH} && ! ${+GIT_EXECUTABLE} ))
}
# 显式 Git 路径和显式空值都不能被脚本的默认入口覆盖。
test_preserve_explicit_git() {
  local expected
  for expected in '' '/explicit git'; do
    reset_fixture
    export HOMEBREW_GIT_PATH="$expected" GIT_EXECUTABLE="$expected"
    jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
    /usr/bin/grep -Fxq "$expected|$expected" "$TEST_ROOT/git-env" || return 1
    assert_equal "$expected" "$HOMEBREW_GIT_PATH" || return 1
    assert_equal "$expected" "$GIT_EXECUTABLE" || return 1
  done
}
# 真正持有本地系统锁，证明等待释放后成功且原锁文件和内容仍在。
test_lock_release_recovers() {
  local lock_file="$TEST_ROOT/prefix/var/homebrew/locks/update"
  print -r -- 'preserve-lock' > "$lock_file"
  /usr/bin/lockf -k -s -t 0 "$lock_file" /bin/zsh -c 'print ready > "$MOCK_ROOT/lock-ready"; sleep 0.4' &
  TEST_LOCK_HOLDER_PID=$!
  while [[ ! -f "$TEST_ROOT/lock-ready" ]]; do sleep 0.05; done
  export MOCK_BREW_MODE=lock-recover JOBS_UPDATE_BREW_LOCK_TIMEOUT_SECONDS=3
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  wait "$TEST_LOCK_HOLDER_PID" || return 1
  TEST_LOCK_HOLDER_PID=''
  /bin/rm -f "$TEST_ROOT/lock-ready"
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 0 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  assert_equal preserve-lock "$(<"$lock_file")" || return 1
  _jobs_python_update_brew_once || return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")"
}
# 锁持续占用只等待到时限，不能杀持锁进程、删除锁或绕过索引门禁。
test_lock_timeout_preserves_owner() {
  local lock_file="$TEST_ROOT/prefix/var/homebrew/locks/update"
  print -r -- 'preserve-lock' > "$lock_file"
  /usr/bin/lockf -k -s -t 0 "$lock_file" /bin/zsh -c 'print ready > "$MOCK_ROOT/lock-ready"; sleep 2' &
  TEST_LOCK_HOLDER_PID=$!
  while [[ ! -f "$TEST_ROOT/lock-ready" ]]; do sleep 0.05; done
  export MOCK_BREW_MODE=locked JOBS_UPDATE_BREW_LOCK_TIMEOUT_SECONDS=1
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" && return 1
  kill -0 "$TEST_LOCK_HOLDER_PID" || return 1
  _jobs_python_update_brew_once && return 1
  assert_equal 1 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  assert_equal preserve-lock "$(<"$lock_file")" || return 1
  wait "$TEST_LOCK_HOLDER_PID" || return 1
  TEST_LOCK_HOLDER_PID=''
  /bin/rm -f "$TEST_ROOT/lock-ready"
}
# 已释放却反复报锁错误时最多补试一次，不把锁误当下载错误换线。
test_repeated_lock_is_bounded() {
  export MOCK_BREW_MODE=locked
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" && return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT"
}
# 手动安装但版本确证最新时只核验，不接管、覆盖、安装或升级 App。
test_manual_app_current() {
  prepare_manual_app_fixture
  jobs_update_brew_cask_one iina || return 1
  assert_equal 0 "$JOBS_UPDATE_SKIP_COUNT" || return 1
  assert_equal 0 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
  /usr/bin/grep -Fq '版本 1.5.1 已与 Homebrew 当前稳定版本核对一致' "$LOG_FILE" || return 1
  ! /usr/bin/grep -Eq '^(install|upgrade|reinstall|adopt)' "$TEST_ROOT/calls"
}
# 结构化元数据提供独立构建号时，与本机的构建号逐项核对。
test_manual_app_current_with_separate_build() {
  prepare_manual_app_fixture
  /usr/bin/plutil -replace CFBundleVersion -string 183 "$TEST_ROOT/IINA.app/Contents/Info.plist" || return 1
  print -r -- '{"casks":[{"token":"iina","version":"1.5.1","bundle_version":"183","bundle_short_version":"1.5.1","artifacts":[{"app":["IINA.app"]}]}]}' > "$TEST_ROOT/cask.json"
  jobs_update_brew_cask_one iina || return 1
  assert_equal 0 "$JOBS_UPDATE_SKIP_COUNT" || return 1
  /usr/bin/grep -Fq '版本 1.5.1 已与 Homebrew 当前稳定版本核对一致' "$LOG_FILE" || return 1
  ! /usr/bin/grep -Eq '^(install|upgrade|reinstall|adopt)' "$TEST_ROOT/calls"
}
# 本地版本落后和未获得独立构建号的都不能据短版本号误报已完成。
test_manual_app_version_mismatch() {
  local key value
  for key value in CFBundleShortVersionString 1.5.0 CFBundleVersion 183; do
    reset_fixture
    prepare_manual_app_fixture
    /usr/bin/plutil -replace "$key" -string "$value" "$TEST_ROOT/IINA.app/Contents/Info.plist" || return 1
    jobs_update_brew_cask_one iina || return 1
    assert_equal 1 "$JOBS_UPDATE_SKIP_COUNT" || return 1
    ! /usr/bin/grep -Fq '已与 Homebrew 当前稳定版本核对一致' "$LOG_FILE" || return 1
  done
}
# latest、多段版本、错误对象和坏 JSON 均保守跳过，不能无条件消除未完成。
test_manual_app_invalid_metadata() {
  local metadata
  for metadata in \
    '{"casks":[{"token":"iina","version":"latest","artifacts":[{"app":["IINA.app"]}]}]}' \
    '{"casks":[{"token":"iina","version":"1.5.1,1","artifacts":[{"app":["IINA.app"]}]}]}' \
    '{"casks":[{"token":"iina","version":"1.5.1","bundle_version":"999","artifacts":[{"app":["IINA.app"]}]}]}' \
    '{"casks":[{"token":"other","version":"1.5.1","artifacts":[{"app":["IINA.app"]}]}]}' \
    '{"casks":[{"token":"iina","version":"1.5.1","artifacts":[{"app":["Other.app"]}]}]}' \
    '{"casks":[]}' 'invalid json'; do
    reset_fixture
    prepare_manual_app_fixture
    print -r -- "$metadata" > "$TEST_ROOT/cask.json"
    jobs_update_brew_cask_one iina || return 1
    assert_equal 1 "$JOBS_UPDATE_SKIP_COUNT" || return 1
    ! /usr/bin/grep -Fq '已与 Homebrew 当前稳定版本核对一致' "$LOG_FILE" || return 1
  done
}
# 未安装和上游停用的 cask 均不能报告升级或触发升级后动作。
test_cask_not_applicable() (
  export MOCK_BREW_MODE=cask-disabled
  local -a BREW_CASKS=(jtool2 qlcolorcode temurin@17)
  function brew_cask_after_update() { print -r -- "$1" >> "$TEST_ROOT/cask-after"; }
  : > "$TEST_ROOT/cask-after"
  jobs_update_brew_casks || return 1
  assert_equal 2 "$JOBS_UPDATE_SKIP_COUNT" || return 1
  assert_equal 0 "$JOBS_UPDATE_BLOCKING_SKIP_COUNT" || return 1
  assert_equal 'temurin@17' "$(<"$TEST_ROOT/cask-after")" || return 1
  /usr/bin/grep -Fq '已跳过：Homebrew 已停用 brew cask：qlcolorcode' "$LOG_FILE" || return 1
  ! /usr/bin/grep -Eq '升级 brew cask：qlcolorcode.*：完成' "$LOG_FILE"
)
# 通用命令回退路径仍检查 Homebrew 的实际停用结果。
test_cask_disabled_plain_fallback() (
  export MOCK_BREW_MODE=cask-disabled
  function jobs_update_ensure_network_strategy() { return 1; }
  jobs_update_brew_cask_one qlcolorcode || return 1
  assert_equal 1 "$JOBS_UPDATE_SKIP_COUNT" || return 1
  assert_equal 0 "$JOBS_UPDATE_BLOCKING_SKIP_COUNT" || return 1
  ! /usr/bin/grep -Fq '升级 brew cask：qlcolorcode：完成' "$LOG_FILE"
)
# 不接受和单项安装查询冲突的本机列表，明确错误也优先于停用提示。
test_cask_retains_real_failures() (
  local -a BREW_CASKS=(jtool2 qlcolorcode temurin@17)
  local mode
  for mode in cask-inventory-conflict cask-upgrade-failure; do
    reset_fixture
    export MOCK_BREW_MODE="$mode"
    jobs_update_brew_casks && return 1
    assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT" || return 1
    assert_equal 1 "$JOBS_UPDATE_SKIP_COUNT" || return 1
    /usr/bin/grep -Eq '升级 brew cask：temurin@17.*：完成' "$LOG_FILE" || return 1
  done
)
# 同轮失败索引不被再次获取，也不进入下游升级。
test_failed_index_stops_downstream() {
  export MOCK_BREW_MODE=offline
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" && return 1
  _jobs_python_update_brew_once && return 1
  jobs_update_brew_formula_one ruby && return 1
  assert_equal 3 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 1 "$JOBS_UPDATE_FAILURE_COUNT"
}
# API 降级成功时清除中间尝试的失败语义。
test_api_fallback_recovers() {
  export MOCK_BREW_MODE=api-recover
  jobs_update_run_brew_update "$JOBS_HOMEBREW_BIN" || return 1
  assert_equal 2 "$(<"$TEST_ROOT/attempt")" || return 1
  assert_equal 0 "$JOBS_UPDATE_FAILURE_COUNT"
}
# 升级失败必须保留缓存并跳过显式 cleanup。
test_no_cleanup_after_failure() {
  export MOCK_BREW_MODE=upgrade-failure
  jobs_update_homebrew && return 1
  /usr/bin/grep -Fxq 'upgrade --formula' "$TEST_ROOT/calls" || return 1
  /usr/bin/grep -Fxq 'upgrade --cask extra-app' "$TEST_ROOT/calls" || return 1
  ! /usr/bin/grep -Fxq upgrade "$TEST_ROOT/calls" || return 1
  /usr/bin/grep -Fxq doctor "$TEST_ROOT/calls" || return 1
  ! /usr/bin/grep -Fxq cleanup "$TEST_ROOT/calls"
}
# curl 设置的原始未设置、空值和文件路径均需精确还原。
test_restore_curlrc() {
  local mode expected_file
  for mode in unset empty file; do
    reset_fixture
    case "$mode" in
      unset) unset HOMEBREW_CURLRC ;;
      empty) export HOMEBREW_CURLRC='' ;;
      file)
        expected_file="$TEST_ROOT/original config"
        print -r -- '--retry 1' > "$expected_file"
        export HOMEBREW_CURLRC="$expected_file"
        ;;
    esac
    jobs_update_ensure_network_strategy || return 1
    local temporary_file="$JOBS_UPDATE_BREW_CURLRC"
    jobs_update_cleanup_network_strategy
    [[ ! -e "$temporary_file" ]] || return 1
    case "$mode" in
      unset) (( ! ${+HOMEBREW_CURLRC} )) || return 1 ;;
      empty) (( ${+HOMEBREW_CURLRC} )) && [[ -z "$HOMEBREW_CURLRC" ]] || return 1 ;;
      file) assert_equal "$expected_file" "$HOMEBREW_CURLRC" || return 1 ;;
    esac
  done
}
# 受管项不得被全量升级提前覆盖，额外项按名称交给同一套下载保护。
test_cask_disjoint_targets() (
  export MOCK_INVENTORY='{"casks":[{"name":"motrix"},{"name":"flutter"},{"name":"extra-app"},{"name":"other@2"},{"name":"extra-app"},{"name":"trex","pinned":true}]}'
  jobs_update_run_brew_cask_upgrade || return 1
  assert_equal 'upgrade --cask extra-app other@2' "$(<"$TEST_ROOT/calls")" || return 1
  [[ "${JOBS_UPDATE_PINNED_CASKS[trex]:-}" == 1 ]] && assert_equal 0 "$JOBS_UPDATE_BLOCKING_SKIP_COUNT"
)
test_cask_empty_and_bad_list() (
  local json rc
  for json in '{"casks":[]}' '{"casks":[{"name":"flutter"},{"name":"motrix"}]}'; do
    export MOCK_INVENTORY="$json"
    jobs_update_run_brew_cask_upgrade || return 1
  done
  for json in '{}' '{"casks":[{"name":"extra-app"},{"name":"--force"}]}' '{"casks":[{"name":"ok","pinned":"false"}]}'; do
    export MOCK_INVENTORY="$json"
    if jobs_update_run_brew_cask_upgrade; then return 1; fi
  done
  export MOCK_INVENTORY_RC=23 MOCK_INVENTORY='{"casks":[{"name":"extra-app"}]}'
  rc=0
  jobs_update_run_brew_cask_upgrade || rc=$?
  [[ "$rc" == 23 && ! -s "$TEST_ROOT/calls" && "$JOBS_UPDATE_FAILURE_COUNT" == 4 ]]
)
# 重放批量列出 Motrix，逐项完成或失败两种结果，同时核对最终状态与缓存。
test_cask_final_result() (
  local -a BREW_CASKS=(motrix)
  local result=0 expected=0
  function jobs_update_run_brew_update() { return 0; }
  function jobs_update_brew_cask_one() {
    [[ "$1" == motrix ]] || return 99
    print -r -- "single $1" >> "$TEST_ROOT/calls"
    return "$expected"
  }
  for expected in 0 1; do
    reset_fixture
    export MOCK_INVENTORY='{"casks":[{"name":"motrix","pinned":false}]}'
    jobs_update_run_selected_step 'Homebrew 更新' jobs_update_homebrew
    jobs_update_run_selected_step '逐项更新' jobs_update_brew_casks
    result=0
    jobs_update_print_summary 2 || result=$?
    [[ "$result" == "$expected" && "$JOBS_UPDATE_FAILURE_COUNT" == "$expected" ]] || return 1
    ! /usr/bin/grep -q '^upgrade --cask' "$TEST_ROOT/calls" || return 1
    assert_equal 1 "$(/usr/bin/grep -Fxc 'single motrix' "$TEST_ROOT/calls")" || return 1
    assert_equal "$(( 1 - expected ))" "$(/usr/bin/grep -Fxc cleanup "$TEST_ROOT/calls")" || return 1
  done
)
# 独立记录各场景，失败时展示被测日志。
run_tests() {
  export JOBS_MAC_ENV_SOURCE_MODE=1
  source "${JOBS_UPDATE_TEST_SCRIPT:-${TEST_SCRIPT_DIR:h}/【MacOS】update.command}" || return 1
  functions -c jobs_brew_object original_brew_object || return 1
  install_safe_wrappers
  local name
  for name in test_bottle_target test_private_tap_and_dry_run test_region_response test_region_routes test_slow_routes test_pinned_routes test_stall_guard test_recovered_retry test_offline_bounded test_cask_missing_authorization test_permission_no_retry test_certificate_no_retry test_log_write_failure test_masked_download_failure test_resource_recover test_resource_unresolved test_resource_stop test_cask_actual_package test_cask_overseas test_cask_non_cn_offline test_non_cn_sources test_cask_real_fallback test_cask_fail_closed test_cask_protected_inputs test_cask_no_slow_final test_cask_lock_and_race test_cask_api_cancel test_cask_batch_recover test_cask_batch_fallback test_cask_disjoint_targets test_cask_empty_and_bad_list test_cask_final_result test_python_reuses_index test_update_git_wrapper test_preserve_explicit_git test_brew_git_mainland test_brew_git_overseas test_brew_git_unreachable test_brew_git_filtered test_brew_git_custom test_brew_git_cancel test_lock_release_recovers test_lock_timeout_preserves_owner test_repeated_lock_is_bounded test_manual_app_current test_manual_app_current_with_separate_build test_manual_app_version_mismatch test_manual_app_invalid_metadata test_cask_not_applicable test_cask_disabled_plain_fallback test_cask_retains_real_failures test_failed_index_stops_downstream test_api_fallback_recovers test_no_cleanup_after_failure test_restore_curlrc; do
    reset_fixture
    if "$name" > "$TEST_ROOT/output" 2>&1; then
      (( TEST_PASSED += 1 ))
      print -r -- "PASS $name"
    else
      (( TEST_FAILED += 1 ))
      print -r -- "FAIL $name"
      /bin/cat "$TEST_ROOT/output"
    fi
  done
  print -r -- "Homebrew 隔离回归：$TEST_PASSED passed，$TEST_FAILED failed"
  (( TEST_FAILED == 0 ))
}
# 编排隔离环境及回归用例。
main() {
  initialize_tests # 展示测试边界并加载只供 source 的被测函数。
  run_tests # 验证下载重试、缓存门禁和环境恢复。
}
main "$@"
