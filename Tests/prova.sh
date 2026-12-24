D=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
o=[(k,d) for k,v in json.load(sys.stdin)['devices'].items() if 'iOS-2' in k for d in v]
def pick(n):
    for k,d in reversed(o):
        if n in d['name']: return d['udid']
print(pick('iPhone 16e') or pick('iPhone 17') or pick('iPhone'), pick('iPad Air 11') or pick('iPad'))")
set -- $D; P=$1; T=$2; B=$(grep PRODUCT_BUNDLE_IDENTIFIER project.yml | awk '{print $2}'); mkdir -p shots
( cd shots; git init -q -b foto )
manda() { ( cd shots; git add -A; git -c user.name=Sala -c user.email=sala@users.noreply.github.com commit --allow-empty -qm "Prova $GITHUB_RUN_ID $1"; git push -qf "https://x-access-token:$GH_TOKEN@github.com/$GITHUB_REPOSITORY.git" foto:provafoto-$PARTE ); }
mio() { python3 -c "import sys; w=sys.argv[2:]; print(' '.join(w['abc'.index(sys.argv[1])::3]))" $PARTE "$@"; }
xcrun simctl boot $P & 
xcodebuild -project Sala.xcodeproj -scheme Sala -configuration Release -sdk iphonesimulator -destination "id=$P" -derivedDataPath /tmp/dd CODE_SIGNING_ALLOWED=NO build > /tmp/sim.log 2>&1 || { grep error: /tmp/sim.log | sort -u | head -40 > shots/errori-build.txt; manda fine; exit 1; }
APP=/tmp/dd/Build/Products/Release-iphonesimulator/Sala.app
run() { d=$1; n=$2; shift 2
  xcrun simctl boot $d 2>/dev/null; xcrun simctl bootstatus $d -b > /dev/null; xcrun simctl install $d $APP
  xcrun simctl launch $d $B -demo -shot home; sleep 25
  for s in "$@"; do
    xcrun simctl terminate $d $B 2>/dev/null; case $s in d_*) xcrun simctl ui $d appearance dark;; *) xcrun simctl ui $d appearance light;; esac; xcrun simctl launch $d $B -demo -shot ${s#d_}; sleep 24
    xcrun simctl io $d screenshot --type=jpeg shots/$n-$s.jpg
    xcrun simctl spawn $d launchctl list | grep -q "$B" || echo "$n $s: app chiusa" >> shots/errori.txt
    [ -f shots/campione-$n.txt ] || sample Sala 2 -file shots/campione-$n.txt > /dev/null 2>&1
    manda parte
  done
  find ~/Library/Logs/DiagnosticReports -name 'Sala*.ips' -exec cp {} shots/ \; 2>/dev/null; }
L=$(mio $(cat Tests/iphone.txt)); [ -n "$L" ] && run $P iphone $L
xcrun simctl shutdown $P
L=$(mio $(cat Tests/ipad.txt)); [ -n "$L" ] && run $T ipad $L
manda fine
