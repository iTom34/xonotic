#!/bin/bash
# Smoke test of the image built by build.sh:
#   - the server answers the getinfo query (the one Gatus uses) within 60 s
#   - it reports the expected version, has loaded a map and our server.cfg,
#     and offers player ID crypto (key_0.d0pk present)
#   - docker stop stops it at once, with exit code 0
# Usage: ./test.sh IMAGE VERSION
set -euo pipefail
cd "$(dirname "$0")"

IMAGE="$1"
VERSION="$2"
NAME="xonotic-test-$$"
CONFIG=$(mktemp -d)
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true; rm -rf "$CONFIG"' EXIT

fail() { echo "FAIL: $*" >&2; docker logs "$NAME" 2>&1 | tail -30 >&2 || true; exit 1; }

printf 'sv_public 0\nhostname "ci-test"\n' > "$CONFIG/server.cfg"
chmod 755 "$CONFIG" && chmod 644 "$CONFIG/server.cfg"

img="$IMAGE:$VERSION"
echo "=== $img"
docker run -d --name "$NAME" -v "$CONFIG/server.cfg:/root/.xonotic/data/server.cfg:ro" "$img" >/dev/null
IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$NAME")

# getinfo answer: \key\value pairs, e.g. \gameversion\806\mapname\atelier\qcstatus\dm:0.8.6:...
python3 -I - "$IP" "$VERSION" <<'EOF' || fail "$img: bad or no getinfo answer"
import socket, sys, time
ip, version = sys.argv[1], sys.argv[2]
major, minor, patch = (int(x) for x in version.split("."))
deadline = time.time() + 60
while True:
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.settimeout(2)
        s.sendto(b"\xff\xff\xff\xffgetinfo ci\n", (ip, 26000))
        data = s.recv(4096)
        break
    except OSError:
        if time.time() > deadline:
            sys.exit("no answer to getinfo after 60 s")
        time.sleep(2)
text = data.decode("latin-1")
assert text.startswith("\xff\xff\xff\xffinfoResponse\n"), text[:60]
fields = text.split("\n", 1)[1].replace("\n", "").split("\\")[1:]
info = dict(zip(fields[0::2], fields[1::2]))
checks = {
    "gameversion": info.get("gameversion") == str(major * 10000 + minor * 100 + patch),
    "qcstatus version": f":{version}:" in info.get("qcstatus", ""),
    "map loaded": bool(info.get("mapname")),
    "server.cfg read": info.get("hostname") == "ci-test",
    # "1 @<master key fingerprint> <server key>@...": just "1" without key_0.d0pk
    "player ID crypto": "@" in info.get("d0_blind_id", ""),
}
print("    " + ", ".join(f"{k}={info.get(k)}" for k in ("gameversion", "mapname", "hostname")))
bad = [k for k, ok in checks.items() if not ok]
if bad:
    sys.exit("failed: " + ", ".join(bad))
EOF

start=$(date +%s)
docker stop -t 30 "$NAME" >/dev/null
[ $(( $(date +%s) - start )) -le 5 ] || fail "$img: docker stop took more than 5 s (signal ignored?)"
[ "$(docker inspect -f '{{.State.ExitCode}}' "$NAME")" = 0 ] || fail "$img: exit code not 0 on stop"
echo "    OK: version, map, config, crypto, clean stop"
