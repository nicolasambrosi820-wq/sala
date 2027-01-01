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
# Le stanze senza comandi (vetrina) diventano anche le copertine.
# Le schermate di oggi, su iPhone e iPad, chiare e scure. Una parte in piu' per Mac: finiscono prima.
if fa e; then run $P iphone sala salagiu salamigliora salamigliora+miglioragiu salacassa salasub salaampli cambia scopri scoprigiu; fi
if fa f; then run $P iphone salasera miglisera suono3d visita_jazz difetto_lato serata arrange ask2; LINGUA=en run $P iphone_en salamigliora salacassa scopri cambia; fi
if fa g; then run $T ipad sala salamigliora salacassa scopri cambia visita_jazz sala+orizzontale salamigliora+orizzontale salacassa+orizzontale scopri+orizzontale banco_monta+-passo+20; fi
if fa h; then run $P iphone gioco_radio gioco_singolo gioco_bobina gioco_matita gioco_vhs gioco_popcorn fai_loft_vesti fai_riverberante_palloncino fai_normata_microfono fai_negozio_scaffale fai_jazz_parete; fi
if fa i; then for k in 0 6 14 19 20 25 34 38 39; do run $P iphone banco_monta+-passo+$k; done; run $P iphone banco_acceso+-passo+39 fai_monolocale_cavi fai_oggi_accendi; LINGUA=en run $P iphone_en visita_jazz gioco_radio; fi
if fa p; then run $P iphone doppio doppio_stanza doppio_dietro accendi accendi_tutto attacca amp_C3050 amp_C3050_off amp_EVO300 amp_EVO300_off amp_MA8950_off amp_A-S501 amp_E-280_off gesto_vinile; fi
