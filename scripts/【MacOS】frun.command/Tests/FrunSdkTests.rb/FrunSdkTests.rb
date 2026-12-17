# frozen_string_literal: true

# Jobs：在隔离工程里执行完整 frun。项目入口、SDK 和 hdc 数据都是本地替身。
require 'fileutils'
require 'io/console'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'pty'
require 'timeout'
require 'tmpdir'

class FrunSdkTests < Minitest::Test
  SCRIPT = File.expand_path('../../【MacOS】frun.command', __dir__)
  RELATIVE = 'lib/有 空格/示例.dart'
  DEVICE = 'e1:2222'
  CATALOG = [
    { id: 'e1:222', name: '同名', targetPlatform: 'android' },
    { id: 'chrome', name: '同名', targetPlatform: 'web' }
  ].freeze

  def setup
    @tmp = File.realpath(Dir.mktmpdir('jobs-frun-test-'))
    @project = File.join(@tmp, '工程 [$]')
    @trace = File.join(@tmp, 'calls')
    @env = {
      'HOME' => @tmp, 'TMPDIR' => @tmp, 'TRACE' => @trace,
      'NO_COLOR' => '1', 'TERM' => 'xterm-256color', 'FZF_DEFAULT_OPTS' => '--filter=chrome',
      'DEVICES' => JSON.generate(CATALOG), 'HDC' => DEVICE
    }
    @script = write('复制 脚本/frun.command', File.read(SCRIPT))
    write('_lib/【MacOS】jobs_flutter_lib.zsh/【MacOS】jobs_flutter_lib.zsh', <<~'ZSH')
      jobs_flutter_prepare_sdk() {
        flutter_sdk_command=("$PWD/.fvm/flutter_sdk/bin/flutter")
      }
    ZSH
    @target = write(File.join(@project, RELATIVE), "void main() {}\n")
    write(File.join(@project, 'pubspec.yaml'), spec('jobs_flutter_base_config'))
    write(File.join(@project, 'pubspec.ohos.yaml'), spec('jobs_flutter_base_config'))
    write(File.join(@project, 'Scripts/Tools/flutter.rb/flutter.rb'), <<~'APP')
      require 'json'
      module JobsFlutter
        def self.hdc_targets
          ENV.fetch('HDC').split
        end
      end
      if $PROGRAM_NAME == __FILE__
        File.open(ENV.fetch('TRACE'), 'a') { |f| f.puts JSON.generate([Dir.pwd, *ARGV]) }
        if ARGV == %w[stable devices --machine]
          puts ENV.fetch('DEVICES')
        else
          puts '前台运行' if STDIN.tty? && STDOUT.tty?
          exit ENV.fetch('RESULT', '0').to_i
        end
      end
    APP
    sdk = write(File.join(@project, '.fvm/flutter_sdk/bin/flutter'), <<~'SDK')
      #!/bin/zsh
      if [[ "$1" == devices ]]; then
        print -r -- '["refresh"]' >> "$TRACE"
        print -r -- "$REFRESH"
      else
        print -r -- '["ordinary"]' >> "$TRACE"
      fi
    SDK
    File.chmod(0o700, sdk)
  end

  def teardown
    FileUtils.remove_entry_secure(@tmp)
  end

  def write(name, contents)
    file = File.expand_path(name, @tmp)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, contents)
    file
  end

  def spec(name)
    "name: #{name}\ndependencies:\n  flutter: {sdk: flutter}\n"
  end

  def calls
    return [] unless File.exist?(@trace)

    File.readlines(@trace).map { |line| JSON.parse(line) }
  end

  def invoke(code, *args)
    output, result = Open3.capture2e(@env, '/bin/zsh', @script, *args, chdir: @tmp)
    assert_equal code, result.exitstatus, output
    output
  end

  def test_explicit_device_no_discovery_and_exact_arguments
    @env['RESULT'] = '37'
    invoke(37, '--yes', '-d', DEVICE, @target, '--', '--dart-define=key=原 样')
    assert_equal [[@project, 'run', '-d', DEVICE, '-t', RELATIVE, '--dart-define=key=原 样']], calls
  end

  def test_dry_run_and_noninteractive
    %w[--dry-run --check].each do |option|
      assert_includes invoke(0, option, @target, '-d', 'chrome'), 'flutter.rb run -d chrome'
    end
    assert_empty Dir.glob(File.join(@tmp, 'frun.*'))
    assert_includes invoke(2, '--yes', @target), '指定 -d'
    invoke(2, '--yes', @target, '--', '--device-id=other')
    assert_empty calls
  end

  def test_nearest_pubspec_and_foreign_project
    write(File.join(@project, 'lib/pubspec.yaml'), spec('example'))
    FileUtils.ln_s('../.fvm', File.join(@project, 'lib/.fvm'))
    invoke(0, '--yes', @target)
    write(File.join(@project, 'pubspec.yaml'), spec('jobs_flutter_base_config_other'))
    invoke(0, '--yes', write(File.join(@project, 'demo.dart'), 'void main() {}'))
    assert_equal [%w[ordinary], %w[ordinary]], calls
  end

  def jobs_example
    package = File.join(@project, 'JobsByPubs/JobsRefreshByPub')
    example = File.join(package, 'example')
    [package, example].each do |dir|
      write(File.join(dir, 'pubspec.yaml'), spec('jobs_refresh_load'))
      write(File.join(dir, 'pubspec.ohos.yaml'), spec('jobs_refresh_load'))
    end
    relative = '上拉加载&下拉刷新/Refresh.dart'
    [example, relative, write(File.join(example, relative), 'void main() {}')]
  end

  def test_jobs_example_keeps_package_relative_target
    example, relative, file = jobs_example
    invoke(0, '--yes', '--device', DEVICE, file, '--', '--release')
    assert_equal [[example, 'run', '--package', 'JobsRefreshByPub/example',
                   '-d', DEVICE, '-t', relative, '--release']], calls
  end

  def test_jobs_example_refresh_uses_root_sdk
    example, relative, file = jobs_example
    @env.update('HDC' => '', 'DEVICES' => '[]', 'REFRESH' => JSON.generate([{ id: 'web', name: '示例设备' }]))
    terminal(['--yes', file], [['刷新设备', "\r"], ['示例设备', "\r"]], 0)
    assert_equal [[@project, 'stable', 'devices', '--machine'], ['refresh'],
                  [example, 'run', '--package', 'JobsRefreshByPub/example', '-d', 'web', '-t', relative]], calls
  end

  # 使用真实伪终端和 fzf，等候菜单实际绘制后再发按键。
  def terminal(args, steps, expected)
    output = ''.b
    PTY.spawn(@env, '/bin/zsh', @script, *args, chdir: @tmp) do |reader, writer, pid|
      reader.winsize = [30, 160]
      Timeout.timeout(90) do
        steps.each do |marker, input|
          output << reader.readpartial(8192) until output.include?(marker.b)
          output.clear
          writer.write(input)
        end
        begin
          loop { output << reader.readpartial(8192) }
        rescue EOFError, Errno::EIO
          # macOS 在退出时关闭 PTY。
        end
        assert_equal expected, Process.wait2(pid).last.exitstatus, output.inspect
      end
    rescue Timeout::Error
      Process.kill('TERM', pid) rescue nil
      flunk "终端超时 #{output.force_encoding("UTF-8").scrub[-1000..-1] || output}"
    end
  end

  def test_fzf_same_name_exact_id
    terminal(['--yes', @target], [['刷新设备', "\e[B\r"], ['前台运行', '']], 0)
    assert_equal [[@project, 'stable', 'devices', '--machine'], [@project, 'run', '-d', 'chrome', '-t', RELATIVE]], calls
  end

  def test_fzf_hdc
    terminal(['--yes', @target], [['刷新设备', "\e[B\e[B\r"]], 0)
    assert_equal [@project, 'run', '-d', DEVICE, '-t', RELATIVE], calls.last
  end

  def test_fzf_refresh_from_no_device
    @env.update('HDC' => '', 'DEVICES' => '[]', 'REFRESH' => JSON.generate([{ id: 'new', name: '新设备' }]))
    terminal(['--yes', @target], [['刷新设备', "\r"], ['新设备', "\r"]], 0)
    assert_equal [[@project, 'stable', 'devices', '--machine'], ['refresh'], [@project, 'run', '-d', 'new', '-t', RELATIVE]], calls
  end

  def test_fzf_back_and_cancel
    terminal([], [['输入 / 拖入一个', "#{@target}\r"], ['刷新设备', "noresults\e[D"],
                  ['输入 / 拖入一个', "#{@target}\r"], ['刷新设备', "\e"]], 130)
    assert_equal [[@project, 'stable', 'devices', '--machine']] * 2, calls
  end
end
