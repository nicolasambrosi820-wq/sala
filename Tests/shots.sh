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
    xcrun simctl terminate $d $B 2>/dev/null; C=$(xcrun simctl get_app_container $d $B data); rm -f "$C/Documents/pronta.txt"; xcrun simctl launch $d $B -demo -shot $(echo $s | tr + " "); sleep ${ATTESA:-18}
    # Le stanze da visitare si montano un pezzo per volta: si aspetta che l'app dica che ci sono tutti.
    case $s in visita*|museo_*|difetto_*) k=0; until grep -q visita "$C/Documents/pronta.txt" 2>/dev/null || [ $k -gt 80 ]; do sleep 2; k=$((k+2)); done; [ $k -gt 80 ] && echo "$n $s: non finita" >> shots/errori.txt; sleep 14;; esac
    xcrun simctl io $d screenshot --type=jpeg shots/$n-$(echo $s | tr ' /.+' ____ | cut -c1-30).jpg
    xcrun simctl spawn $d launchctl list | grep -q "$B" || echo "$n $s: app chiusa" >> shots/errori.txt
  done
  find ~/Library/Logs/DiagnosticReports -name 'Sala*.ips' -exec cp {} shots/ \; 2>/dev/null; xcrun simctl shutdown $d; }
# PARTE divide il lavoro tra piu' Mac (a, b, c, d); senza, fa tutto.
fa() { [ -z "$PARTE" ] || [ "$PARTE" = "$1" ]; }
# Le stanze senza comandi (vetrina) diventano anche le copertine.
if fa a; then run $P iphone attacca attacca_male scopri lezione_onda lezione_bassi lezione_cassa lezione_valvola lezione_puntina banco_monta banco_mezzo banco_acceso banco_smonta banco_restauro museo esplora budget500 "budget500 budget_fatto" traguardi; fi
if fa b; then run $P iphone $(for r in settanta essenziale valvole cinema jazz loft mansarda monolocale negozio anecoica riverberante normata; do echo visita_$r+vetrina; done) visita_jazz difetto_lato; fi
if fa c; then run $P iphone $(for r in a50 a60 a70 a80 a90 a00 a10 oggi; do echo museo_$r+vetrina; done) $(for r in angolo lontano alte lato strette; do echo difetto_$r+vetrina; done); fi
if fa a; then xcrun simctl boot $P; xcrun simctl bootstatus $P -b > /dev/null; C=$(xcrun simctl get_app_container $P $B data); cp "$C/Documents/cartolina.png" shots/; xcrun simctl shutdown $P; fi
if fa d; then
  run $P iphone home altro altro_cassa altro_build measure measure+punti measure+verifica improve voto trust x_correggi impostazioni gestisci impianto mobili porte misure g_casse g_sub ampli g_film pannelli materiali muro affidabile confronto compra budget abbinamenti todo listen luci sogno oggi indovina dischi scheda video storia mese suono3d onda sposta main p_cassa proposte templates xo carpick ask1 ask3 ask5
  run $P iphone altro+-AppleLanguages+\(en\) measure+punti+-AppleLanguages+\(en\) measure+verifica+-AppleLanguages+\(en\) improve+-AppleLanguages+\(en\)
  run $T ipad home altro measure measure+verifica improve luci impianto confronto
fi
fa c || exit 0
# La prima schermata, senza dati finti.
xcrun simctl boot $P; xcrun simctl bootstatus $P -b > /dev/null; xcrun simctl uninstall $P $B; xcrun simctl install $P $APP; xcrun simctl launch $P $B; sleep 15; xcrun simctl io $P screenshot --type=jpeg shots/iphone-benvenuto.jpg; xcrun simctl shutdown $P
run $T ipad attacca banco_mezzo scopri budget500 esplora

xcrun simctl boot $T; xcrun simctl bootstatus $T -b > /dev/null; C=$(xcrun simctl get_app_container $T $B data); cp "$C/Documents/vista.txt" shots/ipad-vista.txt; xcrun simctl shutdown $T
