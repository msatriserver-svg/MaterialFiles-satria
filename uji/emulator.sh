#!/bin/bash
# Menyalakan emulator lalu menjalankan uji.sh. Pakai: uji/emulator.sh "system-images;android-37.0;google_apis;x86_64"
set -euo pipefail
CITRA=$1
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"
# Di runner GitHub avdmanager dan emulator mencari AVD di folder yang berbeda, jadi ditetapkan
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p hasil "$ANDROID_AVD_HOME"

(yes 2>/dev/null || true) | sdkmanager --install emulator platform-tools "$CITRA" > hasil/sdkmanager.log 2>&1 || { tail -30 hasil/sdkmanager.log; exit 1; }
echo no | avdmanager create avd --force -n uji -k "$CITRA" -d pixel_6 > hasil/avd.log 2>&1 || { cat hasil/avd.log; exit 1; }

emulator -avd uji -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect \
  -memory 4096 -cores 4 > hasil/emulator.log 2>&1 &
EMU=$!
trap 'adb emu kill >/dev/null 2>&1 || true; kill $EMU 2>/dev/null || true' EXIT

for i in $(seq 1 150); do
  kill -0 $EMU 2>/dev/null || { echo "Emulator mati:"; tail -30 hasil/emulator.log; exit 1; }
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
  sleep 2
done
[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] || { echo "Emulator tidak selesai menyala"; tail -30 hasil/emulator.log; exit 1; }
echo "Emulator menyala setelah ${SECONDS} detik"
sleep 5
bash uji/uji.sh
