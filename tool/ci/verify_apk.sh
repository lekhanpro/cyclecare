#!/usr/bin/env bash
# Verifies a built CycleCare release APK (and optionally the AAB).
#   tool/ci/verify_apk.sh [apk] [aab]
# Fails when the merged manifest or the package carries advertising/analytics,
# when permissions leave the allowlist, when native libraries are not 16 KB
# aligned, or when the APK outgrows its size budget.
# Env: MAX_APK_MB (default 80), EXTRA_PERMISSIONS (space separated).
set -euo pipefail

APK="${1:-build/app/outputs/flutter-apk/app-release.apk}"
AAB="${2:-}"
MAX_APK_MB="${MAX_APK_MB:-80}"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
fail=0
bad() { echo "FAIL: $*"; fail=1; }
ok() { echo "ok:   $*"; }

[ -f "$APK" ] || { echo "FAIL: $APK not found"; exit 1; }
BT=$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1 || true)
AAPT2="$BT/aapt2"; ZIPALIGN="$BT/zipalign"
[ -x "$AAPT2" ] && [ -x "$ZIPALIGN" ] || { echo "FAIL: Android build-tools not found under '$SDK'"; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
"$AAPT2" dump xmltree --file AndroidManifest.xml "$APK" > "$TMP/manifest.txt"

# 1. Nothing advertising, analytics or Firebase in the merged manifest.
if grep -qiE 'AD_ID|com\.google\.android\.gms\.measurement|firebase|com\.google\.android\.gms\.ads|play\.google\.com/store' "$TMP/manifest.txt"; then
  grep -iE 'AD_ID|measurement|firebase|gms\.ads' "$TMP/manifest.txt" | head -5
  bad "manifest references AD_ID, gms.measurement, gms.ads or Firebase"
else ok "manifest has no AD_ID, gms.measurement, gms.ads or Firebase"; fi

# 2. Nothing of the same kind shipped inside the package.
LIST=$(unzip -Z1 "$APK")
if echo "$LIST" | grep -qiE 'firebase|measurement|play-services|google_app_id'; then
  echo "$LIST" | grep -iE 'firebase|measurement|play-services|google_app_id' | head -5
  bad "package contains Firebase or measurement files"
else ok "package has no Firebase or measurement files"; fi
mkdir -p "$TMP/dex"
for d in $(echo "$LIST" | grep -E '^classes[0-9]*\.dex$'); do
  unzip -p "$APK" "$d" > "$TMP/dex/$d"
done
if grep -aqE 'com/google/firebase|com/google/android/gms/measurement|com/google/android/gms/ads' "$TMP"/dex/*.dex; then
  bad "dex contains Firebase, measurement or ads classes"
else ok "dex has no Firebase, measurement or ads classes"; fi

# 3. Permission allowlist.
# Health Connect, asked for one at a time. Each needs its reason in
# docs/play-store/health-connect.md.
HEALTH=""
for h in READ_MENSTRUATION READ_BASAL_BODY_TEMPERATURE READ_CERVICAL_MUCUS READ_OVULATION_TEST \
  READ_SEXUAL_ACTIVITY READ_SLEEP READ_STEPS READ_EXERCISE READ_HYDRATION READ_WEIGHT \
  READ_BODY_TEMPERATURE WRITE_MENSTRUATION WRITE_BASAL_BODY_TEMPERATURE WRITE_HYDRATION; do
  HEALTH="$HEALTH health.$h"
done
ALLOWED="ACCESS_NETWORK_STATE INTERNET POST_NOTIFICATIONS RECEIVE_BOOT_COMPLETED SCHEDULE_EXACT_ALARM USE_BIOMETRIC USE_FINGERPRINT VIBRATE WAKE_LOCK FOREGROUND_SERVICE FOREGROUND_SERVICE_MEDIA_PLAYBACK $HEALTH ${EXTRA_PERMISSIONS:-}"
PERMS=$(grep -oE 'name\(0x01010003\)="[^"]+"' "$TMP/manifest.txt" | grep -oE '"android\.permission\.[A-Za-z_.]+"|"[a-z.]+\.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"' | tr -d '"' | sort -u)
echo "permissions:"; echo "$PERMS" | sed 's/^/  /'
for p in $PERMS; do
  s=${p#android.permission.}
  case " $ALLOWED " in *" $s "*) ;; *) case "$p" in *DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION) ;; *) bad "unexpected permission $p";; esac;; esac
done

# 4. 16 KB page size: zip alignment and ELF segment alignment of 64-bit libs.
if "$ZIPALIGN" -c -P 16 -v 4 "$APK" > "$TMP/zip.txt" 2>&1; then ok "zipalign -P 16 passes"
else grep -v OK "$TMP/zip.txt" | head; bad "stored native libraries are not 16 KB zip-aligned"; fi
for so in $(echo "$LIST" | grep -E '^lib/.*\.so$'); do
  unzip -p "$APK" "$so" > "$TMP/lib.so"
  al=$(readelf -lW "$TMP/lib.so" | awk '/LOAD/{print $NF}' | sort -u | head -1)
  if [ $((al)) -lt 16384 ]; then bad "$so LOAD alignment $al < 0x4000"; fi
done
ok "ELF LOAD segments checked for $(echo "$LIST" | grep -cE '^lib/.*\.so$') libraries"

# 5. Size by component and budget.
bytes=$(stat -c %s "$APK"); mb=$((bytes / 1048576))
echo "apk size: $bytes bytes (${mb} MB), budget ${MAX_APK_MB} MB"
unzip -v "$APK" | awk 'NR>3 && NF>=8 {n=$8;c=$3;k="other";
  if(n~/^lib\//){split(n,p,"/");k="lib "p[2]} else if(n~/\.(png|webp|jpg)$/)k="images";
  else if(n~/\.(mp4|webm)$/)k="video"; else if(n~/\.frag$/)k="shaders";
  else if(n~/\.dex$/)k="dex"; else if(n~/\.(ttf|otf)$/)k="fonts";
  else if(n~/resources.arsc|^res\//)k="resources"; s[k]+=c}
  END{for(k in s)printf "  %-18s %7.2f MB\n",k,s[k]/1048576}' | sort -k3 -rn
[ "$mb" -le "$MAX_APK_MB" ] && ok "within size budget" || bad "apk is larger than ${MAX_APK_MB} MB"

# 6. Signing is reported, not enforced (CI builds are debug-signed).
cert=$("$BT/apksigner" verify --print-certs "$APK" 2>/dev/null | grep -m1 'certificate DN' || true)
echo "signer: ${cert:-unknown}"

# 7. App bundle manifest (protobuf; strings are stored as plain text).
if [ -n "$AAB" ]; then
  [ -f "$AAB" ] || { bad "$AAB not found"; }
  if [ -f "$AAB" ]; then
    unzip -p "$AAB" base/manifest/AndroidManifest.xml > "$TMP/aab-manifest.pb"
    if grep -aqiE 'AD_ID|gms\.measurement|firebase' "$TMP/aab-manifest.pb"; then bad "AAB manifest references AD_ID, measurement or Firebase"
    else ok "AAB manifest clean"; fi
  fi
fi

[ "$fail" -eq 0 ] && echo "verify_apk: PASS" || { echo "verify_apk: FAIL"; exit 1; }
