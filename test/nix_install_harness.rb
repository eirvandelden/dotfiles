require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# Shared setup for the Linux install tests. The real install tasks and install/utils.sh run on any host:
# `uname`, `nix`, `systemctl`, `curl`, `git`, `flatpak`, `brew`, `pacman`, `steamos-readonly`, `yay`
# and `apt-get` are stubs on PATH that log their arguments to one file. A scratch HOME, an os-release
# fixture and NIX_DEFAULT_PROFILE (a folder inside the scratch directory) keep every run off the host.
module NixInstallHarness
  REPO_ROOT = File.expand_path("..", __dir__)
  TASKS = File.join(REPO_ROOT, "install/tasks")
  UTILS = File.join(REPO_ROOT, "install/utils.sh")
  # System tools the scripts use, linked into the scratch bin so no host brew, nix or pacman matches.
  REAL_TOOLS = %w[bash cat dirname basename grep jq tr sed mktemp mkdir rm sort head awk readlink env
                  printf tee cp mv ln ls chmod touch wc cut uniq find tail date sh].freeze
  LOGGED_STUBS = %w[systemctl pacman steamos-readonly yay apt-get sudo brew flatpak].freeze

  def setup_install_harness
    @tmp = File.realpath(Dir.mktmpdir("nix-install"))
    @home = File.join(@tmp, "home")
    @bin = File.join(@tmp, "bin")
    @profile = File.join(@tmp, "nix-profile")
    @log = File.join(@tmp, "calls.log")
    @profile_json = File.join(@tmp, "profile.json")
    [ @home, @bin, File.join(@profile, "bin") ].each { |dir| FileUtils.mkdir_p(dir) }
    FileUtils.touch(@log)
    link_real_tools
    write_stubs
  end

  def teardown_install_harness
    FileUtils.remove_entry(@tmp)
  end

  def calls = File.readlines(@log, chomp: true)

  def nix_present! = write_executable(File.join(@profile, "bin/nix"), "#!/bin/sh\n#{nix_stub_body}")

  def profile_element!(url)
    File.write(@profile_json, %({"version":3,"elements":{"dotfiles":{"originalUrl":"#{url}","storePaths":["/nix/store/x"]}}}))
  end

  def foreign_flake_untracked! = FileUtils.touch(File.join(@tmp, "git-untracked"))

  def service_inactive! = FileUtils.touch(File.join(@tmp, "daemon-inactive"))

  def os_release(distro)
    path = File.join(@tmp, "os-release")
    File.write(path, "ID=#{distro}\nPRETTY_NAME=\"#{distro}\"\n")
    path
  end

  def environment(distro: "steamos", extra: {})
    { "HOME" => @home, "PATH" => "#{@bin}:#{File.join(@profile, "bin")}", "OS_RELEASE_FILE" => os_release(distro),
      "NIX_DEFAULT_PROFILE" => @profile, "NO_COLOR" => "1" }.merge(extra)
  end

  def run_task(name, kernel: "Linux", distro: "steamos", extra: {})
    write_executable(File.join(@bin, "uname"), "#!/bin/sh\necho #{kernel}\n")
    out, err, status = Open3.capture3(environment(distro: distro, extra: extra), "bash", File.join(TASKS, name),
                                      unsetenv_others: true)
    [ status, out, err ]
  end

  # Runs bash code after sourcing utils.sh, with the stubs on PATH. `real_git` swaps in the host git.
  def run_function(code, kernel: "Linux", distro: "steamos", real_git: false)
    write_executable(File.join(@bin, "uname"), "#!/bin/sh\necho #{kernel}\n")
    FileUtils.ln_sf(`command -v git`.strip, File.join(@bin, "git")) if real_git
    script = "set -euo pipefail\nsource #{UTILS}\n#{code}"
    out, err, status = Open3.capture3(environment(distro: distro), "bash", "-c", script, unsetenv_others: true)
    [ status, out, err ]
  end

  def write_executable(path, body)
    FileUtils.rm_f(path)
    File.write(path, body)
    FileUtils.chmod(0o755, path)
  end

  private

  def link_real_tools
    REAL_TOOLS.each do |tool|
      path = ENV["PATH"].split(File::PATH_SEPARATOR).map { |dir| File.join(dir, tool) }.find { |p| File.executable?(p) }
      FileUtils.ln_s(path, File.join(@bin, tool)) if path
    end
  end

  def write_stubs
    LOGGED_STUBS.each { |name| write_executable(File.join(@bin, name), logged_stub(name)) }
    write_executable(File.join(@bin, "systemctl"), systemctl_stub)
    write_executable(File.join(@bin, "curl"), curl_stub)
    write_executable(File.join(@bin, "git"), git_stub)
    write_executable(File.join(@bin, "nix"), "#!/bin/sh\n#{nix_stub_body}")
  end

  def logged_stub(name) = %(#!/bin/sh\nprintf '#{name} %s\\n' "$*" >> "#{@log}"\n)

  def systemctl_stub
    <<~SH
      #!/bin/sh
      printf 'systemctl %s\\n' "$*" >> "#{@log}"
      [ ! -e "#{@tmp}/daemon-inactive" ]
    SH
  end

  def curl_stub
    <<~SH
      #!/bin/sh
      printf 'curl %s\\n' "$*" >> "#{@log}"
      out=""
      while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
      [ -n "$out" ] && printf '#!/bin/sh\\nprintf "installer %%s\\\\n" "$*" >> "#{@log}"\\nmkdir -p "#{@profile}/bin"\\nprintf "#!/bin/sh\\\\nexit 0\\\\n" > "#{@profile}/bin/nix"\\nchmod +x "#{@profile}/bin/nix"\\n' > "$out"
      exit 0
    SH
  end

  def git_stub
    <<~SH
      #!/bin/sh
      printf 'git %s\\n' "$*" >> "#{@log}"
      case "$*" in *ls-files*) [ ! -e "#{@tmp}/git-untracked" ] ;; esac
    SH
  end

  def nix_stub_body
    <<~SH
      printf 'nix %s\\n' "$*" >> "#{@log}"
      case "$*" in
        "profile list --json"*) if [ -f "#{@profile_json}" ]; then cat "#{@profile_json}"; else echo '{"version":3,"elements":{}}'; fi ;;
      esac
    SH
  end
end
