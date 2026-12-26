exec > out/run.txt 2>&1; set -x
adb install -r app/build/app/outputs/flutter-apk/app-release.apk
adb shell wm size; adb shell am start -W -n com.srajan.bidkaro/.MainActivity
sleep 15; adb exec-out screencap -p > out/a1.png
adb shell input tap 500 900; sleep 5; adb exec-out screencap -p > out/a2.png
adb logcat -d | grep -E "flutter|AndroidRuntime" | tail -20
