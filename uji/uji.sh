#!/bin/bash
# Uji nyala: aplikasi terbuka, daftar tampil, dan tetap baik selama sebuah berkas berubah terus (seperti sedang diunggah).
set -uo pipefail
P=com.satriaweb.files; gagal=0
cek() { if [ "$1" = 0 ]; then echo "OK    $2"; else echo "SALAH $2"; gagal=1; fi | tee -a hasil/ringkasan.txt; [ "$1" = 0 ] || gagal=1; }
layar() { adb shell uiautomator dump /data/local/tmp/l.xml >/dev/null 2>&1; adb shell cat /data/local/tmp/l.xml; }
adb install -r apk-uji/files.apk; cek $? "terpasang"
adb shell appops set $P MANAGE_EXTERNAL_STORAGE allow; adb shell pm grant $P android.permission.POST_NOTIFICATIONS 2>/dev/null
adb shell 'mkdir -p /sdcard/Download; echo a > /sdcard/uji-unggah.bin'; adb logcat -c
adb shell am start -W -n $P/me.zhanghai.android.files.filelist.FileListActivity; sleep 8
PID=$(adb shell pidof $P | tr -d '\r'); [ -n "$PID" ]; cek $? "aplikasi hidup"
layar > hasil/awal.xml; grep -qE 'text="[0-9]+ folders, 1 file"' hasil/awal.xml; cek $? "daftar tampil"
adb shell 'i=0; while [ $i -lt 150 ]; do echo tambah >> /sdcard/uji-unggah.bin; echo x > /sdcard/uji-$((i % 5)).txt; i=$((i+1)); sleep 0.1; done'
sleep 4; adb exec-out screencap -p > hasil/akhir.png; layar > hasil/akhir.xml
[ "$(adb shell pidof $P | tr -d '\r')" = "$PID" ]; cek $? "tidak tertutup selama berkas berubah"
grep -qE 'text="[0-9]+ folders, 6 files"' hasil/akhir.xml; cek $? "berkas baru ikut tampil"
! grep -qE 'text="(Error|Loading…)"' hasil/akhir.xml; cek $? "tidak berhenti di Error atau Loading"
adb logcat -d > hasil/logcat.txt; ! grep -q "FATAL EXCEPTION" hasil/logcat.txt; cek $? "tidak ada crash"
exit $gagal
