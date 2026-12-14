#!/bin/zsh
# shell: zsh
# 使用隔离替身验证运行时依赖准备和功能分派。

assert_status() {
  local expected="$1" actual=0
  shift
  "$@" || actual=$?
  if (( actual != expected )); then
    print -u2 -r -- "预期退出 $expected，实际 $actual：$*"
    return 1
  fi
}

load_script_functions() {
  local script_name="【MacOS】$1.command"
  source <(/usr/bin/sed '/^main "\$@"$/d' "$scripts_root/$script_name/$script_name")
}

write_brew_fixture() {
  fake_brew="$fixture_root/brew"
  /bin/cat > "$fake_brew" <<'BREW'
#!/bin/zsh -f
if [[ "$1" == list ]]; then
  [[ "$CASE" == reinstall ]]
  exit $?
fi
print -r -- "$*" >> "$FIXTURE_ROOT/attempts"
case "$CASE" in
  permission) print -u2 'Permission denied'; exit 73 ;;
  interrupted) exit 130 ;;
  broken) exit 0 ;;
  network)
    if [[ ! -f "$FIXTURE_ROOT/retry" ]]; then
      : > "$FIXTURE_ROOT/retry"
      print -u2 'curl: (28) Operation timed out'
      exit 28
    fi
    ;;
esac
: > "$FIXTURE_ROOT/ready"
BREW
  /bin/chmod u+x "$fake_brew"
}

run_package_case() (
  local CASE="$1" kind="$2" package="$3" expected_status="$4" expected_attempts="$5"
  export CASE FIXTURE_ROOT="$fixture_root/$CASE"
  /bin/mkdir "$FIXTURE_ROOT" || return 1
  : > "$FIXTURE_ROOT/attempts"
  if [[ "$CASE" == healthy ]]; then
    : > "$FIXTURE_ROOT/ready"
  fi
  fake_probe() { [[ -f "$FIXTURE_ROOT/ready" ]]; }
  assert_status "$expected_status" jobs_brew_install_required_package "$fake_brew" "$kind" "$package" fake_probe || return 1
  [[ "$(<"$FIXTURE_ROOT/attempts")" == "$expected_attempts" ]] || return 1
  print -r -- "PASS Homebrew $CASE"
)

run_tunnel_routes() {
  load_script_functions tunnel || return 1
  prepare_share_tools() { print -r -- tools >> "$fixture_root/route"; }
  find_ngrok_config() { print -r -- config >> "$fixture_root/route"; }
  read_share_options() { print -r -- options >> "$fixture_root/route"; }
  start_share() { print -r -- start >> "$fixture_root/route"; }
  watch_share() { print -r -- watch >> "$fixture_root/route"; }
  list_shares() { print -r -- view >> "$fixture_root/route"; }
  stop_share() { print -r -- stop >> "$fixture_root/route"; }
  JOBS_LIST_PARENT_MENU=list assert_status 20 run_business <<< $'2\n3\n1\n' || return 1
  [[ "$(<"$fixture_root/route")" == $'view\nview\nstop' ]] || return 1
  : > "$fixture_root/route"
  JOBS_LIST_PARENT_MENU=list assert_status 20 run_business <<< $'1\n' || return 1
  [[ "$(<"$fixture_root/route")" == $'tools\nconfig\noptions\nstart\nwatch' ]] || return 1
  print -r -- 'PASS tunnel 查看／停止不准备依赖，开启时先复检再继续'
}

run_list_routes() (
  load_script_functions list || return 1
  SCRIPTS_ROOT="$scripts_root"
  local title command_name description run_type target_name count=0
  while IFS=$'\t' read -r title command_name description run_type target_name; do
    case "$run_type" in
      script) resolve_script_file "$target_name" >/dev/null || return 1 ;;
      to_format) resolve_script_file '【MacOS】to.command' >/dev/null || return 1 ;;
      function)
        load_function_modules
        typeset -f "$target_name" >/dev/null || return 1
        ;;
      builtin) [[ "$target_name" == quit ]] || return 1 ;;
      *) return 1 ;;
    esac
    (( ++count ))
  done < <(build_menu_items)
  (( count > 0 )) || return 1
  print -r -- "PASS $count 个菜单项均可解析到实际入口"
  print_command_table() { :; }
  gray_echo() { :; }
  ensure_fzf() { return 91; }
  show_text_menu() { :; }
  error_echo() { :; }
  assert_status 0 run_main_business_flow --plain || return 1
  assert_status 91 run_main_business_flow || return 1
  ensure_fzf() { FZF_BIN="$fixture_root/brew"; }
  show_menu() {
    [[ "$JOBS_LIST_FZF_BIN" == "$FZF_BIN" && "$PATH" == "$fixture_root:"* ]] || return 1
    : > "$fixture_root/fzf-forwarded"
  }
  run_main_business_flow || return 1
  [[ -f "$fixture_root/fzf-forwarded" ]] || return 1
  print -r -- 'PASS list 文本模式、失败状态与子功能 fzf 路径'
)

run_df_routes() (
  load_script_functions jdf || return 1
  JOBS_DF_DOMAIN_DISABLED=true
  error_echo() { :; }
  jobs_df_ensure_dependencies() {
    : > "$fixture_root/df-dependencies"
    return 93
  }
  assert_status 1 jobs_df_run_one_session "$fixture_root/missing-directory" || return 1
  [[ ! -e "$fixture_root/df-dependencies" ]] || return 1
  assert_status 93 jobs_df_run_one_session "$fixture_root" || return 1
  [[ -f "$fixture_root/df-dependencies" ]] || return 1
  print -r -- 'PASS jdf 先验证目录，再准备依赖并透传失败'
)

main() {
  local scripts_root="${${(%):-%x}:A:h:h:h:h}"
  local fixture_root fake_brew
  print -r -- '此测试只使用替身校验依赖准备。按回车继续，Ctrl+C 取消。'
  if [[ "${1:-}" != --yes ]]; then
    [[ -t 0 ]] && IFS= read -r || return 130
  fi
  fixture_root="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/jobs-list-tools.XXXXXXXX")" || return 1
  print -r -- "隔离夹具：$fixture_root"
  load_script_functions tunnel || return 1
  write_brew_fixture || return 1
  run_package_case healthy --formula jq 0 '' || return 1
  run_package_case missing --cask ngrok 0 'install --cask ngrok' || return 1
  run_package_case reinstall --formula jq 0 'reinstall --formula jq' || return 1
  run_package_case network --formula jq 0 $'install --formula jq\ninstall --formula jq' || return 1
  run_package_case broken --formula jq 1 'install --formula jq' || return 1
  run_package_case permission --formula jq 73 'install --formula jq' || return 1
  run_package_case interrupted --formula jq 130 'install --formula jq' || return 1
  run_tunnel_routes || return 1
  run_list_routes || return 1
  run_df_routes
}

main "$@"
