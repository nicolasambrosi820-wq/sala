# Sala

App iOS nativa (SwiftUI + SceneKit, iOS 26) per iPhone e iPad. Ricostruisce la stanza in 3D, ci mette le casse, calcola come suonano e dice cosa spostare. Il proprietario scrive in italiano, spesso dal telefono, e non ha un Mac: rispondi in italiano, corto e semplice.

## Regola numero uno: il repo è pubblico
Non mettere mai qui dentro nomi, foto o messaggi di persone, chiavi, password, percorsi del suo computer, foto prese dal web o loghi delle marche.

Mai nemmeno il codice degli acquisti e dello sblocco delle funzioni a pagamento: sta in un repo privato e si unisce solo nella compilazione finale, che gira lì. Il repo resta pubblico per i minuti gratuiti sui Mac: solo il proprietario decide quando renderlo privato.

## Come si compila
- Non esiste un Mac: compila GitHub Actions. **Ogni push su `main`** lancia `.github/workflows/ipa.yml` e `tocco.yml`.
- L'ipa (non firmata) non si pubblica mai in chiaro: `Strumenti/chiudi.js` la cifra con il segreto `IPA_PASSWORD` e nel ramo `ipa` finiscono `info.json` e `Sala.chiusa.*`. Dal telefono si apre con la pagina del repo `sala-modelli` (ramo `pagina`), che decifra dentro Safari. Senza il segreto la compilazione si ferma subito. Le schermate finiscono nel ramo `foto`.
- Il lavoro parte su tre tipi di Mac insieme: vince il primo libero. Non toglierlo.
- **Compila solo quando un gruppo di modifiche è finito.** Per salvare senza compilare metti `[skip ci]` nel messaggio del commit.
- La versione sta in `project.yml` (`MARKETING_VERSION`). Alzala a ogni ipa nuova.
- Il progetto Xcode non è nel repo: lo crea XcodeGen da `project.yml`.
- Appena l'ipa è pronta mandala subito. Le schermate guardale tu: lui non le vuole.

## Provare senza Mac
`bash Strumenti/prova-linux.sh` compila motore e logica su Linux e lancia i test. Con un file tuo fa una prova sola (utile per i voti di una stanza). La grafica (`App/UI`) su Linux non compila: controllala con molta cura, perché un errore si scopre solo su GitHub.

## Dove sta cosa
- `App/Native/engine.c`: motore delle onde, in C. Lento da rifare, delicato.
- `App/Logic`: calcoli, nessuna grafica. `Model` (stanza, progetto, pannelli), `Acoustics` e `Wave` (simulazione), `Score` (voto 0-100), `Advice` e `Steps` (consigli e mosse), `Build` (casse, trappole, pannelli), `Layout` (disposizione), `Famous` (studi famosi), `Lingua` (traduzioni), `Photo` (stanza da foto).
- `App/UI`: schermate. `Home` ha le tre parti: Suono, Stanza, Costruisci. `Room3D`, `Stage`, `Objects3D`, `Cotta` sono il 3D. `Rete` scarica i modelli.
- `App/casse.txt`, `App/ampli.txt`, `App/drivers.json`: cataloghi.
- `App/en.txt`: traduzioni, una per riga (le righe con `{}` prendono un numero), `italiano<TAB>inglese`. I testi nascono in italiano dentro `L("...")`: ogni testo nuovo va aggiunto qui.
- `Tests/main.swift`: test della logica. `Tests/UI`: tocca ogni pagina nel simulatore.

## Modelli 3D delle casse
- Ogni modello è `Nome.cassa` (forma) più `c_Nome.webp` (luce e colori già dentro). I più comuni stanno in `App/Casse`, gli altri nel repo pubblico `sala-modelli` (ramo `modelli`) e si scaricano al bisogno. Il ramo `modelli` di questo repo resta per le app vecchie: non toglierlo.
- `App/rete.txt` elenca quelli in rete. La prima riga punta a un commit preciso di `sala-modelli`: non toccarla a mano e non riscrivere la storia di quel ramo, altrimenti i modelli spariscono dalle app già installate.
- I modelli si fanno con Blender **fuori da questo repo**. Qui si aggiunge solo la riga in `casse.txt`.
- Una cassa si modella solo da **più foto vere da più lati**, mai da una sola, con le misure del produttore. Niente loghi né scritte delle marche.

Una riga di `casse.txt`: `marca;modello;tipo;altezza;larghezza;profondità;Hz a cui scende;altoparlanti;aspetto;verificata;dB;ohm`. Misure in mm. Tipo: `s` scaffale, `f` torre, `m` monitor, `u` sub.

## Com'è fatta e come deve restare
- Semplice, bianca, traslucida, stile Apple. Tema scuro che segue il telefono. Una cosa da fare per volta, con parole da persona normale.
- Disposizione uguale ovunque (`App/UI/Simple.swift`): in alto il nome e un tasto solo; in basso una cosa da fare con un pulsante pieno (`Actions`); tutto il resto in `MorePage`, dietro il tondo "…". Una funzione nuova va lì, non in vista sulla schermata.
- Niente funzioni buttate a caso: ognuna in una sezione ordinata.
- Nella stanza finita i mobili si muovono solo in Modifica, mai per sbaglio girando la visuale.
- Deve restare fluida anche su un iPhone di fascia vecchia.
- Il voto è onesto: conta posizione, stanza e bassi, mai marca o prezzo. Non gonfiarlo per far contento chi guarda. Se tocchi `Score` o i consigli, controlla che nessun consiglio peggiori il voto.
- Le misure sono stime: dove si mostrano i numeri va detto.

## Come lavorare con lui
- Aggiornamenti brevi e frequenti nei lavori lunghi: non sparire in silenzio.
- Se una cosa non viene bene, dillo e non metterla.
- Chiedi prima solo per scelte che non si possono annullare.

## Da fare
- Requisiti App Store: privacy, permessi, icona, uso senza rete.
- Stanza in 3D partendo da due foto: oggi è una beta (`Photo`, `Recipe`, `PhotoRoomView`, `AIRoomView`).
- Rifare i modelli nati da una foto sola.
- Casse chieste e ancora mancanti: Boston Acoustics T1030, TDL Studio 0.5, Sonus faber Olympica II, Sony SS-RXD7 e SS-V925AV, Infinity 150, Teac WD31, LG S40T.
