#!/bin/bash
# diag.sh <new app> <1.0.9 app>
B=HHCQ35BDZY; NEW=$1; OLD=$2
shot() { xcrun simctl io booted screenshot /tmp/s.png >/dev/null 2>&1; sips -Z 620 -s format jpeg -s formatOptions 45 /tmp/s.png --out /tmp/s.jpg >/dev/null 2>&1; n=0; base64 -i /tmp/s.jpg | tr -d '\n' | fold -w 4000 | while read -r l || [ -n "$l" ]; do echo "SHOT $1 $n $l"; n=$((n+1)); done; }
phase() { c="$(xcrun simctl get_app_container booted $B data)"; f="$c/Library/Preferences/$1.plist"; v="$(plutil -extract 'oldPrivateStars\.v1' raw -o - "$f" 2>/dev/null | base64 -d 2>/dev/null)"; echo "AUDIT   phase[$2] $1 = ${v:-none}"; }
go() { xcrun simctl launch --terminate-running-process --stdout=/tmp/o.txt --stderr=/tmp/e.txt booted $B "$@" >/dev/null; }
logs() { grep -h -o "DIAG.*" /tmp/e.txt /tmp/o.txt | awk '$0!=p{print "AUDIT   log "$0} {p=$0}' | head -20; }
A="-parkio-uitests -parkio-stub-ratings -parkio-suppress-location"
fresh() { xcrun simctl uninstall booted $B; xcrun simctl install booted "$1"; xcrun simctl privacy booted grant location $B; }
fresh "$NEW"
echo "AUDIT A first launch after install, d1"; go $A -parkio-old-stars d1; for t in 3 6 10 20; do sleep $((t==3?3:t==6?3:t==10?4:10)); shot A_$t; phase d1 $t; done; logs
echo "AUDIT B relaunch, same name d1"; go $A -parkio-old-stars d1; sleep 10; shot B_10; phase d1 10; logs
echo "AUDIT C relaunch, new name d2"; go $A -parkio-old-stars d2; sleep 4; shot C_4; sleep 6; shot C_10; phase d2 10; logs
echo "AUDIT D relaunch, dark largest d3"; go $A -parkio-old-stars d3 -com.disneytracker.appearanceMode dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL; sleep 10; shot D_10; phase d3 10; logs
echo "AUDIT E quit after 1 s, then open again d4"; go $A -parkio-old-stars d4; sleep 1; xcrun simctl terminate booted $B; phase d4 quit; go $A -parkio-old-stars d4; sleep 10; shot E_10; phase d4 10; logs
echo "AUDIT F leaves for Safari at 1 s d5"; go $A -parkio-old-stars d5; sleep 1; xcrun simctl launch booted com.apple.mobilesafari >/dev/null; sleep 12; shot F_away; phase d5 away; logs; xcrun simctl launch booted $B >/dev/null; sleep 6; shot F_back; phase d5 back; logs
for i in 1 2 3 4 5 6 7 8; do go $A -parkio-old-stars r$i; sleep 7; shot G_$i; phase r$i 7; done
echo "AUDIT H update from 1.0.9 with a private star, no test arguments"
fresh "$OLD"; c="$(xcrun simctl get_app_container booted $B data)"; mkdir -p "$c/Library/Preferences"
j='{"EPCOT|World Showcase|Akershus Royal Banquet Hall":{"attractionID":"EPCOT|World Showcase|Akershus Royal Banquet Hall","rating":4,"isFavorite":false,"notes":"secret note","dateRated":0}}'
plutil -create binary1 "$c/Library/Preferences/$B.plist"; plutil -insert parkio_diningRatings_v1 -data "$(printf %s "$j" | base64 | tr -d '\n')" "$c/Library/Preferences/$B.plist"
xcrun simctl launch booted $B >/dev/null; sleep 12; shot H_109; xcrun simctl terminate booted $B
xcrun simctl install booted "$NEW"; go; sleep 5; shot H_5; sleep 7; shot H_12; phase $B 12; logs
go; sleep 10; shot H_again; phase $B again; logs
echo "TEST EXECUTE SUCCEEDED"
