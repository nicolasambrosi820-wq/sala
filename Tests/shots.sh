D=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
o=[(k,d) for k,v in json.load(sys.stdin)['devices'].items() if 'iOS-2' in k for d in v]
def pick(n):
    for k,d in reversed(o):
        if n in d['name']: return d['udid']
print(pick('iPhone 16e') or pick('iPhone 17') or pick('iPhone'), pick('iPad Air 11') or pick('iPad'))")
set -- $D; P=$1; T=$2; B=$(grep PRODUCT_BUNDLE_IDENTIFIER project.yml | awk '{print $2}' | head -1)
xcodebuild -project Sala.xcodeproj -scheme Sala -configuration Release -sdk iphonesimulator -destination "id=$P" -derivedDataPath /tmp/dd CODE_SIGNING_ALLOWED=NO build > /tmp/sim.log 2>&1 || { mkdir -p shots; grep error: /tmp/sim.log | sort -u | head -40 | tee shots/compila.txt; exit 1; }
APP=/tmp/dd/Build/Products/Release-iphonesimulator/Sala.app; mkdir -p shots
run() { d=$1; n=$2; shift 2
  xcrun simctl boot $d; xcrun simctl bootstatus $d -b > /dev/null; xcrun simctl install $d $APP
  xcrun simctl launch $d $B -demo -shot home; sleep 20
  for s in "$@"; do
    case $s in *sera) xcrun simctl ui $d appearance dark; sleep 6;; *) xcrun simctl ui $d appearance light;; esac
    xcrun simctl terminate $d $B 2>/dev/null; C=$(xcrun simctl get_app_container $d $B data); rm -f "$C/Documents/pronta.txt"; xcrun simctl launch $d $B -demo -shot $(echo $s | tr + " ") -lingua ${LINGUA:-it}; sleep ${ATTESA:-18}
    # Le stanze da visitare si montano un pezzo per volta: si aspetta che l'app dica che ci sono tutti.
    case $s in visita*|museo_*|difetto_*) k=0; until grep -q visita "$C/Documents/pronta.txt" 2>/dev/null || [ $k -gt 80 ]; do sleep 2; k=$((k+2)); done; [ $k -gt 80 ] && echo "$n $s: non finita" >> shots/errori.txt; sleep 14;; esac
    xcrun simctl io $d screenshot --type=jpeg shots/$n-$(echo $s | tr ' /.+' ____ | cut -c1-30).jpg
    xcrun simctl spawn $d launchctl list | grep -q "$B" || echo "$n $s: app chiusa" >> shots/errori.txt
  done
  find ~/Library/Logs/DiagnosticReports -name 'Sala*.ips' -exec cp {} shots/ \; 2>/dev/null; xcrun simctl shutdown $d; }
# PARTE divide il lavoro tra piu' Mac (a, b, c, d); senza, fa tutto.
fa() { [ -z "$PARTE" ] || [ "$PARTE" = "$1" ]; }
# Per i video: ogni stanza in 3D su file.
stanze() { d=$P; xcrun simctl boot $d; xcrun simctl bootstatus $d -b > /dev/null; xcrun simctl install $d $APP; xcrun simctl ui $d appearance light
  for s in "$@"; do xcrun simctl terminate $d $B 2>/dev/null; C=$(xcrun simctl get_app_container $d $B data); rm -rf "$C/Documents/pronta.txt" "$C/Documents/stanza"; xcrun simctl launch $d $B -demo -shot $s -esporta si -lingua it
    k=0; until [ -f "$C/Documents/stanza/fatto.txt" ] || [ $k -gt 170 ]; do sleep 2; k=$((k+2)); done
    if [ -f "$C/Documents/stanza/fatto.txt" ]; then tar -C "$C/Documents/stanza" -czf shots/$s.tgz .; else echo "$s: non esportata" >> shots/errori.txt; fi; done; }
if fa a; then run $P iphone sala; stanze famosa_angeles famosa_lago famosa_londra famosa_cameretta visita_normata visita_essenziale; fi
if fa b; then run $P iphone salasera; stanze visita_settanta visita_valvole visita_cinema visita_jazz visita_loft visita_mansarda; fi
if fa c; then run $P iphone salagiu; stanze museo_a50 museo_a60 museo_a70 museo_a80 museo_a90 museo_a00; fi
if fa d; then LINGUA=en run $P iphone_en sala; run $P iphone divano; stanze museo_a10 museo_oggi visita_monolocale visita_negozio visita_anecoica visita_riverberante; fi
