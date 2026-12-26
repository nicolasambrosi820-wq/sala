D=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
o=[(k,d) for k,v in json.load(sys.stdin)['devices'].items() if 'iOS-2' in k for d in v]
def pick(n):
    for k,d in reversed(o):
        if n in d['name']: return d['udid']
print(pick('iPhone 16e') or pick('iPhone 17') or pick('iPhone'), pick('iPad Air 11') or pick('iPad'))")
W=$1; set -- $D; P=$1; T=$2; B=$(grep PRODUCT_BUNDLE_IDENTIFIER project.yml | awk '{print $2}' | head -1)
xcodebuild -project Sala.xcodeproj -scheme Sala -configuration Release -sdk iphonesimulator -destination "id=$P" -derivedDataPath /tmp/dd CODE_SIGNING_ALLOWED=NO build > /tmp/sim.log 2>&1 || { grep error: /tmp/sim.log | head; exit 1; }
APP=/tmp/dd/Build/Products/Release-iphonesimulator/Sala.app; mkdir -p shots
run() { d=$1; n=$2; shift 2
  xcrun simctl boot $d; xcrun simctl bootstatus $d -b > /dev/null; xcrun simctl install $d $APP
  xcrun simctl launch $d $B -demo -shot home; sleep 20
  for s in "$@"; do
    case $s in *sera) xcrun simctl ui $d appearance dark; sleep 6;; *) xcrun simctl ui $d appearance light;; esac
    xcrun simctl terminate $d $B 2>/dev/null; xcrun simctl launch $d $B -demo -shot $s; sleep 28
    xcrun simctl io $d screenshot --type=jpeg shots/$n-$(echo $s | tr ' /.' ___ | cut -c1-24).jpg
    xcrun simctl spawn $d launchctl list | grep -q "$B" || echo "$n $s: app chiusa" >> shots/errori.txt
  done
  find ~/Library/Logs/DiagnosticReports -name 'Sala*.ips' -exec cp {} shots/ \; 2>/dev/null; xcrun simctl shutdown $d; }
if [ "$1" = x ]; then :; fi
case $W in
A) run $P iphone home "home sera" stanza select build aria onda nota;;
B) run $P iphone room impostazioni gestisci pick measure improve mossa voto welcome;;
C) run $P iphone alti rimbalzi labirinto siediti trappole ask0 plan listen tools;;
*) run $T ipad home "home sera" room select aria nota;; esac
