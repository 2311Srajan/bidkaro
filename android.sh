exec > out/run.txt 2>&1; set -x
A=http://localhost:3000/api
adb install -r app/build/app/outputs/flutter-apk/app-release.apk
# demo mode: clean status bar
adb shell settings put global sysui_demo_allowed 1
adb shell am broadcast -a com.android.systemui.demo -e command enter
adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1000
adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false
adb shell settings put secure show_ime_with_hard_keyboard 0
# warm start so the recording does not begin on a blank screen
adb shell am start -W -n com.srajan.bidkaro/.MainActivity; sleep 20
adb shell input tap 500 690; sleep 6; adb shell input keyevent 4; sleep 4
T=$(curl -s -X POST $A/login -H 'Content-Type: application/json' -d '{"email":"meera@example.com","password":"demo-pass-123"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
adb shell screenrecord --bit-rate 8000000 --time-limit 120 /sdcard/d.mp4 &
sleep 2; S=$(date +%s.%N); m(){ echo "$1 $(python3 -c "import time;print(round(time.time()-$S,2))")" >> out/marks.txt; }
shot(){ adb exec-out screencap -p > out/v$1.png; }
m list; sleep 4
adb shell input tap 500 690; m item; sleep 5; shot 1
curl -s -X POST $A/items/3/bids -H "Authorization: Bearer $T" -H 'Content-Type: application/json' -d '{"amount":4600}' >/dev/null; m rival; sleep 5; shot 2
adb shell input tap 888 803; m login; sleep 3
adb shell input tap 540 401; sleep 1; adb shell input text ravi@example.com; sleep 1
adb shell input tap 540 590; sleep 1; adb shell input text demo-pass-123; sleep 1; shot 3
adb shell input keyevent 66; m bid; sleep 6; shot 4
adb shell input tap 73 202; m back; sleep 2
adb shell input tap 940 202; m mybids; sleep 5; shot 5; m end; sleep 1
adb shell pkill -INT screenrecord; sleep 4; adb pull /sdcard/d.mp4 out/raw.mp4
