#!/usr/bin/env bash
# The web store in the real Safari on an iPhone simulator (macOS only).
#   safari_check.sh <simulator id> <build/web-probe> <output folder>
set -euo pipefail
device=$1 web=$2 out=$3
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"; out=$(cd "$out" && pwd)
cp "$here/safari_self.js" "$web/self.js"
sed 's#</body>#<script src="self.js"></script></body>#' "$web/index.html" > "$web/self.html"
grep -q self.js "$web/self.html"
python3 - "$web" "$out" <<'P' &
import http.server, sys
web, out = sys.argv[1:]
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a): super().__init__(*a, directory=web)
    def translate_path(self, path): return super().translate_path(path.removeprefix('/app'))
    def do_POST(self):
        open(out + '/safari-store.json', 'wb').write(self.rfile.read(int(self.headers['Content-Length'])))
        self.send_response(204); self.end_headers()
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('127.0.0.1', 8932), H).serve_forever()
P
server=$!
trap 'kill $server' EXIT
xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" -b > /dev/null
# A simulator that has just started may need a few tries.
for _ in 1 2 3 4 5 6; do
  sleep 10
  xcrun simctl openurl "$device" http://localhost:8932/app/self.html && break
done
for _ in $(seq 120); do sleep 5; [ -s "$out/safari-store.json" ] && break; done
xcrun simctl io "$device" screenshot --mask=black "$out/safari-store.png"
cat "$out/safari-store.json"
grep -q '"done":true' "$out/safari-store.json"
