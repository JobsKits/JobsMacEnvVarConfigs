# frozen_string_literal: true
# Jobs：只在临时 HOME 中验证通用缓存选择与保护，不执行真实 clean。
require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'
require 'json'
require 'open3'
require 'pty'
require 'shellwords'
require 'timeout'

class CacheScopeTests < Minitest::Test
  TERMINAL = File.expand_path('../../【MacOS】clean.command', __dir__)
  MENU = File.expand_path('../../../../../../OS@Extension/MacOS@Extension/【MacOS】磁盘空间总览（附：磁盘清理）/Scripts/【MacOS】清理磁盘空间.command/【MacOS】清理磁盘空间.command', __dir__)
  SCRIPTS = [TERMINAL, MENU].freeze

  def fixtures(source_transform = nil, scripts: SCRIPTS)
    scripts.each do |script|
      Dir.mktmpdir('jobs-cache-scope-') do |directory|
        directory = File.realpath(directory)
        home = File.join(directory, '不同电脑 用户')
        temp = File.join(directory, '临时目录')
        cache = File.join(home, 'Library/Caches')
        FileUtils.mkdir_p([cache, temp])
        source = File.read(script).sub(/^(?:main|initialize_script_module) "\$@"\s*\z/, '')
        source = source_transform.call(source) if source_transform
        definitions = File.join(directory, 'definitions.zsh')
        File.write(definitions, source)
        begin
          yield home, temp, cache, definitions
        ensure
          Dir.glob(File.join(directory, '**/*'), File::FNM_DOTMATCH).reverse_each do |path|
            File.chmod(File.directory?(path) ? 0o700 : 0o600, path) unless File.symlink?(path)
          rescue Errno::ENOENT, Errno::EPERM
            # 夹具只还原本轮路径，允许测试已删除的对象不存在。
          end
        end
      end
    end
  end

  def code_prefix
    <<~'ZSH'
      source "$1"
      JOBS_CLEAN_CONFIRMED=1
      LOG_FILE="$TMPDIR/scope.log"
      : > "$LOG_FILE"
      log() { print -r -- "$1" | tee -a "$LOG_FILE"; }
      jobs_clean_cache_select_candidates() { /usr/bin/awk -F '\t' '$1 ~ /^[0-9]+$/ {print $1}' "$1"; }
      jobs_clean_cache_confirm_selected() { return 0; }
    ZSH
  end

  def run_code(home, temp, definitions, code)
    Open3.capture3({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'PLAIN_OUTPUT' => '1' }, '/bin/zsh', '-c', code_prefix + code, '--', definitions)
  end

  def run_runtime(home, temp, definitions, code)
    Open3.capture3({ 'HOME' => home, 'TMPDIR' => temp, 'NO_COLOR' => '1', 'PLAIN_OUTPUT' => '1' }, '/bin/zsh', '-f', '-c', "source \"$1\"\n" + code, '--', definitions)
  end

  def test_runtime_without_confirmation_does_not_create_logs
    fixtures do |home, temp, _cache, definitions|
      out, err, status = run_runtime(home, temp, definitions, <<~'ZSH')
        JOBS_CLEAN_CONFIRMED=0
        jobs_clean_prepare_runtime
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_empty Dir.children(temp)
    end
  end

  def test_runtime_lock_spans_cleanup_and_logs_remain_private_and_unique
    fixtures do |home, temp, _cache, definitions|
      sentinel = File.join(temp, 'keep.log')
      File.write(sentinel, 'keep existing log')
      %w[JobsClean.XXXXXXXX JobsDiskSpaceCleanup.XXXXXXXX.log].each do |name|
        File.symlink(sentinel, File.join(temp, name))
      end
      out, err, status = run_runtime(home, temp, definitions, <<~'ZSH')
        umask 000
        jobs_clean_confirm_start() { return 0; }
        jobs_clean_run_xcode_stage() { return 0; }
        jobs_clean_run_emulator_stage() { return 0; }
        jobs_clean_run_developer_stage() { return 0; }
        show_script_intro_and_wait() { JOBS_CLEAN_CONFIRMED=1; }
        clean() {
          [[ -d "$JOBS_DISK_CLEAN_LOCK" && -f "$JOBS_DISK_CLEAN_LOCK/pid" ]] || return 90
          (jobs_clean_prepare_runtime > /dev/null 2>&1) && return 91
          printf 'TEST_LOG:%s\n' "$LOG_FILE"
          if [[ "$run_label" == first ]]; then
            print -r -- 'first run retained' > "$LOG_FILE"
          fi
        }
        for run_label in first second; do
          jobs_clean_run_stages || exit $?
          [[ ! -e "$TMPDIR/JobsDiskSpaceCleanup-${UID}.lock" ]] || exit 92
        done
      ZSH
      assert status.success?, out + err
      logs = out.lines.grep(/^TEST_LOG:/).map { |line| line.delete_prefix('TEST_LOG:').chomp }
      assert_equal 2, logs.size
      refute_equal logs[0], logs[1]
      logs.each do |path|
        assert_equal temp, File.dirname(path)
        assert File.file?(path), path
        refute File.symlink?(path), path
        assert_equal 0o600, File.stat(path).mode & 0o777
      end
      assert_equal "first run retained\n", File.read(logs.first)
      assert_empty File.read(logs.last)
      assert_equal 'keep existing log', File.read(sentinel)
    end
  end

  def test_runtime_log_creation_failure_stops_before_regular_cleanup
    fixtures do |home, temp, _cache, definitions|
      missing_temp = File.join(temp, '不存在 临时目录')
      out, err, status = run_runtime(home, missing_temp, definitions, <<~'ZSH')
        jobs_clean_confirm_start() { return 0; }
        jobs_clean_run_xcode_stage() { return 0; }
        jobs_clean_run_emulator_stage() { return 0; }
        jobs_clean_run_developer_stage() { return 0; }
        show_script_intro_and_wait() { JOBS_CLEAN_CONFIRMED=1; }
        jobs_clean_run_regular_stage() { print -r -- 'unexpected cleanup'; }
        jobs_clean_run_stages
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_includes err, '无法在临时目录创建本轮日志'
      assert_includes err, missing_temp
      refute_includes out, 'unexpected cleanup'
      refute File.exist?(missing_temp)
    end
  end

  def test_clean_machine_uses_explicit_selection_and_keeps_unselected
    fixtures do |home, temp, cache, definitions|
      File.write(File.join(cache, '普通 应用'), 'remove')
      File.write(File.join(cache, 'keep'), 'keep')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_clean_cache_select_candidates() { /usr/bin/awk -F '\t' '$2 ~ /^普通/ {print $1}' "$1"; }
        jobs_clean_user_caches
      ZSH
      assert status.success?, out + err
      refute File.exist?(File.join(cache, '普通 应用'))
      assert_equal 'keep', File.read(File.join(cache, 'keep'))
    end
  end

  def test_emulator_stage_failure_survives_regular_cleanup_and_cancel_stops_it
    [1, 130].each do |emulator_code|
      fixtures do |home, temp, _cache, definitions|
        out, err, status = run_runtime(home, temp, definitions, <<~ZSH)
          jobs_clean_confirm_start() { print confirmed; }
          jobs_clean_xcode_stage() { print xcode; }
          jobs_clean_emulator_stage() { print emulator; return #{emulator_code}; }
          jobs_clean_developer_stage() { print developer; }
          show_script_intro_and_wait() { print regular_confirmed; }
          jobs_clean_prepare_runtime() { print runtime_prepared; }
          clean() { print regular_executed; }
          warn_echo() { print -r -- "$1"; }
          jobs_clean_run_stages
        ZSH
        assert_equal emulator_code, status.exitstatus, out + err
        assert_equal %w[confirmed xcode emulator], out.lines.first(3).map(&:chomp)
        if emulator_code == 130
          refute_includes out, 'regular_confirmed'
        else
          assert_equal %w[developer regular_confirmed runtime_prepared regular_executed], out.lines[3, 4].map(&:chomp)
          assert_includes out, '模拟器 1'
        end
      end
    end
  end

  def test_empty_selection_never_checks_or_deletes_candidates
    fixtures do |home, temp, cache, definitions|
      File.write(File.join(cache, 'keep'), 'keep')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_clean_cache_select_candidates() { return 0; }
        jobs_clean_cache_snapshot() { print unexpected >> "$TMPDIR/checks"; return 99; }
        jobs_clean_user_caches
      ZSH
      assert status.success?, out + err
      assert File.exist?(File.join(cache, 'keep'))
      refute File.exist?(File.join(temp, 'checks'))
    end
  end

  def test_nonempty_confirmation_skips_and_eof_propagates_cancel
    [2, 130].each do |confirm_code|
      fixtures do |home, temp, cache, definitions|
        File.write(File.join(cache, 'keep'), 'keep')
        out, err, status = run_code(home, temp, definitions, "jobs_clean_cache_confirm_selected() { return #{confirm_code}; }\njobs_clean_user_caches\n")
        assert_equal(confirm_code == 2 ? 0 : 130, status.exitstatus, out + err)
        assert_equal 'keep', File.read(File.join(cache, 'keep'))
      end
    end
  end

  def test_randomly_named_development_and_sdk_trees_are_protected
    fixtures do |home, temp, cache, definitions|
      %w[go.mod package.json Cargo.toml pyvenv.cfg package.xml source.properties .git].each_with_index do |marker, index|
        tree = File.join(cache, "random-#{index}/deep")
        FileUtils.mkdir_p(tree)
        File.write(File.join(tree, marker), 'managed')
      end
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, out + err
      assert_equal 7, Dir.children(cache).size
      assert_includes out + err, '源码、依赖或SDK标记'
    end
  end

  def test_regular_cache_selection_cannot_bypass_developer_stage
    fixtures do |home, temp, cache, definitions|
      protected_paths = ['com.apple.dt.Xcode', 'CocoaPods', '自定义工具缓存/Gradle/caches/modules-2'].map do |name|
        directory = File.join(cache, name)
        FileUtils.mkdir_p(directory)
        File.join(directory, 'payload').tap { |file| File.write(file, 'keep') }
      end
      ordinary = File.join(cache, '普通缓存')
      File.write(ordinary, 'remove')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        export GRADLE_USER_HOME="$HOME/Library/Caches/自定义工具缓存/Gradle"
        jobs_clean_user_caches
      ZSH
      assert status.success?, out + err
      refute File.exist?(ordinary)
      protected_paths.each { |file| assert_equal 'keep', File.read(file) }
    end
  end

  def test_readonly_directory_with_writable_file_is_protected_without_permission_changes
    fixtures do |home, temp, cache, definitions|
      tree = File.join(cache, 'random-environment')
      FileUtils.mkdir_p(tree)
      File.write(File.join(tree, 'module.go'), 'keep')
      File.chmod(0o555, tree)
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, out + err
      assert_equal 'keep', File.read(File.join(tree, 'module.go'))
      assert_equal 0o555, File.stat(tree).mode & 0o777
    end
  end

  def test_nested_link_and_nonlocal_device_preserve_entire_candidate
    fixtures do |home, temp, cache, definitions|
      tree = File.join(cache, 'contains-link')
      outside = File.join(temp, 'outside')
      FileUtils.mkdir_p(tree)
      File.write(outside, 'keep')
      File.symlink(outside, File.join(tree, 'alias'))
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, out + err
      assert File.symlink?(File.join(tree, 'alias'))
      assert_equal 'keep', File.read(outside)
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_cache_snapshot "$HOME/Library/Caches/contains-link" invalid "$TMPDIR/snapshot"')
      assert_equal 2, status.exitstatus, out + err
    end
  end

  def test_scan_budget_and_depth_are_conservative
    transform = ->(source) { source.sub('count < 10000', 'count < 3') }
    fixtures(transform) do |home, temp, cache, definitions|
      tree = File.join(cache, 'many-items')
      FileUtils.mkdir_p(tree)
      5.times { |index| File.write(File.join(tree, index.to_s), 'keep') }
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, out + err
      assert_equal 5, Dir.children(tree).size
      assert_includes out + err, '预算'
    end
    fixtures do |home, temp, cache, definitions|
      tree = File.join(cache, 'deep')
      FileUtils.mkdir_p(File.join(tree, *(['d'] * 65)))
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, out + err
      assert File.directory?(tree)
      assert_includes out + err, '64层'
    end
  end

  def test_stream_idle_timeout_preserves_candidate_and_finishes
    transform = ->(source) { source.sub('/usr/bin/find -P -x "$target" -print0', 'jobs_test_slow_find "$target"') }
    fixtures(transform) do |home, temp, cache, definitions|
      File.write(File.join(cache, 'keep'), 'keep')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_test_slow_find() { zmodload zsh/zselect; zselect -t 200; }
        jobs_clean_user_caches
      ZSH
      assert status.success?, out + err
      assert File.exist?(File.join(cache, 'keep'))
      assert_includes out + err, '完整返回'
    end
  end

  # 同一缓存内的多个名称可以一起清理，目录外的硬链接不能被本次选择授权。
  def test_cache_hard_links_must_all_be_in_the_confirmed_tree
    fixtures do |home, temp, cache, definitions|
      tree = File.join(cache, 'GeoServices', 'Resources')
      FileUtils.mkdir_p(tree)
      original = File.join(tree, 'sky.png')
      File.write(original, 'tiles')
      File.link(original, File.join(tree, 'sky@2x.png'))
      File.link(original, File.join(tree, 'sky@3x.png'))
      outside = File.join(temp, 'outside')
      File.write(outside, 'keep')
      File.link(outside, File.join(cache, 'external'))
      out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
      assert status.success?, out + err
      refute File.exist?(File.join(cache, 'GeoServices'))
      assert_equal 2, File.stat(outside).nlink
      assert_includes out + err, '硬链接'
      assert_includes out + err, '可重试失败 0 项'
    end
  end

  # 打开的文件在确认前就要退出计划，名称前缀相同的空闲候选不受影响。
  def test_open_cache_is_excluded_from_review
    fixtures do |home, temp, cache, definitions|
      folder = File.join(cache, 'active db')
      FileUtils.mkdir_p(folder)
      database = File.join(folder, 'Cache.db-wal')
      File.write(database, 'active')
      File.write(File.join(cache, 'active db-old'), 'stale')
      File.open(database, 'r') do
        out, err, status = run_code(home, temp, definitions, 'jobs_clean_user_caches')
        assert status.success?, out + err
        assert_includes out + err, '缓存正在使用'
        assert_includes out + err, '本轮删除 1 项'
      end
      assert_equal 'active', File.read(database)
      refute File.exist?(File.join(cache, 'active db-old'))
    end
  end

  # 删除期间的真实改写必须保留，禁止伪装成可以直接回车重试的 I/O 失败。
  def test_edit_during_removal_requires_reselection
    fixtures do |home, temp, cache, definitions|
      tree = File.join(cache, 'live')
      FileUtils.mkdir_p(tree)
      item = File.join(tree, 'file')
      File.write(item, 'old')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        functions -c jobs_clean_cache_remove_snapshot original_remove_snapshot
        jobs_clean_cache_remove_snapshot() {
          print -n new > "$1/file"
          original_remove_snapshot "$@"
        }
        jobs_clean_user_caches
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal 'new', File.read(item)
      assert_includes out + err, '删除前成员已被替换或修改'
      assert_includes out + err, '保护保留 1 项，可重试失败 0 项'
      refute_includes out + err, '缓存删除失败'
    end
  end

  def test_open_check_failure_does_not_authorize_deletion
    fixtures do |home, temp, cache, definitions|
      item = File.join(cache, 'pending')
      File.write(item, 'keep')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_clean_cache_open_items() { return 1; }
        jobs_clean_cache_confirm_selected() { print unexpected; return 0; }
        jobs_clean_user_caches
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal 'keep', File.read(item)
      refute_includes out + err, 'unexpected'
    end
  end

  # 仅当一个硬链接确实已被本轮移除，重试才采用剩余名称的新状态。
  def test_retry_after_partial_hard_link_removal
    transform = ->(source) { source.sub('/bin/rm -f -- "$entry"', 'jobs_test_remove "$entry"') }
    fixtures(transform) do |home, temp, cache, definitions|
      folder = File.join(cache, 'pair')
      FileUtils.mkdir_p(folder)
      File.write(File.join(folder, 'a'), 'same')
      File.link(File.join(folder, 'a'), File.join(folder, 'b'))
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_test_remove() {
          [[ -e "$TMPDIR/retry" ]] || return 1
          /bin/rm -- "$1"
        }
        run_sequence() {
          local -i JOBS_CLEAN_CACHE_PLAN_READY=0
          local JOBS_CLEAN_CACHE_ROOT_ID=""
          local -A JOBS_CLEAN_CACHE_PENDING=() JOBS_CLEAN_CACHE_ORIGINAL=() JOBS_CLEAN_CACHE_RESELECT_REQUIRED=()
          jobs_clean_user_caches && return 91
          : > "$TMPDIR/retry"
          jobs_clean_user_caches
        }
        run_sequence
      ZSH
      assert status.success?, out + err
      refute File.exist?(folder)
      assert_includes out + err, '可重试失败 1 项'
      assert_includes out + err, '本轮删除 1 项'
    end
  end

  def test_new_link_during_removal_keeps_the_other_name
    transform = ->(source) { source.sub('/bin/rm -- "$entry" || return $?', 'jobs_test_unlink "$entry" || return $?') }
    fixtures(transform) do |home, temp, cache, definitions|
      folder = File.join(cache, 'linked')
      FileUtils.mkdir_p(folder)
      File.write(File.join(folder, 'first'), 'old')
      File.link(File.join(folder, 'first'), File.join(folder, 'second'))
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_test_unlink() {
          /bin/ln "$1" "$TMPDIR/extra" && /bin/rm -- "$1"
        }
        jobs_clean_user_caches
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal 1, Dir.children(folder).size
      assert_equal 'old', File.read(File.join(temp, 'extra'))
      assert_includes out + err, '硬链接状态异常'
      assert_includes out + err, '保护保留 1 项，可重试失败 0 项'
    end
  end

  def test_changed_confirmed_cache_leaves_retry_queue_but_remains_incomplete
    transform = ->(source) { source.sub('jobs_clean_cache_remove_snapshot "$item" "$work/snapshot"', 'jobs_test_remove_cache "$item"') }
    fixtures(transform) do |home, temp, cache, definitions|
      tree = File.join(cache, 'retry-tree')
      FileUtils.mkdir_p(tree)
      File.write(File.join(tree, 'original'), 'keep')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        run_sequence() {
          local -i JOBS_CLEAN_CACHE_PLAN_READY=0
          local JOBS_CLEAN_CACHE_ROOT_ID=""
          local -A JOBS_CLEAN_CACHE_PENDING=() JOBS_CLEAN_CACHE_ORIGINAL=() JOBS_CLEAN_CACHE_RESELECT_REQUIRED=()
          jobs_test_remove_cache() { print attempt >> "$TMPDIR/attempts"; return 1; }
          jobs_clean_user_caches && return 91
          print new > "$HOME/Library/Caches/retry-tree/new"
          jobs_clean_user_caches && return 92
          [[ ${#JOBS_CLEAN_CACHE_PENDING} == 0 ]] || return 93
          jobs_clean_user_caches && return 94
          return 0
        }
        run_sequence
      ZSH
      assert status.success?, out + err
      assert_equal 1, File.readlines(File.join(temp, 'attempts')).size
      assert File.exist?(File.join(tree, 'new'))
      assert_includes out + err, '确认后的新增'
    end
  end

  def test_new_file_created_after_last_scan_is_never_recursively_removed
    fixtures do |home, temp, cache, definitions|
      tree = File.join(cache, 'live-cache')
      FileUtils.mkdir_p(tree)
      File.write(File.join(tree, 'old'), 'old')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        functions -c jobs_clean_cache_remove_snapshot original_remove_snapshot
        jobs_clean_cache_remove_snapshot() {
          print new > "$1/new"
          original_remove_snapshot "$@"
        }
        jobs_clean_user_caches
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal "new\n", File.read(File.join(tree, 'new'))
      refute File.exist?(File.join(tree, 'old'))
    end
  end

  def test_same_inode_same_size_edit_after_confirmation_is_preserved
    fixtures do |home, temp, cache, definitions|
      item = File.join(cache, 'active-file')
      File.write(item, 'old')
      inode = File.stat(item).ino
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_clean_cache_confirm_selected() { print -n new > "$HOME/Library/Caches/active-file"; return 0; }
        jobs_clean_user_caches
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal inode, File.stat(item).ino
      assert_equal 'new', File.read(item)
      assert_includes out + err, '候选已变化'
    end
  end

  def test_protected_caches_do_not_prompt_again_after_other_failures_recover
    fixtures(nil, scripts: [TERMINAL]) do |home, temp, cache, definitions|
      changed = File.join(cache, 'changed')
      recoverable = File.join(cache, 'recoverable')
      FileUtils.mkdir_p(changed)
      File.write(File.join(changed, 'original'), 'keep')
      File.write(recoverable, 'clean later')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_disk_clean_history() { return 0; }
        jobs_clean_move_indexed_build_apps_to_trash() { return 0; }
        jobs_clean_orphaned_simulators() { return 0; }
        jobs_clean_unregister_non_macos_development_apps() { return 0; }
        jobs_clean_refresh_application_lists() { return 0; }
        jobs_clean_homebrew_cleanup() { [[ -f "$TMPDIR/retry" ]]; }
        functions -c jobs_clean_cache_remove_snapshot original_remove_snapshot
        jobs_clean_cache_remove_snapshot() {
          print -r -- "${1:t}" >> "$TMPDIR/attempts"
          [[ -f "$TMPDIR/retry" ]] || return 1
          original_remove_snapshot "$@"
        }
        jobs_clean_confirm_retry() {
          [[ ! -e "$TMPDIR/retry" ]] || { print unexpected >> "$TMPDIR/attempts"; return 1; }
          : > "$TMPDIR/retry"
          print fresh > "$HOME/Library/Caches/changed/new"
        }
        clean
      ZSH
      assert_equal 1, status.exitstatus, out + err
      assert_equal %w[changed recoverable recoverable], File.readlines(File.join(temp, 'attempts'), chomp: true).sort
      assert_equal 'keep', File.read(File.join(changed, 'original'))
      assert_equal "fresh\n", File.read(File.join(changed, 'new'))
      refute File.exist?(recoverable)
      assert_includes out + err, '重新运行清理、选择并确认当前范围'
      refute_includes out + err, '清理已完成'
    end
  end

  def test_only_immutable_or_append_flags_are_blocked
    { 64 => 0, 2 => 2, 262144 => 2 }.each do |flag, expected|
      transform = ->(source) { source.sub('%u|%f|%HT', "%u|#{flag}|%HT") }
      fixtures(transform) do |home, temp, cache, definitions|
        File.write(File.join(cache, 'flagged'), 'keep')
        out, err, status = run_code(home, temp, definitions, 'jobs_clean_cache_snapshot "$HOME/Library/Caches/flagged" "$(/usr/bin/stat -f %d "$HOME/Library/Caches")" "$TMPDIR/snapshot"')
        assert_equal expected, status.exitstatus, out + err
        assert File.exist?(File.join(cache, 'flagged'))
      end
    end
  end

  def test_selector_and_confirmation_tool_failure_cannot_become_success_on_retry
    %w[jobs_clean_cache_select_candidates jobs_clean_cache_confirm_selected].each do |method|
      fixtures do |home, temp, cache, definitions|
        File.write(File.join(cache, 'keep'), 'keep')
        out, err, status = run_code(home, temp, definitions, <<~ZSH)
          #{method}() { return 1; }
          run_sequence() {
            local -i JOBS_CLEAN_CACHE_PLAN_READY=0
            local JOBS_CLEAN_CACHE_ROOT_ID=""
            local -A JOBS_CLEAN_CACHE_PENDING=() JOBS_CLEAN_CACHE_ORIGINAL=()
            jobs_clean_user_caches && return 91
            jobs_clean_user_caches && return 92
            return 0
          }
          run_sequence
        ZSH
        assert status.success?, out + err
        assert_equal 'keep', File.read(File.join(cache, 'keep'))
      end
    end
  end

  def test_cancelled_member_removal_stops_later_members_and_keeps_exit_code
    transform = ->(source) { source.sub('/bin/rm -f -- "$entry"', 'jobs_test_cancel_remove "$entry"') }
    fixtures(transform) do |home, temp, cache, definitions|
      tree = File.join(cache, 'cancel-tree')
      FileUtils.mkdir_p(tree)
      File.write(File.join(tree, 'a'), 'keep a')
      File.write(File.join(tree, 'b'), 'keep b')
      out, err, status = run_code(home, temp, definitions, <<~'ZSH')
        jobs_test_cancel_remove() { print attempt >> "$TMPDIR/attempts"; return 130; }
        jobs_clean_user_caches
      ZSH
      assert_equal 130, status.exitstatus, out + err
      assert_equal 1, File.readlines(File.join(temp, 'attempts')).size
      assert_equal 'keep a', File.read(File.join(tree, 'a'))
      assert_equal 'keep b', File.read(File.join(tree, 'b'))
    end
  end

  def run_picker(home, temp, definitions, keys)
    transcript = +''
    result = nil
    fixture_code = <<~'ZSH'
      source "$1"
      stty rows 25 columns 110
      printf 'ALL\t全选用户缓存\nSKIP\t跳过\n1\t数据候选\n2\t其它候选\n' > "$TMPDIR/rows"
      jobs_clean_cache_select_candidates "$TMPDIR/rows" > "$TMPDIR/result"
    ZSH
    PTY.spawn({ 'HOME' => home, 'TMPDIR' => temp, 'TERM' => 'xterm-256color', 'NO_COLOR' => '1' }, '/bin/zsh', '-c', fixture_code, '--', definitions) do |reader, writer, pid|
      steps = keys.is_a?(Array) ? keys.dup : [['4/4 (0)', keys]]
      offset = 0
      begin
        Timeout.timeout(8) do
          loop do
            transcript << reader.readpartial(4096)
            if !steps.empty? && transcript.b.include?('数据候选'.b) && transcript.byteslice(offset..-1).include?(steps[0][0])
              writer.write(steps.shift[1])
              writer.flush
              offset = transcript.bytesize
            end
          end
        end
      rescue EOFError, Errno::EIO
        # 进程正常结束后PTY关闭。
      rescue Timeout::Error
        Process.kill('TERM', pid) rescue nil
        File.binwrite('/tmp/jobs-cache-picker-transcript.log', transcript)
        flunk 'fzf交互超时；隔离输出已保留'
      ensure
        _, result = Process.wait2(pid) rescue nil
      end
    end
    [transcript.force_encoding(Encoding::UTF_8).scrub, result, File.read(File.join(temp, 'result'))]
  end

  def test_real_fzf_space_uses_current_row_only_without_an_existing_selection
    skip 'fzf unavailable' unless system('/bin/zsh', '-c', 'command -v fzf >/dev/null')
    {
      ' ' => [0, "1\n2\n"], # 首次显示时空格直接提交全选候选。
      "\e[B " => [0, ''], # 第二行仍可显式跳过。
      "\e[B\e[B " => [0, "1\n"],
      "\e[B\e[B\r\r " => [0, "1\n"], # 取消最后一个勾选后提交当前行。
      "\e[B\e[B\r\e[B " => [0, "1\n"], # 已选时不增选当前光标。
      "\e[B\e[B\r\e[B\r " => [0, "1\n2\n"],
      "\r" => [0, "1\n2\n"], # 回车单键提交全选。
      "\t\t\r\e[A\e[A\r" => [0, "1\n2\n"],
      "\t\t\r\e[A\e[A " => [0, "1\n2\n"],
      "\t\r " => [0, ''],
      "\t\t\r\e" => [130, ''],
      [['4/4 (0)', '数据'], ['1/4 (0)', "\r"], ['1/4 (1)', ' ']] => [0, "1\n"],
      [['4/4 (0)', '全选'], ['1/4 (0)', "\r"]] => [0, "1\n2\n"],
      [['4/4 (0)', "\t\t\r全选"], ['1/4 (1)', ' ']] => [0, "1\n2\n"],
      "\e" => [130, ''],
      [['4/4 (0)', "\e[B\e[B\rzzzz"], ['0/4 (1)', ' ']] => [0, "1\n"],
      [['4/4 (0)', 'zzzz'], ['0/4 (0)', " \x15"], ['4/4 (0)', "\e[B\e[B "]] => [0, "1\n"]
    }.each do |keys, expected|
      fixtures do |home, temp, _cache, definitions|
        transcript, status, selected = run_picker(home, temp, definitions, keys)
        assert_equal expected[0], status.exitstatus, transcript
        assert_equal expected[1], selected, transcript
      end
    end
  end

  def harmony_log_fixture(home, name)
    instance = File.join(home, name)
    logs = File.join(instance, 'logs')
    FileUtils.mkdir_p(logs)
    File.write(File.join(instance, 'config.ini'), "name=#{name}\n")
    File.write(File.join(logs, 'emulator.log'), name)
    { name: name, uuid: "uuid-#{name}", instancePath: instance, logPath: logs, isRunning: false }
  end

  def harmony_tool_fixture(home, source, instances)
    directory = File.join(home, source)
    FileUtils.mkdir_p(directory)
    rows = File.join(directory, 'rows.json')
    File.write(rows, JSON.generate(instances))
    executable = File.join(directory, 'Emulator')
    File.write(executable, <<~SH)
      #!/bin/sh
      if [ "$1" = -help ]; then
        printf '%s\\n' 'usage: Emulator -list -details'
        exit 0
      fi
      printf '%s\\n' #{Shellwords.escape(source)} >> "$TMPDIR/emulator-probes"
      exec /bin/cat #{Shellwords.escape(rows)}
    SH
    File.chmod(0o700, executable)
    executable
  end

  def run_harmony_selector(home, temp, definitions, sources, steps)
    script = <<~'ZSH'
      source "$1"
      /bin/stty rows 30 columns 150
      unset HARMONY_EMULATOR_BIN
      jobs_emulator_platform_stage harmony "$(print -rl -- "${@:2}")"
    ZSH
    transcript = +''.b
    offset = 0
    result = nil
    finished = false
    env = { 'HOME' => home, 'TMPDIR' => temp, 'TERM' => 'xterm-256color', 'NO_COLOR' => '1' }
    PTY.spawn(env, '/bin/zsh', '-f', '-c', script, '--', definitions, *sources) do |reader, writer, pid|
      begin
        Timeout.timeout(14) do
          loop do
            transcript << reader.readpartial(4096)
            next if steps.empty?

            markers, keys, check = steps.first
            chunk = transcript.byteslice(offset..-1)
            next unless markers.all? { |marker| chunk.include?(marker.b) }

            check&.call
            writer.write(keys)
            writer.flush
            offset = transcript.bytesize
            steps.shift
          end
        end
      rescue EOFError, Errno::EIO
        finished = true
      rescue Timeout::Error
        # 回收停在提示页的夹具，保留终端输出供断言诊断。
      ensure
        unless finished
          begin
            Process.kill('TERM', pid)
          rescue Errno::ESRCH
            # 允许子进程在收尾前自行退出。
          end
        end
        _, result = Process.wait2(pid)
      end
    end
    display = transcript.force_encoding(Encoding::UTF_8).scrub
    assert steps.empty?, "未到达 #{steps.first&.first.inspect}\n#{display.lines.last(12).join}"
    assert result.success?, display
  end

  def test_harmony_fzf_selects_all_sources_and_returns_before_deleting
    skip 'fzf unavailable' unless system('/bin/zsh', '-c', 'command -v fzf >/dev/null')
    script = File.expand_path(ENV.fetch('JOBS_CLEAN_TEST_SCRIPT', TERMINAL))
    fixtures(nil, scripts: [script]) do |home, temp, _cache, definitions|
      alpha = harmony_log_fixture(home, 'Alpha')
      beta = harmony_log_fixture(home, 'Beta')
      shared = harmony_log_fixture(home, 'Shared')
      first = harmony_tool_fixture(home, 'Tool-A', [alpha, shared])
      second = harmony_tool_fixture(home, 'Tool-B', [beta, shared])
      alpha_log, beta_log, shared_log = [alpha, beta, shared].map { |row| File.join(row.fetch(:logPath), 'emulator.log') }
      probes = File.join(temp, 'emulator-probes')
      scan = ['是否扫描 鸿蒙模拟器日志']
      sources_menu = ['DevEco Emulator >', '4/4 (0)']
      all_files_menu = ['鸿蒙模拟器日志 >', '5/5 (0)']
      second_tool_files_menu = ['鸿蒙模拟器日志 >', '4/4 (0)']
      review = ['确认仅清理以上鸿蒙模拟器日志']

      run_harmony_selector(home, temp, definitions, [first, second], [
        [scan, "\r"],
        [sources_menu, "\r"],
        [all_files_menu, "\r"],
        [review, "稍后\e[D", -> {
          selected = Dir.glob(File.join(temp, 'JobsEmulatorCleanup.*/selected.txt')).flat_map { |path| File.readlines(path, chomp: true) }
          assert_equal [alpha_log, beta_log, shared_log].sort, selected.sort
          assert_equal %w[Tool-A Tool-B], File.readlines(probes, chomp: true)
          assert [alpha_log, beta_log, shared_log].all? { |path| File.exist?(path) }
        }],
        [all_files_menu, "\e[D"],
        [sources_menu, "\e[D"],
        [scan, "\r"],
        [sources_menu, "\e[B\e[B\e[B "],
        [second_tool_files_menu, "\e[B\e[B\r\e[B "],
        [review, "\r", -> {
          selected = Dir.glob(File.join(temp, 'JobsEmulatorCleanup.*/selected.txt')).max_by { |path| File.mtime(path) }
          assert_equal [beta_log], File.readlines(selected, chomp: true)
          assert_equal %w[Tool-A Tool-B Tool-B], File.readlines(probes, chomp: true)
          assert [alpha_log, beta_log, shared_log].all? { |path| File.exist?(path) }
        }]
      ])

      assert File.exist?(alpha_log)
      refute File.exist?(beta_log)
      assert File.exist?(shared_log)
      rechecks = File.readlines(probes, chomp: true).drop(3)
      assert_operator rechecks.size, :>=, 2
      assert_equal ['Tool-B'], rechecks.uniq
    end
  end
end
