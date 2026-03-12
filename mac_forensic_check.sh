#!/bin/zsh
set -u

BASE_DIR="$HOME/mac-sentinel-audit"
OUT_DIR="$BASE_DIR/audit-output"
TS="$(date +%Y%m%d_%H%M%S)"
REPORT="$OUT_DIR/mac_forensic_report_$TS.txt"

mkdir -p "$OUT_DIR"

exec > >(tee -a "$REPORT") 2>&1

section() {
  echo
  echo "============================================================"
  echo "$1"
  echo "============================================================"
}

run_cmd() {
  local label="$1"
  shift
  echo
  echo "--- $label ---"
  "$@" 2>&1 || echo "[warn] command failed: $*"
}

run_shell() {
  local label="$1"
  local cmd="$2"
  echo
  echo "--- $label ---"
  /bin/zsh -lc "$cmd" 2>&1 || echo "[warn] shell command failed"
}

echo "macOS Forensic Check"
echo "Timestamp: $(date)"
echo "Report: $REPORT"

section "SYSTEM OVERVIEW"
run_cmd "Hostname" hostname
run_cmd "whoami" whoami
run_cmd "sw_vers" sw_vers
run_cmd "uname -a" uname -a
run_cmd "uptime" uptime
run_cmd "diskutil apfs list (summary)" diskutil apfs list

section "SECURITY CONTROLS"
run_cmd "FileVault status" fdesetup status
run_cmd "Firewall global state" /usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
run_cmd "Firewall stealth mode" /usr/libexec/ApplicationFirewall/socketfilterfw --getstealthmode
run_cmd "Firewall app list" /usr/libexec/ApplicationFirewall/socketfilterfw --listapps
run_cmd "SIP status" csrutil status
run_cmd "Gatekeeper status" spctl --status

section "NETWORK STATE"
run_cmd "Active interfaces" ifconfig
run_cmd "Routing table" netstat -rn
run_cmd "Listening sockets" lsof -nP -iTCP -sTCP:LISTEN
run_cmd "Established network connections" lsof -nP -i
run_cmd "Resolver state" scutil --dns
run_cmd "Proxy state" scutil --proxy
run_cmd "Wi-Fi hardware ports" networksetup -listallhardwareports
run_shell "Known Wi-Fi services" "networksetup -listallnetworkservices"

section "RUNNING PROCESSES"
run_cmd "Top process snapshot" ps aux
run_cmd "launchctl print gui/\$(id -u) (user agents)" launchctl print "gui/$(id -u)"
run_cmd "launchctl print system (system services)" launchctl print system

section "PERSISTENCE - USER SPACE"
run_shell "User LaunchAgents listing" "ls -la \"$HOME/Library/LaunchAgents\""
run_shell "User LaunchAgents contents" "for f in \"$HOME\"/Library/LaunchAgents/*.plist(N); do echo; echo \"### \$f\"; plutil -p \"\$f\" 2>/dev/null || cat \"\$f\"; done"
run_shell "Login Items via AppleScript" "osascript -e 'tell application \"System Events\" to get the name of every login item'"

section "PERSISTENCE - SYSTEM SPACE"
run_shell "System LaunchAgents listing" "ls -la /Library/LaunchAgents"
run_shell "System LaunchDaemons listing" "ls -la /Library/LaunchDaemons"
run_shell "System LaunchAgents contents" "for f in /Library/LaunchAgents/*.plist(N); do echo; echo \"### \$f\"; plutil -p \"\$f\" 2>/dev/null || cat \"\$f\"; done"
run_shell "System LaunchDaemons contents" "for f in /Library/LaunchDaemons/*.plist(N); do echo; echo \"### \$f\"; plutil -p \"\$f\" 2>/dev/null || cat \"\$f\"; done"

section "PROFILES AND MANAGEMENT"
run_cmd "Installed configuration profiles" profiles list
run_shell "MDM / enrollment hints" "system_profiler SPConfigurationProfileDataType"

section "SHELL STARTUP FILES"
run_shell "~/.zshrc" "test -f \"$HOME/.zshrc\" && { echo '### ~/.zshrc'; sed -n '1,240p' \"$HOME/.zshrc\"; } || echo 'No ~/.zshrc'"
run_shell "~/.zprofile" "test -f \"$HOME/.zprofile\" && { echo '### ~/.zprofile'; sed -n '1,240p' \"$HOME/.zprofile\"; } || echo 'No ~/.zprofile'"
run_shell "~/.bash_profile" "test -f \"$HOME/.bash_profile\" && { echo '### ~/.bash_profile'; sed -n '1,240p' \"$HOME/.bash_profile\"; } || echo 'No ~/.bash_profile'"
run_shell "~/.bashrc" "test -f \"$HOME/.bashrc\" && { echo '### ~/.bashrc'; sed -n '1,240p' \"$HOME/.bashrc\"; } || echo 'No ~/.bashrc'"

section "CRON / AT / PERIODIC"
run_shell "User crontab" "crontab -l"
run_shell "Periodic directories" "ls -la /etc/periodic 2>/dev/null; ls -la /usr/lib/cron 2>/dev/null; ls -la /private/var/at 2>/dev/null"

section "USERS AND AUTH SURFACE"
run_cmd "Local users" dscl . list /Users
run_cmd "Admin group members" dscl . -read /Groups/admin GroupMembership
run_cmd "Current identity" id
run_cmd "SSH folder listing" ls -la "$HOME/.ssh"

section "APPLICATIONS AND RECENT INSTALLS"
run_shell "Applications folder (top level)" "ls -la /Applications | sed -n '1,240p'"
run_shell "Recent receipts" "pkgutil --pkgs | tail -200"
run_shell "Recent app bundles by mtime" "find /Applications -maxdepth 2 -name '*.app' -type d -print0 2>/dev/null | xargs -0 stat -f '%Sm %N' -t '%Y-%m-%d %H:%M:%S' 2>/dev/null | sort | tail -100"

section "EXTENSIONS AND LOW-LEVEL COMPONENTS"
run_cmd "System extensions" systemextensionsctl list
run_shell "Kernel extensions (legacy)" "kextstat 2>/dev/null || echo 'kextstat unavailable or restricted on this macOS version'"

section "SUSPICIOUS WRITABLE PATH TRIAGE"
run_shell "Tmp directories" "ls -la /tmp; ls -la /private/tmp; ls -la /var/tmp"
run_shell "User Library Application Support" "ls -la \"$HOME/Library/Application Support\" | sed -n '1,240p'"
run_shell "Hidden files in home" "find \"$HOME\" -maxdepth 1 -name '.*' -print | sort"

section "BROWSER-ADJACENT SURFACE"
run_shell "Chrome helper artifacts" "find \"$HOME/Library\" -maxdepth 4 \\( -iname '*chrome*' -o -iname '*google*' \\) 2>/dev/null | sed -n '1,240p'"
run_shell "Safari extensions path" "find \"$HOME/Library\" -maxdepth 4 -iname '*safari*' 2>/dev/null | sed -n '1,240p'"

section "SUMMARY HINTS"
echo "Review these sections first if you want fast triage:"
echo "1. PERSISTENCE - USER SPACE"
echo "2. PERSISTENCE - SYSTEM SPACE"
echo "3. SHELL STARTUP FILES"
echo "4. NETWORK STATE"
echo "5. EXTENSIONS AND LOW-LEVEL COMPONENTS"
echo "6. APPLICATIONS AND RECENT INSTALLS"

echo
echo "Done."
echo "Saved report to: $REPORT"
