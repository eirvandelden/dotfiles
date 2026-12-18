#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# On SteamOS, Caps Lock sends F13 on every keyboard except the Model 100: a udev hwdb file maps the
# scan code, and the xkb option `fkeys:basic_13-24` makes the keysym `F13` instead of `XF86Tools`.
# The tests run the real task against a scratch $HOME and hwdb directory. Stubs for `uname`, `sudo`,
# `systemd-hwdb`, `udevadm`, `kreadconfig6` and `kwriteconfig6` come first on PATH. The two KDE stubs
# read and write a real INI file, so the tests assert on `kxkbrc` itself.
class KeyboardRemapLinuxTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  TASK = File.join(REPO_ROOT, "install/tasks/52_configure_keyboard_remap.sh")
  HWDB = File.join(REPO_ROOT, "install/hwdb/70-keyboard-remap.hwdb")
  OPTION = "fkeys:basic_13-24"
  # The system tools the task runs, linked into a scratch bin so a real KDE tool on the host never matches.
  SYSTEM_TOOLS = %w[bash basename cmp dirname install mkdir].freeze

  def test_the_hwdb_maps_caps_lock_to_f13_on_usb_bluetooth_and_built_in_keyboards
    records = hwdb_records

    assert_equal("KEYBOARD_KEY_70039=f13", records.fetch("evdev:input:b0003v*"))
    assert_equal("KEYBOARD_KEY_70039=f13", records.fetch("evdev:input:b0005v*"))
    assert_equal("KEYBOARD_KEY_3a=f13", records.fetch("evdev:atkbd:*"))
  end

  def test_the_hwdb_gives_the_model_100_caps_lock_back_in_its_last_record
    records = hwdb_records

    assert_equal("evdev:input:b0003v3496p0006*", records.keys.last)
    assert_equal("KEYBOARD_KEY_70039=capslock", records.values.last)
  end

  def test_the_task_installs_the_hwdb_file_and_rebuilds_the_database
    run_task

    assert_equal(File.read(HWDB), File.read(installed_hwdb))
    assert_includes(calls, "systemd-hwdb update")
    assert_includes(calls, "udevadm trigger --subsystem-match=input --action=change")
  end

  def test_the_task_adds_the_f13_xkb_option_to_kxkbrc
    run_task

    assert_equal([ OPTION ], layout_options)
    assert_equal("true", layout_value("ResetOldOptions"))
  end

  def test_the_task_keeps_other_kxkbrc_options_and_sets_reset_old_options
    write_kxkbrc("[Layout]\nOptions=caps:escape,compose:ralt\nUse=true\n")

    run_task

    assert_equal([ "caps:escape", "compose:ralt", OPTION ], layout_options)
    assert_equal("true", layout_value("Use"))
    assert_equal("true", layout_value("ResetOldOptions"))
  end

  def test_a_second_run_changes_nothing
    run_task
    kxkbrc = File.read(kxkbrc_path)
    File.write(log_path, "")

    stdout, = run_task

    assert_equal(kxkbrc, File.read(kxkbrc_path))
    refute_match(/kwriteconfig6/, calls.join("\n"))
    assert_match(/already/, stdout)
  end

  def test_with_the_hwdb_file_already_installed_the_task_still_rebuilds_the_database
    run_task
    File.write(log_path, "")

    run_task

    assert_includes(calls, "systemd-hwdb update")
    assert_includes(calls, "udevadm trigger --subsystem-match=input --action=change")
    refute_match(/sudo install/, calls.join("\n"))
  end

  def test_the_task_skips_on_macos_and_debian
    [ [ "Darwin", "steamos" ], [ "Linux", "debian" ] ].each do |kernel, distro|
      run_task(kernel: kernel, distro: distro)

      refute_path_exists(installed_hwdb, "#{distro} got the hwdb file")
      refute_path_exists(kxkbrc_path, "#{distro} got a kxkbrc")
      assert_empty(calls)
    end
  end

  def test_without_kwriteconfig6_the_task_warns
    FileUtils.rm(File.join(bin_dir, "kwriteconfig6"))
    FileUtils.rm(File.join(bin_dir, "kreadconfig6"))

    _stdout, stderr, status = run_task

    assert_predicate(status, :success?)
    assert_match(/XF86Tools/, stderr)
    assert_path_exists(installed_hwdb)
    refute_path_exists(kxkbrc_path)
  end

  def test_install_runs_the_keyboard_remap_task
    install = File.read(File.join(REPO_ROOT, "install.sh"))

    assert_match(/run_task "52_configure_keyboard_remap\.sh"/, install)
  end

  def test_the_task_is_executable
    assert_predicate(File.stat(TASK), :executable?)
  end

  def setup
    @tmp = Dir.mktmpdir
    FileUtils.mkdir_p([ bin_dir, tools_dir, File.join(home, ".config"), hwdb_dir ])
    File.write(log_path, "")
    write_stubs
    link_system_tools
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  private

  def home = File.join(@tmp, "home")
  def bin_dir = File.join(@tmp, "bin")
  def hwdb_dir = File.join(@tmp, "hwdb.d")
  def tools_dir = File.join(@tmp, "tools")
  def log_path = File.join(@tmp, "calls.log")
  def kxkbrc_path = File.join(home, ".config/kxkbrc")
  def installed_hwdb = File.join(hwdb_dir, "70-keyboard-remap.hwdb")
  def calls = File.readlines(log_path, chomp: true)

  # { "evdev:input:b0003v*" => "KEYBOARD_KEY_70039=f13", ... }, in file order.
  def hwdb_records
    blocks = File.read(HWDB).split(/\n\s*\n/).map do |block|
      block.lines(chomp: true).reject { |line| line.start_with?("#") || line.strip.empty? }
    end
    blocks.reject(&:empty?).to_h { |lines| [ lines.first, lines[1].strip ] }
  end

  def write_kxkbrc(content) = File.write(kxkbrc_path, content)

  def layout_value(key)
    File.read(kxkbrc_path)[/^\[Layout\]\n(?:[^\[].*\n)*?#{key}=(.*)$/, 1]
  end

  def layout_options = layout_value("Options").to_s.split(",")

  def run_task(kernel: "Linux", distro: "steamos")
    release = File.join(@tmp, "os-release")
    File.write(release, "ID=#{distro}\nPRETTY_NAME=#{distro}\n")
    File.write(File.join(bin_dir, "uname"), "#!/bin/sh\necho #{kernel}\n")
    FileUtils.chmod(0o755, File.join(bin_dir, "uname"))
    env = { "HOME" => home, "PATH" => "#{bin_dir}:#{tools_dir}", "OS_RELEASE_FILE" => release,
            "HWDB_DIR" => hwdb_dir }
    Open3.capture3(env, TASK)
  end

  # Only these tools, plus the stubs, are on the task's PATH. Ruby runs the two KDE stubs.
  def link_system_tools
    SYSTEM_TOOLS.each { |name| FileUtils.ln_s(system_tool(name), File.join(tools_dir, name)) }
    FileUtils.ln_s(RbConfig.ruby, File.join(tools_dir, "ruby"))
  end

  def system_tool(name)
    ENV["PATH"].split(File::PATH_SEPARATOR).map { |dir| File.join(dir, name) }.find { |path| File.executable?(path) } ||
      raise("#{name} not found on PATH")
  end

  def write_stubs
    stub("sudo", %(printf 'sudo %s\\n' "$*" >> "#{log_path}"\nexec "$@"))
    stub("systemd-hwdb", %(printf 'systemd-hwdb %s\\n' "$*" >> "#{log_path}"))
    stub("udevadm", %(printf 'udevadm %s\\n' "$*" >> "#{log_path}"))
    stub_kde("kreadconfig6", read_script)
    stub_kde("kwriteconfig6", write_script)
  end

  def stub(name, body)
    path = File.join(bin_dir, name)
    File.write(path, "#!/bin/sh\n#{body}\n")
    FileUtils.chmod(0o755, path)
  end

  def stub_kde(name, ruby)
    path = File.join(bin_dir, name)
    File.write(path, ruby)
    FileUtils.chmod(0o755, path)
  end

  # Both stubs share one tiny INI model: `--file`, `--group`, `--key` and an optional value.
  def ini_helpers
    <<~RUBY
      require "fileutils"
      args = ARGV.dup
      opts = {}
      opts[args.shift.delete_prefix("--")] = args.shift while args.first&.start_with?("--")
      value = args.first
      path = File.join(Dir.home, ".config", opts.fetch("file"))
      lines = File.exist?(path) ? File.readlines(path, chomp: true) : []
    RUBY
  end

  def read_script
    <<~RUBY
      #!/usr/bin/env ruby
      #{ini_helpers}
      group = nil
      lines.each do |line|
        group = line[/^\\[(.*)\\]$/, 1] || group
        puts line.delete_prefix("\#{opts["key"]}=") if group == opts["group"] && line.start_with?("\#{opts["key"]}=")
      end
    RUBY
  end

  def write_script
    <<~RUBY
      #!/usr/bin/env ruby
      #{ini_helpers}
      File.open("#{log_path}", "a") { |log| log.puts("kwriteconfig6 \#{ARGV.join(" ")}") }
      header = "[\#{opts["group"]}]"
      lines << header unless lines.include?(header)
      start = lines.index(header) + 1
      stop = (start...lines.size).find { |i| lines[i].start_with?("[") } || lines.size
      row = (start...stop).find { |i| lines[i].start_with?("\#{opts["key"]}=") }
      entry = "\#{opts["key"]}=\#{value}"
      row ? lines[row] = entry : lines.insert(stop, entry)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, lines.join("\\n") + "\\n")
    RUBY
  end
end
