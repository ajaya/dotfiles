# install/launchd.sh - scheduled jobs on macOS (sourced, not run)
# shellcheck shell=bash

# Nightly at 03:30: redact secrets in AI agent transcripts (bin/agent-transcript-scrub).
# Log: ~/Library/Logs/agent-transcript-scrub.log
install_launch_agents() {
  [[ "$OS" == Darwin ]] || return 0
  section "Scheduled jobs (launchd)..."
  local label="io.dotfiles.agent-transcript-scrub"
  local plist="$HOME/Library/LaunchAgents/$label.plist"
  local content
  content="$(cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array><string>$HOME/.local/bin/agent-transcript-scrub</string></array>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string></dict>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>3</integer><key>Minute</key><integer>30</integer></dict>
  <key>LowPriorityIO</key><true/>
  <key>Nice</key><integer>10</integer>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/agent-transcript-scrub.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/agent-transcript-scrub.log</string>
</dict>
</plist>
EOF
)"
  if [[ -f "$plist" && "$(cat "$plist")" == "$content" ]]; then
    note "$label: up to date"
    return 0
  fi
  if $DRY_RUN; then
    dry "write $plist and load it"
    return 0
  fi
  mkdir -p "$HOME/Library/LaunchAgents"
  write_if_changed "$plist" "$content"
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
  if launchctl bootstrap "gui/$(id -u)" "$plist"; then
    note "$label: installed (nightly 03:30)"
  else
    FAILED+=("$label")
  fi
}
