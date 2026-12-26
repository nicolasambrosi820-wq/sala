# Resta in ascolto del ramo provahome. Le foto da fare stanno in Tests/foto.txt: apparecchio|nome|aspetto|argomenti
B=$(grep PRODUCT_BUNDLE_IDENTIFIER project.yml | awk '{print $2}' | head -1)
D=$(xcrun simctl list devices available -j | CHI=$CHI python3 -c "
import json,sys,os
o=[d for k,v in json.load(sys.stdin)['devices'].items() if 'iOS-2' in k for d in v]
def pick(n): return next((d['udid'] for d in reversed(o) if n in d['name']),None)
print((pick('iPhone 16e') or pick('iPhone 17') or pick('iPhone')) if os.environ['CHI']=='iPhone' else (pick('iPad Air 11') or pick('iPad')))")
APP=/tmp/dd/Build/Products/Release-iphonesimulator/Sala.app; O=/tmp/out; U="https://x-access-token:$GH_TOKEN@github.com/$GITHUB_REPOSITORY.git"
save() { (cd $O; rm -rf .git; git init -q -b officina-$CHI; git add -A; git -c user.name=Sala -c user.email=sala@users.noreply.github.com commit -qm "$1"; git push -qf "$U" officina-$CHI); }
xcrun simctl boot $D; (xcrun simctl bootstatus $D -b > /dev/null) &
old=; list=; idle=$SECONDS
while [ $SECONDS -lt 19800 ] && [ $((SECONDS - idle)) -lt 3600 ]; do
  git fetch -q --depth 1 origin provahome && new=$(git rev-parse FETCH_HEAD) || { sleep 10; continue; }
  if [ "$new" = "$old" ]; then sleep 6; continue; fi
  git reset -q --hard $new; old=$new; t0=$SECONDS; k=$(git rev-parse --short HEAD); rm -rf $O; mkdir -p $O
  l=$(git ls-files App Tests project.yml | shasum; shasum project.yml); if [ "$l" != "$list" ]; then /tmp/xg/xcodegen/bin/xcodegen generate -q; list=$l; fi
  if ! xcodebuild -project Sala.xcodeproj -scheme Sala -configuration Release -sdk iphonesimulator -destination "id=$D" -derivedDataPath /tmp/dd CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES SWIFT_COMPILATION_MODE=singlefile build > /tmp/sim.log 2>&1; then
    grep "error:" /tmp/sim.log | sort -u > $O/errori.txt; tail -20 /tmp/sim.log > $O/sim.log; save "$k ERRORE"; idle=$SECONDS; continue; fi
  echo "compilata in $((SECONDS - t0)) s" > $O/tempi.txt; wait; xcrun simctl install $D $APP; n=0
  while IFS='|' read -r who name look args; do
    [ "$who" = "$CHI" ] || continue
    [ "$(git ls-remote origin refs/heads/provahome | cut -f1)" = "$new" ] || break
    case $look in *scuro*) xcrun simctl ui $D appearance dark;; *) xcrun simctl ui $D appearance light;; esac
    case $look in *grande*) xcrun simctl ui $D content_size accessibility-large;; *) xcrun simctl ui $D content_size large;; esac
    t1=$SECONDS; xcrun simctl terminate $D $B 2>/dev/null; xcrun simctl launch $D $B -demo $args > /dev/null < /dev/null; sleep 7; a=0; f=$O/$name.jpg
    # Si scatta quando l'immagine smette di cambiare, al massimo dopo 30 secondi.
    while [ $((SECONDS - t1)) -lt 30 ]; do xcrun simctl io $D screenshot --type=jpeg $f > /dev/null 2>&1 < /dev/null; b=$(stat -f %z $f); g=$((b > a ? b - a : a - b)); [ $((g * 150)) -lt $b ] && break; a=$b; sleep 2; done
    xcrun simctl spawn $D launchctl list < /dev/null | grep -q "$B" || echo "$name: app chiusa" >> $O/errori.txt
    sips -Z 1500 -s formatOptions 82 $f > /dev/null 2>&1 < /dev/null; n=$((n + 1)); echo "$name $((SECONDS - t1)) s" >> $O/tempi.txt; [ $((n % 3)) = 0 ] && save "$k $n"
  done < Tests/foto.txt
  find ~/Library/Logs/DiagnosticReports -name 'Sala*.ips' -newer /tmp/sim.log -exec cp {} $O/ \; 2>/dev/null; echo "totale $((SECONDS - t0)) s" >> $O/tempi.txt; save "$k FINE"; idle=$SECONDS
done
