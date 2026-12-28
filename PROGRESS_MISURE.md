# Misure telefono
Branch feat/misure-telefono, base 3d0e159, Sala 15.9. Import originale 75/75 in 29e115e.
Package iniziale verde (52220882629). DSP b27c44f, Python 80 sur 80. Decadimenti adattivi e storico legacy in verifica Linux. Prossimo passo: campo di seduta, dati grezzi, flusso misura, OOS e CI Mac. Nessuna IPA di prova ancora pubblicata.

19a3955 campo FDTD progressivo, 54ccc87 import stanza. Corretto test legacy di seduta esclusa (copia di una misura con coordinate diverse). In verifica scala fisica ±1%, esclusione OOS e spostamento. Prossimo passo cattura, analisi, UI e Mac.

Cattura AVAudioSession/CoreMotion c746f9a, analisi ad94d01, archivio 51505ac. UI Misure sul campo sotto Verifica acustica. Serie da concludere con protocollo, verifica Linux finale, poi una CI Mac dedicata (XCTest e IPA cifrata negli artifact). Non sovrascrivere ipa o main.

4b5756c protocollo e pacchetto offline. Suite 52221610807 verde. Controllo finale su 52222262501 e lint. Nuove curve per terzi di ottava e confronto relativo P0. Prossimo passo: CI misure-ios.yml, verificare gli XCTest Accelerate e l'archivio. Usare solo artifact cifrato di questo branch.

Linux 52222262501 e lint 52222596409 verdi, Python 80/80. Workflow Mac dedicato, un solo runner. Verifica esito del run push dell'ultimo commit che modifica misure-ios.yml o Tests/misure-ios.run. Se rosso leggere i log e rilanciare col marcatore. Se verde verificare artifact Sala-Misure-15.10 e conservazione IPA 115.
