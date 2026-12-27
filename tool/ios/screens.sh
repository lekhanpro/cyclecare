#!/usr/bin/env bash
# Runs tool/ios/screens.dart on a simulator and takes the pictures.
#   screens.sh <simulator id> <Runner.app> <seed.json> <output folder> [light|dark]
set -euo pipefail
device=$1 app=$2 seed=$3 out=$4 look=${5:-light}
id=com.lekhanpro.cyclecare
mkdir -p "$out"
out=$(cd "$out" && pwd)

xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" -b > /dev/null
xcrun simctl ui "$device" appearance "$look"
xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 || true

fresh() {
  xcrun simctl uninstall "$device" "$id" || true
  xcrun simctl install "$device" "$app"
  talk="$(xcrun simctl get_app_container "$device" "$id" data)/Library/Caches/shots"
  mkdir -p "$talk"
  cp "$seed" "$talk/seed.json"
}

start() {
  echo "$1" > "$talk/step"
  xcrun simctl launch --terminate-running-process \
    --stdout="$out/log-$1.txt" --stderr="$out/err-$1.txt" "$device" "$id"
}

# Pictures whatever the app asks for, until the step has finished.
follow() {
  local end=$((SECONDS + 300)) ready name
  while [ ! -e "$talk/$1.finished" ]; do
    for ready in "$talk"/*.ready; do
      [ -e "$ready" ] || continue
      name=$(basename "$ready" .ready)
      xcrun simctl io "$device" screenshot --mask=black "$out/$name.png"
      rm "$ready"
      touch "$talk/$name.done"
      echo "picture $name"
    done
    if [ "$(xcrun simctl spawn "$device" launchctl list | grep -c "$id" || true)" = 0 ]; then
      echo "::error::The app is no longer running in step $1"
      return 1
    fi
    if [ $SECONDS -gt $end ]; then
      echo "::error::Step $1 took too long"
      xcrun simctl io "$device" screenshot "$out/stuck-$1.png" || true
      return 1
    fi
    sleep 0.3
  done
  cp "$talk"/report-*.json "$out/" 2>/dev/null || true
}

fresh
start first
follow first

# A new install. The Keychain item of the first one is still there.
xcrun simctl terminate "$device" "$id" || true
fresh
start seed
follow seed
xcrun simctl terminate "$device" "$id" || true
start walk
follow walk
xcrun simctl terminate "$device" "$id" || true

# What is really on the disk.
data=$(xcrun simctl get_app_container "$device" "$id" data)
support="$data/Library/Application Support"
{
  echo "Files in the store: $(find "$support/cc_store" -type f | wc -l)"
  echo "Sealed (CCS1): $(find "$support/cc_store" -type f -exec sh -c 'head -c 4 "$1" | grep -q CCS1 && echo x' _ {} \; | wc -l)"
  echo "Files naming a record in plain text:"
  rm -rf "$talk"
  grep -rlE 'Ava|Bloating|cyclecare.periods' "$data/Library" "$data/Documents" 2>/dev/null || echo none
  echo "Kept out of backups:"
  xattr -l "$support" || true
} | tee "$out/disk.txt"
