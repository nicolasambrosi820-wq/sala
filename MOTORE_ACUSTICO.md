# Sala classica — motore acustico e obiettivo del 2%

**Scopo.** Prima di spostare un diffusore, il divano o acquistare un pannello, voglio capire che cosa cambierà nella mia stanza. La prova decisiva è prevedere una misura che il motore non ha ancora visto. Se il modello sbaglia, Sala deve evidenziare lo scarto e dare precedenza alla misura.

**Stato della validazione.** Nessuna stanza reale validata per questo obiettivo. Le cifre teoriche sotto sono un riferimento di sviluppo. Il 2% è un traguardo da verificare sul campo.

## Come usare questa versione

La base è Sala 15.8, commit `1452ad07` (Claude). Restano la Home con la stanza 3D, Suono, Stanza, Costruisci, le visite, il giradischi e la serata. Il porting acustico è in `8a7e96e9`. Il codice numerico deriva da `8b702936`, prima del rifacimento della navigazione. La configurazione in sei passi della Fase C non fa parte di questo ramo.

- **Misura la stanza** conserva la prova rapida. Le misure prese vicino alla stessa posizione non devono più cancellarsi a vicenda.
- **Altro → Verifica acustica** serve per controllare i dati della stanza, le risonanze, il decadimento e i materiali. Da qui si raggiungono il rilievo, i modelli porosi e le misure guidate.
- **Altro → Misure sul campo** apre il confronto multipunto con microfono del telefono, microfono calibrato o impulso WAV da REW. La prova rapida e l'archivio multipunto sono distinti. Un miglioramento nelle curve di verifica non significa che il voto della Home sia stato ricalcolato con la taratura.

## Cosa significa 2%

Per ciascun modo identificato con sufficiente certezza si calcola

`errore % = 100 × |frequenza prevista − frequenza misurata| / frequenza misurata`.

Esempio didattico: con un modo misurato a 87 Hz, 2% significa 1,74 Hz. Una previsione a 88,5 Hz sbaglia dell'1,72%. Questo dato non descrive quanto forte suona il basso né quanto a lungo persiste.

| Grandezza | Obiettivo di progetto | Come verificare |
|---|---|---|
| Frequenze modali, stanze chiuse | Mediana ≤ 2%, P95 ≤ 3–4% | Riportare anche massimo, quota oltre 5%, numero di modi confrontabili e mancanti |
| Prime riflessioni identificabili | Mediana ≤ 2%, P95 ≤ 3–4% su tempi e posizioni | Separare ritardo relativo al diretto in ms e distanza sulla parete in cm. Per la percentuale spaziale normalizzare sulla dimensione della parete dichiarata, mai su una coordinata vicina a zero |
| Risposta in frequenza | Scarto tipico da 1,5 a 3 dB | Stesso livello di riferimento, stesso smoothing, ad esempio 1/12 d'ottava. Segnalare i nulli profondi a parte |
| EDT, T20 e T30 | Scarto relativo indicativo 5–15% dopo taratura | Stessa banda, stesso punto e stesso stimatore. Separare le code inaffidabili |

Il P95 non è il massimo. Dividere i risultati per muratura rettangolare, pareti leggere o legno, open space, mansarde e stanze irregolari. Riportare anche il risultato per singola stanza per non far pesare di più quelle con molti picchi. I percentili aggregati e le statistiche spaziali complete sono un protocollo di validazione futura. L'app calcola già mediana e massimo sui picchi abbinati, con il conteggio dei confronti.

## Come funziona il calcolo

1. **Geometria e aria.** In [Model.swift](App/Logic/Model.swift) la velocità è 331,3 + 0,606 × temperatura in °C, limitata a 0–40 °C, con 343 m/s in assenza del dato. Nessuna correzione di umidità in questa formula. Non si stima un secondo moltiplicatore libero della velocità insieme alle dimensioni.
2. **Modi ideali.** Per una stanza rettangolare rigida la frequenza teorica è `(c/2) × √[(nx/Lx)² + (ny/Ly)² + (nz/Lz)²]`. Uno, due o tre indici non nulli indicano modi assiali, tangenziali e obliqui. [RoomAudit.swift](App/Logic/RoomAudit.swift) fornisce riferimenti e controlli. Porte, pareti cedevoli e geometrie irregolari possono spostare o confondere i picchi.
3. **Campo alle basse frequenze.** [Acoustics.swift](App/Logic/Acoustics.swift) costruisce celle attive, vicinati e perdite per il [kernel C](App/Native/engine.c). Il passo nominale in metri parte da `max(0,125 m, ∛(V / 45 000))`, con V pari al volume di ingombro in m³, poi si divide per il fattore di raffinamento. L'arrotondamento del numero di celle dà passi effettivi differenti sui tre assi. La discretizzazione introduce dispersione, soprattutto salendo in frequenza. I materiali agiscono attraverso ammettenze reali efficaci. Non viene misurata una curva complessa di impedenza di ciascuna parete.
4. **Ricevitore.** [ContinuousEar.swift](App/Logic/ContinuousEar.swift) interpola fino a otto celle, esclude quelle inattive e rinormalizza i pesi. Somma le pressioni complesse prima dei dB o le pressioni nel tempo prima del decadimento. Senza supporto valido il risultato manca. Questo riduce i salti durante piccoli spostamenti, senza aumentare la risoluzione fisica della griglia.
5. **Decadimenti e riflessioni.** [Wave.swift](App/Logic/Wave.swift) prova durate di 1, 2, 4, 7 e 10 secondi per 40, 63 e 125 Hz. [DecayAudit.swift](App/Logic/DecayAudit.swift) verifica le regressioni e la coda. Un valore non stabilizzato non va trattato come zero. Le riflessioni geometriche usano le superfici visibili e la velocità dell'aria. I delta modali non allungano artificialmente i tragitti alle medie e alte frequenze.
6. **Acquisizione.** [SweepDSP.swift](sandbox_chatgpt/core_modules/SweepDSP.swift) usa marcatori, riallineamento temporale, correzione della deriva e deconvoluzione. La qualità dipende da rumore, saturazione, percorso audio e ripetibilità. Il telefono usa livelli relativi e nel confronto guidato esclude le frequenze sotto 60 Hz. Un intervallo scartato per autocorrelazione non è una stima di precisione fisica.
7. **Taratura.** [FieldTrial.swift](App/Logic/FieldTrial.swift) mantiene separata la correzione LFOverlay. Ammette solo righe di taratura affidabili e non spostate, con soglia base di 25 dB di rapporto segnale/rumore e criteri più severi per le perdite. Le variazioni assiali si limitano al minore fra 2,5% e 8 cm. Si cercano modi assiali isolati e coerenti tra punti. Sull'asse ambiguo resta il valore originale. Il fattore globale di perdita è limitato a 0,75–1,30. Le eventuali correzioni per coppia di superfici richiedono evidenza su almeno due assi.
8. **Verifica indipendente.** LFCheck.run richiama il solutore prima e dopo sui medesimi punti. Confronta risposte centrate su una griglia di 1 Hz fra 20 e 200 Hz, con almeno 30 campioni. LFCheck.active richiede i punti esclusi previsti, lo stesso candidato, nessun peggioramento oltre 0,15 dB e un guadagno medio superiore a 0,02 dB. **Questa soglia in dB non certifica il 2% modale.** [ModalMetrics.swift](App/Logic/ModalMetrics.swift) interpola il vertice del picco entro mezzo passo, scarta gli abbinamenti ambigui e confronta gli stessi picchi prima e dopo. Picchi non risolti o esclusi possono nascondere errori grandi se si ignora la copertura.
9. **Seduta e trattamento.** [SeatField.swift](App/Logic/SeatField.swift) affina la ricerca a passi di 20, 10, 5 e 2 cm. Controllare anche la zona della testa e chi siede accanto. Prima spostare, poi valutare assorbimento e pannelli, infine correggere i picchi residui. Evitare aumenti di livello su cancellazioni profonde. [PorousFluid.swift](App/Logic/PorousFluid.swift) e [ResonatorLab.swift](App/Logic/ResonatorLab.swift) aiutano a confrontare soluzioni con parametri dichiarati. Un colpetto sulla parete non identifica l'assorbimento per banda.

## Risultati teorici già disponibili

Riferimento indipendente precedente, 769 modi teorici su sette parallelepipedi fino a 200 Hz, con correzione della dispersione. Non è una misura del telefono e non è un nuovo test di questo ramo.

| Media assoluta | Mediana | P95 | Massimo | Oltre 5% |
|---:|---:|---:|---:|---:|
| 0,118% | 0,0953% | 0,3142% | 0,5121% | 0 su 769 |

P95 assiali 0,3635%, tangenziali 0,2677%, obliqui 0,3411%. Nei 16 casi quasi diagonali il P95 sale a 0,5121%. Caso peggiore nella stanza 7 × 9 × 3,4 m, modo (5,6,2), 195,59 Hz. Non estendere questi risultati alle pareti reali.

A 63 Hz la replica indipendente nella stanza 4,1 × 5,3 × 2,65 m ha due modi a 64,717 Hz con T60 analitici distinti di 6,594 e 7,840 s. Le due regressioni sulle proiezioni numeriche a 7 s danno 6,617 e 7,855 s. I 4,97 s di Sabine descrivono un'altra ipotesi di campo. Una banda con più modi non ha necessariamente una sola pendenza.

## Prima prova in una stanza vera

1. Casse da scaffale e amplificatore in Stereo o Direct, sub escluso. Annotare posizione, temperatura, porte, tende, volume, modalità e orientamento del microfono. Preferire un microfono calibrato per verificare la parte sotto 60 Hz.
2. Acquisire L e R separatamente. Per la scansione completa usare P0, P1 e P2 per la taratura. P1 è 35 cm a sinistra e 20 cm più in alto. P2 è 35 cm verso le casse e 20 cm più in basso. Misurare sempre rispetto a P0.
3. Riservare P3, 40 cm a destra, e P4, 40 cm indietro, alla verifica. Se manca spazio registrare la variante scelta. La replica di P0 serve solo alla ripetibilità. Nel percorso rapido P2 è invece la verifica.
4. Congelare la taratura. Spostare una cassa di 30 cm, tenere il microfono fermo, aggiornare solo la posizione fisica e ripetere. Non usare questa prova per adattare i parametri. Aggiungere il sub solo nel secondo giro.
5. Annotare per ogni evento stanza, punto, canale, frequenza misurata, PRE, POST, errore, affidabilità e motivo delle esclusioni. Se uno scarto supera 4–5% su un modo o 0,5 ms su un arrivo, ricontrollare prima le quote, poi aperture e superfici. Se persiste, fidarsi della misura e lasciare esplicita l'incertezza.

Per approfondire vedere [inventario acustico](ACUSTICA.md), [protocollo](PROTOCOLLO_MISURE.md) e [suite di verifica](.github/workflows/classica-linux.yml).

## Eco: perché resta Sabine

Confronto sulle nove stanze vere arredate dei test, sei bande, errore medio assoluto: Sabine 18,3%, Eyring sul solo involucro 19,0%, Eyring su tutto l'assorbimento 20,3%. La formula in teoria più precisa qui peggiora, quindi non si cambia.

Per i muri sotto i 125 Hz non è stata trovata una tabella misurata utilizzabile: l'unica con i 63 Hz (Acta Acustica 8, 56, 2024, tabella 1) riporta lo stesso valore a 31,5, 63 e 125 Hz. Si tiene il valore a 125 Hz finché non c'è una misura vera. Su 48 stanze casuali, spostarlo di -30% o +40% sotto gli 85 Hz cambia il voto di almeno 2 punti in 2 e 4 stanze.
