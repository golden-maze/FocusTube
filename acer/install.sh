#!/usr/bin/env bash
# Installs the FocusTube summary server for the current user. Safe to run again to update it.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
dir="$HOME/.local/share/focustube"
unit="$HOME/.config/systemd/user/focustube.service"

for tool in python3 yt-dlp claude tailscale; do
  command -v "$tool" >/dev/null || { echo "Missing: $tool" >&2; exit 1; }
done

mkdir -p "$dir" "$(dirname "$unit")"
install -m 700 "$src/focustube_server.py" "$dir/focustube_server.py"
cat > "$unit" <<UNIT
[Unit]
Description=FocusTube summary server
After=network-online.target

[Service]
Environment="PATH=$PATH"
ExecStart=$(command -v python3) "$dir/focustube_server.py"
Restart=always
RestartSec=10
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=default.target
UNIT
systemctl --user daemon-reload
systemctl --user enable focustube
systemctl --user restart focustube
loginctl enable-linger "$USER" || echo "Could not enable linger: run 'sudo loginctl enable-linger $USER'" >&2

# Private to the tailnet. Never use 'tailscale funnel' here: that would make it public.
serve=(tailscale serve --bg --https=8443 http://127.0.0.1:8787)
"${serve[@]}" || sudo "${serve[@]}"

name="$(tailscale status --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["Self"]["DNSName"].rstrip("."))')"
echo
echo "FocusTube connection code (treat it like a password):"
echo "https://$name:8443#$(python3 "$dir/focustube_server.py" token)"
