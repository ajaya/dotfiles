# install/launchd.sh - scheduled jobs on macOS (sourced, not run)
# shellcheck shell=bash

# One LaunchAgent per job; logs in ~/Library/Logs/NAME.log.
#   agent-transcript-scrub  03:30  redact secrets in AI agent transcripts
#   rotate-secret remind    09:00  phone notification when a credential is due (records only, no decryption)
install_launch_agents() {
  [[ "$OS" == Darwin ]] || return 0
  section "Scheduled jobs (launchd)..."
  launch_agent agent-transcript-scrub 3 30 "$HOME/.local/bin/agent-transcript-scrub"
  launch_agent rotate-secret-remind 9 0 "$HOME/.local/bin/rotate-secret" remind
}

# The account's home folder from the directory service, whatever $HOME says.
real_home() {
  dscl . -read "/Users/$(id -un)" NFSHomeDirectory 2>/dev/null | awk '{print $2}'
}

launch_agent() { # NAME HOUR MINUTE PROGRAM [ARG...]
  local name="$1" hour="$2" minute="$3"; shift 3
  local label="io.dotfiles.$name"
  local plist="$HOME/Library/LaunchAgents/$label.plist"
  local log="$HOME/Library/Logs/$name.log"
  local args="" a content
  for a in "$@"; do args+="<string>$a</string>"; done
  content="$(cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array>$args</array>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string></dict>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>$hour</integer><key>Minute</key><integer>$minute</integer></dict>
  <key>LowPriorityIO</key><true/>
  <key>Nice</key><integer>10</integer>
  <key>StandardOutPath</key><string>$log</string>
  <key>StandardErrorPath</key><string>$log</string>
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
  # launchd jobs belong to the account, not to $HOME: with any other HOME (the
  # tests' throwaway one) loading would replace the real job with one that
  # points at a folder about to be deleted. Write the file, load nothing.
  if [[ "$HOME" != "$(real_home)" ]]; then
    note "$label: written, not loaded (HOME is not this account's home)"
    return 0
  fi
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
  if launchctl bootstrap "gui/$(id -u)" "$plist"; then
    note "$label: installed ($(printf '%02d:%02d' "$hour" "$minute") daily)"
  else
    FAILED+=("$label")
  fi
}
