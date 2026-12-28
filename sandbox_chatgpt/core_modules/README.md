# SalaCore

Quattro file Swift autonomi, Foundation soltanto. Nessuna UI, acquisizione, rete o scrittura su disco nel core. L'app possiede buffer, autorizzazioni e sessione audio. Tutte le durate sono in secondi salvo i campi con suffisso MS.

## Integrazione e verifica

Apri Package.swift oppure aggiungi la cartella core_modules come pacchetto locale a Xcode. Collega il prodotto SalaCore e usa `import SalaCore`. In alternativa copia nel target app solo i quattro sorgenti principali che ti servono. Per usare i test a mano sostituisci `import SalaCore` con l'import del modulo effettivo e aggiungi i cinque JSON alle risorse del target di test. Non aggiungere Package.swift al target app.

Dalla cartella core_modules, con Swift 5.9 o successivo, esegui `swift test -c release`. Su Python 3 con NumPy usa `python3 Verification/verify.py`. L'output registrato è Verification/results.txt. La replica Python usa le stesse formule e casi sintetici, con FFT vettoriale e regressione indipendente. Il caso gaussiano con seed 42 è una prova Python aggiuntiva. Non sono stati eseguiti Xcode, Swift o prove hardware in questo ambiente.

## SweepDSP

~~~swift
let p = try SweepDSP.make(rate: 48000, low: 20, high: 20000, seconds: 4, tail: 3)
// Riprodurre p.playback e registrare fino alla fine del secondo marker.
let a = try SweepDSP.align(recording, probe: p)
let ir = try SweepDSP.impulse(a.corrected, probe: p)
let echoes = try SweepDSP.peaks(ir, rate: p.rate, direct: 0)
let times = try SweepDSP.decay(ir, rate: p.rate)
let masked = SweepDSP.Profile.phoneOnly.masked(hz: 50)
~~~

- PCM mono in Double normalizzato. Evitare AGC, EQ, soppressione rumore e normalizzazione automatica quando possibile. Usare elaborazione in background. FFT vDSP su Apple, fallback radix 2 con limite 2²² punti, quattro buffer Double da circa 128 MiB complessivi al limite, più ingressi e temporanei. Iniziare con sweep da 1–4 s e coda proporzionata alla stanza.
- Il filtro inverso è il log sweep invertito e pesato esponenzialmente, normalizzato al picco unitario. Dopo la convoluzione si elimina il ritardo n−1. La coda utile arriva fino al marker finale. Scegliere una coda più lunga se il decadimento risulta troncato.
- Due chirp discendenti da 0,38 a 0,20 volte la frequenza di campionamento. Correlazione normalizzata minima 0,40. La latenza include il tragitto acustico del marker dominante. Stima affine tra i due marker con ricampionamento Hermite a quattro punti e marker frazionari, avviso oltre 100 ppm, rifiuto oltre 5000 ppm o marker perso. Non recupera salti, jitter, ritardi variabili nel mezzo o elaborazione non lineare dei codec. In caso di dubbi ripetere via cavo. Un sub da solo potrebbe non emettere il marker.
- Per quality scegliere intervalli disgiunti del PCM grezzo in campioni, con rumore puro e segnale attivo. Potenza netta con sottrazione del fondo e limite 1e-20. Clipping se si raggiunge la soglia oppure per quattro campioni identici ad alto livello. Scartare misure con clipping. Le saturazioni analogiche morbide possono sfuggire.
- Verificare il campione diretto prima di usare peaks. Le riflessioni sono candidati locali assoluti entro 80 ms, livello in dB rispetto al diretto, polarità ignorata. close indica distanza inferiore a separationMS anche dal diretto. La risoluzione dipende dalla banda, due arrivi fusi in un massimo non sono separabili. Applicare masked(hz:) a ogni risultato per banda prima della visualizzazione o taratura. Sotto 60 Hz il profilo phoneOnly restituisce true, senza applicare boost.
- decay accetta IR a partire dal diretto, anche già filtrata per banda. Mediana degli ultimi blocchi da 10 ms, taglio alla prima sequenza di tre blocchi sotto circa +3 dB sul fondo, integrazione di Schroeder della coda residua. È una variante semplificata ispirata a Lundeby, senza estrapolazione della coda o correzione iterativa del rumore. Regressione 0…−10, −5…−25, −5…−35 dB estrapolata a 60 dB. R² minimo 0,95, almeno 10 dB di margine sul fondo e controllo del tempo residuo. Se il fit manca, allungare la coda o migliorare il rapporto segnale/rumore. Un valore nil non vale zero.
- range è la sensibilità a variazioni delle soglie di 1 dB. approximate95 è un intervallo indicativo con jackknife a otto blocchi e fattore 2,365. I campioni integrati sono correlati, la copertura al 95% non è certificata. Non include errori di microfono, codec o modello. Ripetere gli sweep per valutare la variabilità reale. A basse frequenze descrivere il decadimento della banda specificata.

## CalibrationParser

~~~swift
let curve = try CalibrationParser.parse(text, orientation: .grazing)
let point = try curve.value(at: 1000)
~~~

Leggere .txt o .cal come testo e specificare .axial (0°) o .grazing (90°) dal file effettivo. Frequenza in Hz, dB con segno originale, fase opzionale in gradi. Nessun ribaltamento automatico della curva. Separare i decimali con virgola dai campi tramite spazi, tab o punto e virgola. In CSV usare il punto decimale. Le virgole senza spazi tra numeri prevalgono come CSV. Si può passare separator per forzare un delimitatore. Intestazioni testuali iniziali ignorate. Almeno due frequenze positive crescenti fino a 1 MHz, ±120 dB. Niente estrapolazione. La fase viene srotolata sui segmenti contigui disponibili, senza riempire i vuoti.

## RoomImportValidator

~~~swift
let report = RoomImportValidator.validate(jsonData)
if let room = report.room { print(room.p0, report.warnings) }
else { print(report.errors) }
~~~

Schema v2. Il campo version assente vale 1. Campi aggiuntivi ignorati alla lettura, non preservati da una nuova codifica. La compatibilità riguarda le versioni 1 e 2 di questo schema. Nessuna migrazione automatica di formati proprietari. Un errore di decodifica blocca la lettura, gli errori geometrici sono raccolti finché la geometria consente controlli sicuri.

- unit obbligatorio "m". Tutte le coordinate e dimensioni sono in metri. Unità diverse negli oggetti, aperture o diffusori bloccano il caricamento.
- polygon chiuso esplicitamente, 3–512 lati, [x,y] o [x,y,0], pareti oblique in pianta. Nessun pavimento inclinato. height opzionale, diagonals nell'ordine vertici 0–2 e 1–3. Per piante non quadrilatere sono due distanze di controllo. materials in ordine dei lati, un elemento per lato.
- openings usa indice wall da zero, offset lungo il lato dal vertice iniziale, width, sill e height opzionali. kind è porta, finestra o apertura. state e curtain usano aperta, chiusa, parziale o sconosciuto. La tenda è controllata sulle finestre. Nessuna verifica della sovrapposizione fra aperture.
- furniture e box hanno name, center e size [x,y,z]. Ingombri allineati agli assi. speakers richiede role L, R, sub o surround, box e acousticCenter separato in xyz. p0 è il punto di ascolto xyz. I punti sul bordo sono ammessi. origins associa percorsi ai cinque valori Origin. Assenza di origine significa informazione ignota.
- 01 quasi quadrata e 02 obliqua sono valide. 03 è aperta, 04 autointersecante, 05 contiene una cassa esterna, unità miste e P0 malformato, oltre a dati incompleti.

## KnockClassifier

~~~swift
let result = KnockClassifier.classify(samplesG, rate: 100, railG: 2)
~~~

Campioni uniformi in g lungo la normale alla parete, primi 200 ms a riposo. Usare la scala di saturazione del sensore. Frequenza ammessa 80–400 Hz. Acquisire 2–3 colpi distanti almeno 350 ms e lasciare almeno 160 ms di coda. Nessuna ricostruzione spettrale. A 100 Hz Nyquist è 50 Hz, le componenti superiori possono ripiegarsi in banda se il sensore non le filtra. Colpi quasi simultanei possono essere indistinguibili.

Soglia di innesco basata sul rumore iniziale, rapporto RMS coda 30–160 ms rispetto al picco, almeno due colpi coerenti. Rapporto ≤0,045 suggerisce rigidità, ≥0,12 suggerisce struttura cava o leggera. Punteggio euristico limitato a 0,8. Soglie da tarare su dispositivi e pareti noti. Nessuna stima di assorbimento, impedenza o sicurezza strutturale.

## Verifica di autocorrelazione e deriva

Per ciascun fit di EDT, RT20 e RT30, usare screened95 per l'interfaccia. Il jackknife contiguo a otto blocchi di approximate95 rimane disponibile per diagnosi. Non è un intervallo OLS basato sull'indipendenza dei campioni. I blocchi possono essere ancora correlati. Sui residui della retta in dB si calcola la somma dei prodotti ritardati divisa per l'energia dei residui, a un campione e a un ottavo della finestra. Se |rho1| ≥ 0,5 oppure |rhoBlock| ≥ 0,2, o se la stima è indefinita, correlationWarning è vero e screened95 vale nil. Soglie prudenti ed euristiche. Nemmeno l'assenza di avviso garantisce copertura statistica. Per una stima sperimentale ripetere acquisizioni indipendenti.

La via raccomandata è try SweepDSP.measure(recording, probe: p). Restituisce alignment e ir, passando esplicitamente alignment.corrected a impulse dopo il ricampionamento Hermite a quattro punti e marker frazionari. Chiamare impulse da solo presuppone che la correzione sia già avvenuta. Per gli echi distinguere overlapsDirect (non risolto rispetto al diretto, possibile artefatto) da close (vicino anche ad altri candidati). Il test aggiunge rumore colorato sintetico con filtro AR(1) di coefficiente 0,82. L'SNR è il rapporto di potenza noto durante lo sweep, distinto dalla stima da una finestra di silenzio. La deriva è lineare su tutta la traccia. Il test non simula un codec reale.
