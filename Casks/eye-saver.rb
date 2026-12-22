cask "eye-saver" do
  version "1.3.0"
  sha256 "c4af5b7d1c37c475722ea35bcd9846c5c1bdba4522451573b52b2fe87e15794f"

  url "https://github.com/anonimizerme/eye-saver/releases/download/v#{version}/EyeSaver-#{version}-arm64.pkg"
  name "Eye Saver"
  desc "Cycle the native Eye Saver mode on a Samsung S27B80P monitor"
  homepage "https://github.com/anonimizerme/eye-saver"

  depends_on arch: :arm64
  depends_on macos: :golden_gate

  # Homebrew's pkg stanza chooses the system volume. Eye Saver installs per user.
  installer script: {
    executable: "/usr/sbin/installer",
    args:       ["-pkg", "#{staged_path}/EyeSaver-#{version}-arm64.pkg", "-target", "CurrentUserHomeDirectory"],
  }

  uninstall_preflight_steps do
    run "/bin/bash", args: ["-c", <<~'SHELL']
      if /usr/bin/pgrep -u "$(/usr/bin/id -u)" -x ddc-key >/dev/null; then
        echo "Wait for the active monitor command to finish before removing or upgrading Eye Saver." >&2
        exit 1
      fi
      /usr/bin/pkill -u "$(/usr/bin/id -u)" -x EyeSaver || true
      /usr/bin/pkill -u "$(/usr/bin/id -u)" -x EyeSaverControl || true
    SHELL
  end

  uninstall script: {
    executable:   "/usr/sbin/pkgutil",
    args:         ["--volume", Dir.home, "--forget", "local.eyesaver.pkg"],
    must_succeed: false,
  }, trash: "#{Dir.home}/Applications/EyeSaver.app"

  caveats <<~EOS
    Eye Saver is installed in ~/Applications/EyeSaver.app.
    Add Eye Saver using Control Center's Edit Controls gallery.
    Close the monitor's menu before switching modes.
  EOS
end
