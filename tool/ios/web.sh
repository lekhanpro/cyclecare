#!/usr/bin/env bash
# Opens the web build in Safari on a simulator: does it start, and what could
# it keep? web.sh <simulator id> <build/web> <output folder>
set -euo pipefail
device=$1 web=$2 out=$3
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
out=$(cd "$out" && pwd)
cp "$here/web_probe.html" "$web/probe.html"
python3 - "$web" "$out" <<'P' &
import http.server, sys
web, out = sys.argv[1:]
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a): super().__init__(*a, directory=web)
    def do_POST(self):
        body = self.rfile.read(int(self.headers['Content-Length']))
        open(out + '/safari.json', 'wb').write(body)
        self.send_response(204); self.end_headers()
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', 8931), H).serve_forever()
P
server=$!
trap 'kill $server' EXIT
xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" -b > /dev/null
sleep 2
xcrun simctl openurl "$device" http://localhost:8931/probe.html
sleep 20
xcrun simctl io "$device" screenshot --mask=black "$out/probe.png"
xcrun simctl openurl "$device" http://localhost:8931/
sleep 45
xcrun simctl io "$device" screenshot --mask=black "$out/web-first-screen.png"
cat "$out/safari.json"
