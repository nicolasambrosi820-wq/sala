#!/bin/bash
# Compila la logica e i test su Linux, senza Mac. Serve Swift 6 per Linux (swift.org) nel PATH.
# Uso: bash Strumenti/prova-linux.sh            -> tutti i test
#      bash Strumenti/prova-linux.sh mia.swift  -> un file di prova tuo, con la logica dell'app dentro
set -e; cd "$(dirname "$0")/.."; O=${TMPDIR:-/tmp}/sala-prova; mkdir -p "$O/m"
gcc -O3 -march=native -ffast-math -c App/Native/engine.c -o "$O/engine.o"
if [ -z "$1" ]; then
  swiftc -O -import-objc-header App/Native/engine.h "$O/engine.o" App/Logic/*.swift Strumenti/linux.swift Tests/main.swift -o "$O/test" && "$O/test"
else
  (cd "$O" && swiftc -O -enable-testing -parse-as-library -emit-library -static -emit-module -module-name Sala -import-objc-header "$OLDPWD/App/Native/engine.h" "$OLDPWD"/App/Logic/*.swift "$OLDPWD/Strumenti/linux.swift" -o libSala.a)
  (echo "@testable import Sala"; cat "$1") > "$O/m/main.swift"
  swiftc -O -I "$O" -import-objc-header App/Native/engine.h "$O/m/main.swift" "$O/libSala.a" "$O/engine.o" -o "$O/prova" && "$O/prova"
fi
