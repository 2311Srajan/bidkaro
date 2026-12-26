O=$GITHUB_WORKSPACE/out; shot(){ adb exec-out screencap -p > $O/a$1.png; }
adb install -r app/build/app/outputs/flutter-apk/app-release.apk
adb shell wm size
adb shell am start -W -n com.srajan.bidkaro/.MainActivity; sleep 12; shot 1
adb shell uiautomator dump /sdcard/u.xml >/dev/null; adb shell cat /sdcard/u.xml > $O/ui.xml
adb logcat -d | grep -iE "flutter|bidkaro" | tail -30 > $O/logcat.txt
