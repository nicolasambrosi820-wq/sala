#!/bin/bash
# Compila la logica e i test su Linux, senza Mac. Serve Swift 6 per Linux (swift.org) nel PATH.
# Uso: bash Strumenti/prova-linux.sh            -> tutti i test
#      bash Strumenti/prova-linux.sh fisica    -> il motore contro le soluzioni esatte
#      QUANTE=1000 DA=0 bash Strumenti/prova-linux.sh stanze -> stanze casuali con tutti i controlli
#      bash Strumenti/prova-linux.sh mia.swift  -> un file di prova tuo, con la logica dell'app dentro
set -e; cd "$(dirname "$0")/.."; O=${TMPDIR:-/tmp}/sala-prova; mkdir -p "$O/m"
gcc -O3 -march=native -ffast-math -c App/Native/engine.c -o "$O/engine.o"
if [ -z "$1" ]; then
  swiftc -O -import-objc-header App/Native/engine.h "$O/engine.o" App/Logic/*.swift Strumenti/linux.swift Strumenti/stanze.swift Tests/main.swift -o "$O/test" && "$O/test"
else
  (cd "$O" && swiftc -O -enable-testing -parse-as-library -emit-library -static -emit-module -module-name Sala -import-objc-header "$OLDPWD/App/Native/engine.h" "$OLDPWD"/App/Logic/*.swift "$OLDPWD/Strumenti/linux.swift" -o libSala.a)
  case "$1" in stanze) F="Strumenti/stanze.swift Strumenti/stanze-prova.swift";; margine) F="Strumenti/stanze.swift Strumenti/margine.swift";; fisica) F=Strumenti/fisica.swift;; *) F="$1";; esac
  (echo "@testable import Sala"; cat $F) > "$O/m/main.swift"
  swiftc -O -I "$O" -import-objc-header App/Native/engine.h "$O/m/main.swift" "$O/libSala.a" "$O/engine.o" -o "$O/prova" && "$O/prova"
fi
