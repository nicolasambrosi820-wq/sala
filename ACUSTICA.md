# Sala 15.9 · Verifica dei 300 controlli

Confronto del ramo acustica-verifica-300 con la base 15.8 (1452ad0). I numeri seguono l’ordine dei 300 controlli. Questa è una revisione del codice, senza validazione fisica su una sala di riferimento.

| Stato | Numero | Significato |
|---|---:|---|
| E | 48 | Funzione principale già presente |
| A | 89 | Funzione aggiunta o estesa, entro i limiti indicati |
| P | 123 | Copertura parziale o approssimazione |
| N | 40 | Nessuna implementazione specifica individuata |

Non sommare le righe E e A come percentuale di accuratezza. La copertura riguarda la funzione descritta in ciascuna riga. I riferimenti sono ai moduli in App/Logic e App/UI, al motore App/Native/engine.c e alle prove in Tests e Strumenti.

## Prova pratica

Aprire il menu … di Suono senza selezionare una cassa e scegliere Verifica acustica. Salvare una copia della stanza prima di cambiare i parametri. Controllare temperatura, occupazione, montaggio dei pannelli e quote della seduta. I limiti dei pannelli descrivono un rettangolo che comprende i punti campionati. Verificare ingombri, aperture e altezza reale prima di procedere. Le stime dei risonatori non garantiscono la larghezza di banda o il risultato di una costruzione.

Per il controllo indipendente disattivare l’EQ ed eseguire almeno due misure singole in posizioni distanti 35 cm o più. Mantenere invariati dispositivo, volume, arredi e porte. La prova ricalcola una taratura senza l’ultimo posto e mostra l’errore RMS prima e dopo su quel posto. Il risultato riguarda 20–200 Hz e livelli relativi. Una variazione inferiore alla dispersione delle ripetizioni è inconcludente.

I grafici usano il massimo dell’impulso come riferimento, che può differire dall’arrivo diretto. Le bande filtrate sono stime diagnostiche. Le soglie sul fondo e sulla linearità possono escludere risultati. La misura ordinaria salva dati derivati, senza campioni del microfono.

## Modelli per i materiali

Le schermate dedicate ai materiali sono strumenti di confronto. Non aggiornano automaticamente i parametri della griglia delle onde. Il modello usa proprietà dell’aria di riferimento e la velocità impostata nella stanza. Le stime JCA e JCAL richiedono dati misurati sul campione. Il confronto ±10% riguarda la sola permeabilità termica. Per una descrizione dei parametri si vedano [APMR, JCAL](https://apmr.matelys.com/PropagationModels/MotionlessSkeleton/JohnsonChampouxAllardLafargeModel.html) e Atalla e Sgard, Journal of Sound and Vibration 303 (2007), 195–208.

## Verifiche ripetibili

- `bash Strumenti/prova-linux.sh Tests/Acustica.swift` per i casi mirati.
- `bash Strumenti/prova-linux.sh` per il progetto, incluse le stanze di regressione.
- `bash Strumenti/prova-linux.sh fisica` per i riferimenti numerici del motore.
- Il parsing SwiftUI su Linux non sostituisce la compilazione iOS. Controllare su dispositivo tempi di risposta, misure e interazione col foglio di verifica.

## Geometria

Moduli principali · Model, Build, RoomAudit, SurveyPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 001 | P | Dimensione X della pianta, senza repliche automatiche |
| 002 | P | Dimensione Y della pianta, senza repliche automatiche |
| 003 | P | Quote del soffitto, nessun rilievo guidato su cinque punti |
| 004 | P | Coordinate cartesiane della pianta, orientamento libero |
| 005 | E | Vertici ordinati e controllo degli incroci |
| 006 | A | Confronto numerico delle due diagonali con tolleranza impostabile |
| 007 | P | Falde e ribassamenti parametrizzati |
| 008 | E | Volume esatto per piano e campionato per falde |
| 009 | A | Area inclinata e ritaglio di aperture e pannelli |
| 010 | P | Rientranze a tutta altezza tramite poligono |
| 011 | P | Travi visive senza modello acustico dedicato |
| 012 | N | Curvature continue e fuochi |
| 013 | N | Volumi sovrapposti e scale aperte |
| 014 | A | Intervallo sui modi per incertezza dimensionale |
| 015 | P | Progetti e cronologia senza protocollo fotografico |

## Confini

Moduli principali · Model, Bands, RoomAudit, Acoustics

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 016 | E | Materiale indipendente del muro frontale |
| 017 | E | Materiale indipendente del fondo |
| 018 | E | Materiale del fianco sinistro |
| 019 | E | Materiale del fianco destro |
| 020 | P | Muratura tabulata senza stratigrafia |
| 021 | P | Gesso tabulato e stima di parete cava |
| 022 | N | Rivestimenti disaccoppiati multistrato |
| 023 | E | Finitura del pavimento per banda |
| 024 | N | Sottofondo flottante elastico |
| 025 | A | Materiale e area reale dei tetti a falda |
| 026 | A | Vetro e tenda sostituiscono il tratto di muro |
| 027 | A | Anta chiusa con coefficiente locale |
| 028 | A | Varco ad alta perdita, senza secondo locale |
| 029 | P | Approssimazione assorbente dei varchi esterni |
| 030 | N | Trasmissione per condotti |

## Punti di ascolto

Moduli principali · Model, Layout, Film, Proof, Score, RoomAudit

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 031 | P | Obiettivi e uso dell’impianto |
| 032 | E | Posizione centrale modificabile |
| 033 | P | Altre sedute generate dal divano |
| 034 | A | Scostamenti per le riflessioni e confronto locale dei bassi |
| 035 | E | Quota delle orecchie |
| 036 | E | Posizione canale sinistro |
| 037 | E | Posizione canale destro |
| 038 | E | Percorsi diretti tridimensionali |
| 039 | E | Separazione della coppia |
| 040 | E | Angolo geometrico della coppia |
| 041 | P | Rotazione, senza direttività polare individuale |
| 042 | E | Distanze dai muri e ingombri |
| 043 | E | Posizioni dei sub e altezza di appoggio |
| 044 | P | Ostacoli e porte, senza pianta completa dei passaggi |
| 045 | P | Voto composito, senza tolleranze configurate per ogni obiettivo |

## Arredo

Moduli principali · Model, Things, Bands, Wave

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 046 | P | Dimensioni e posizione, materiali semplificati |
| 047 | P | Imbottitura e superficie del divano |
| 048 | P | Ostacoli geometrici senza parametrizzazione dello schienale |
| 049 | N | Posizioni meccaniche della poltrona |
| 050 | P | Spessore equivalente del letto |
| 051 | P | Piano riflettente e ingombro |
| 052 | P | Mobile TV o rack equivalente |
| 053 | P | Schermi semplificati |
| 054 | P | Riflessione dal tavolo |
| 055 | P | Libreria equivalente senza singoli volumi |
| 056 | P | Volume occupato dall’armadio |
| 057 | E | Tende selezionabili aperte o chiuse |
| 058 | A | Sottrazione del pavimento coperto, tappeti sovrapposti non risolti |
| 059 | A | Numero di persone per la stima statistica da 250 Hz |
| 060 | P | Oggetti piccoli aggregati o trascurati |

## Sorgenti e aria

Moduli principali · Model, Chamber, Beam, Acoustics, Film

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 061 | P | Catalogo con dati anche stimati |
| 062 | P | Passa-alto e risposta modellata |
| 063 | P | Stima di dispersione del cono |
| 064 | P | Dipendenza angolare semplificata |
| 065 | P | Quota stimata rispetto al mobile |
| 066 | P | Incrocio modellato per alcuni progetti |
| 067 | P | Carichi e filtri simulati secondo il modello |
| 068 | N | Diagramma dipolare o cardioide personalizzato |
| 069 | E | Appoggio e quota dei diffusori |
| 070 | P | Canali e bass management |
| 071 | P | Filtri dell’app senza lettura del DSP esterno |
| 072 | P | Livelli simulati e regolazioni |
| 073 | P | Inversione disponibile sul sub |
| 074 | N | Verifica di compressione al variare del livello reale |
| 075 | A | Temperatura per propagazione e ritardi, umidità e pressione escluse |

## Acquisizione

Moduli principali · Proof, Learn, Store, Acoustics, Choose, SurveyPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 076 | P | Taratura importabile senza vincolo di matricola |
| 077 | A | Controllo tra orientamento dichiarato della capsula e del file |
| 078 | N | Taratura assoluta in pascal |
| 079 | A | Promemoria e conferma manuale del supporto |
| 080 | P | Soglia segnale e rumore |
| 081 | A | Frequenza di campionamento e metadati temporali, senza audio grezzo |
| 082 | E | Sweep e deconvoluzione |
| 083 | P | Rilevamento di livello insufficiente o eccessivo |
| 084 | N | Riferimento temporale comune ai canali |
| 085 | N | Correzione del disallineamento degli orologi |
| 086 | P | Misure ripetute senza matrice completa di canali |
| 087 | P | Campioni vicini, nessuna griglia di microfoni automatica |
| 088 | P | Ripetizione e confronto |
| 089 | N | Conservazione audio grezzo esclusa, restano statistiche |
| 090 | P | Data e configurazione per ogni nuova misura senza nomi per canale |

## Risposte

Moduli principali · Acoustics, DecayAudit, ImpulseDetail, ImpulsePage, Store, Wave

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 091 | P | Spettro aggregato senza smoothing fino a 500 Hz, canali non isolati |
| 092 | A | Risoluzione FFT e durata della finestra dello spettrogramma |
| 093 | N | Finestra manuale sul diretto |
| 094 | P | Picco dominante, non necessariamente arrivo diretto |
| 095 | A | Energia per intervalli di circa 1 ms riferita al picco |
| 096 | A | Tracce in sei bande normalizzate separatamente |
| 097 | A | Fase svolta a segmenti sopra il rumore, origine al picco |
| 098 | A | Derivata centrale della fase in millisecondi, esclusi i bordi |
| 099 | P | Sezioni temporali selezionabili a scala fissa, senza superficie 3D |
| 100 | A | Spettrogramma fino a 250 Hz con finestre di Hann sovrapposte |
| 101 | A | Integrazione inversa per bande con stima del fondo |
| 102 | A | Fit iniziale fino a −10 dB |
| 103 | A | Fit T20 e T30 con controllo di linearità e fondo |
| 104 | A | Segnalazione di divergenza fra EDT e decadimento tardivo |
| 105 | P | Decadimento dei bassi simulato, senza stima misurata per singolo modo |

## Modi ideali

Moduli principali · RoomAudit, Layout, Wave

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 106 | P | Rapporto velocità e frequenza nel calcolo |
| 107 | A | Soluzione ideale in stanze rettangolari |
| 108 | A | Limite degli indici a 200 Hz, lati fino a 40 m |
| 109 | A | Tutti gli assiali entro il limite |
| 110 | A | Modi con due indici positivi |
| 111 | A | Modi con tre indici positivi |
| 112 | A | Forma a coseni nei punti sorgente e ricevente |
| 113 | A | Massimo dei prodotti in modulo per cassa, senza fase |
| 114 | P | Nodo ideale visibile nel prodotto di accoppiamento |
| 115 | A | Conta modi teorici nella banda misurata a −3 dB |
| 116 | A | Q da picchi isolati risolti su almeno tre intervalli FFT |
| 117 | A | T60 ideale da Q, non un tempo misurato |
| 118 | A | Intervalli per incertezza geometrica |
| 119 | E | Frequenza di transizione stimata |
| 120 | P | Mappe numeriche prive di scansione fisica completa |

## Rimbalzi

Moduli principali · Wave, Layout, RoomAudit, Beam

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 121 | E | Immagine di primo ordine |
| 122 | A | Intersezioni entro il segmento e l’altezza disponibili |
| 123 | P | Occlusione semplificata sugli arredi |
| 124 | A | Ritardo relativo con velocità termica |
| 125 | A | Primo minimo ideale per cammino visibile |
| 126 | P | Stima di quarto d’onda e immagine |
| 127 | A | Minimo rispetto al diretto per singola riflessione senza inversione |
| 128 | A | Passo del pettine calcolato sul ritardo |
| 129 | E | Riflesso del pavimento |
| 130 | E | Riflesso del soffitto |
| 131 | E | Ritorno della parete posteriore |
| 132 | P | Piano di lavoro approssimato |
| 133 | A | Periodo di andata e ritorno fra muri quasi paralleli |
| 134 | P | Indicazione per una prova di spostamento |
| 135 | P | Somma complessa in basso, senza test di coerenza reale |

## Posizionamento

Moduli principali · Layout, Score, Beam, Proof, RoomAudit

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 136 | P | Ricerca rispetto alla direzione scelta |
| 137 | E | Triangolo con controllo su angoli e ostacoli |
| 138 | P | Ricerca di sedute senza percentuali vincolate |
| 139 | P | Centro valutabile ma non imposto come confronto |
| 140 | E | Posizioni vicine ai muri con margine per i cavi |
| 141 | P | Effetto calcolato nelle onde |
| 142 | E | Base stereo variabile e simmetrica |
| 143 | P | Altezza di appoggio e asse stimato |
| 144 | P | Direzione stimata e orientamento |
| 145 | P | Distanza minima, senza vincoli per ogni modello |
| 146 | P | Ostacoli e schermi approssimati |
| 147 | A | Raffinamento della coppia a 2,5 e 5 cm |
| 148 | A | Modalità mono e indicazione di verifica della voce al centro |
| 149 | A | Penalità per variabilità locale su quattro punti |
| 150 | P | Condivisione delle coordinate e cronologia, senza confronto finale obbligatorio |

## Posa

Moduli principali · Treat, Wave, RoomAudit, RoomAuditPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 151 | P | Diagnosi dei ritorni forti e piani |
| 152 | E | Punti speculari |
| 153 | A | Inviluppo di impatti su sedute e scostamenti, un centro per cassa |
| 154 | E | Cammini incrociati inclusi |
| 155 | P | Confronto di configurazioni, senza protocollo fisico guidato |
| 156 | E | Spessore regolabile |
| 157 | E | Distanza dal supporto |
| 158 | P | Lati valutati separatamente |
| 159 | E | Elementi a soffitto |
| 160 | P | Trattamenti frontali tra i candidati |
| 161 | P | Distanza dal fondo e rimbalzi |
| 162 | P | Pannelli posteriori senza verifica del campo diffuso |
| 163 | A | Avviso geometrico e prova consigliata su una parete, senza misura automatica |
| 164 | N | Indicatore di energia laterale percepita |
| 165 | A | Avviso orientativo sotto 0,25 s a 500 Hz |

## Assorbitori

Moduli principali · Model, Bands, Treat, RoomAuditPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 166 | A | Sei coefficienti energetici inseribili |
| 167 | A | Resistività variabile per pannelli porosi |
| 168 | A | Resistenza specifica dal prodotto con lo spessore efficace |
| 169 | P | Profondità utile equivalente |
| 170 | A | Tessuto resistivo nella sola anteprima stratificata |
| 171 | N | Effetti acustici del telaio |
| 172 | E | Intercapedine del pannello |
| 173 | A | Indicazione geometrica λ/4 |
| 174 | E | Trappole verticali |
| 175 | N | Trappola continua al raccordo col soffitto |
| 176 | P | Profondità media della sezione triangolare |
| 177 | P | Ricerca per confronto, senza scansione di velocità particellare |
| 178 | P | Simulazione dei tipi e ingombri |
| 179 | P | Assorbitore accordato semplificato |
| 180 | P | Curva e punteggio, senza report temporale per ogni trappola |

## Subwoofer

Moduli principali · Acoustics, Score, Proof, RoomAudit, SurveyPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 181 | P | Taglio e limiti stimati |
| 182 | E | Posizioni filtrate per spazio e ostacoli |
| 183 | E | Soluzione reciproca dal punto di ascolto |
| 184 | P | Più sub con impostazioni condivise |
| 185 | N | Impulsi reali separati e sincronizzati |
| 186 | P | Somma complessa con filtro comune al gruppo sub |
| 187 | E | Ricerca del ritardo nella simulazione |
| 188 | E | Confronto di entrambe le polarità |
| 189 | P | Filtri e roll-off stimati |
| 190 | A | Allerta per filtro esterno dichiarato insieme al filtro simulato |
| 191 | A | Dispersione locale nel costo dei candidati, nessuna garanzia su tutte le sedute |
| 192 | P | Equalizzatore e filtri parametrici |
| 193 | P | Evitare recuperi di nulli senza misura del margine reale |
| 194 | N | Confronto con fase minima |
| 195 | P | Rimisurazione possibile senza collaudo automatico del DSP |

## Bilancio energetico

Moduli principali · Bands, Model, RoomAudit, RoomAuditPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 196 | E | Bande da 125 Hz a 4 kHz |
| 197 | A | Fonte del pannello personalizzato in testo libero |
| 198 | A | Montaggio annotabile con la fonte |
| 199 | N | Coefficienti apparenti oltre uno esclusi dall’ingresso energetico |
| 200 | A | Coefficienti limitati fra zero e uno |
| 201 | N | Trasmissione modellata separatamente |
| 202 | P | Attenuazione empirica del riflesso |
| 203 | P | Nessuna distribuzione angolare calibrata |
| 204 | E | Area equivalente degli arredi |
| 205 | A | Partizione dei tratti di parete e sottrazione sotto i tappeti |
| 206 | E | Stima statistica di Sabine |
| 207 | A | Eyring per involucro senza aree mobili nel logaritmo |
| 208 | P | Perdita in aria tabulata |
| 209 | P | Distribuzione esplicita per onde e prime riflessioni |
| 210 | A | Fabbisogno orientativo di area equivalente a 500 Hz |

## Prototipi

Moduli principali · ResonatorLab, ResonatorPage, Treat

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 211 | P | Bersaglio suggerito, non confermato da più misure |
| 212 | P | Posizione provata dal modello dei bassi |
| 213 | A | Frequenza di Helmholtz ideale |
| 214 | A | Correzione totale manuale in millimetri |
| 215 | A | Frazione aperta da numero e diametro dei fori |
| 216 | A | Variante a fessura senza perdite viscose |
| 217 | A | Microfori cilindrici con viscosità e correzione di interazione nel confronto |
| 218 | A | Membrana ideale a massa superficiale |
| 219 | N | Lastra con vincoli flessionali |
| 220 | N | Perdite dipendenti dal riempimento del risonatore |
| 221 | N | Rilevamento di perdite di tenuta del prototipo |
| 222 | A | Confronto con massa maggiorata del dieci per cento |
| 223 | A | Profondità dei pozzi con periodi primi selezionabili |
| 224 | P | Limite geometrico superiore, senza lobi di ripetizione |
| 225 | N | Campo vicino del diffusore |

## Geometria numerica

Moduli principali · Model, Things, Acoustics, Wave, RoomAudit

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 226 | P | Coordinate metriche, senza quota campione importata |
| 227 | P | Validazione poligonale senza audit di mesh esterna |
| 228 | P | Normali di segmenti e falde |
| 229 | P | Semplificazione geometrica per le onde |
| 230 | P | Blocchi equivalenti per i mobili |
| 231 | A | Ritaglio per le sovrapposizioni a parete, non per ogni oggetto |
| 232 | E | Riflessioni del primo ordine |
| 233 | P | Direttività stimata nel percorso |
| 234 | P | Pressione complessa in basso ed energia separata |
| 235 | N | Convergenza del numero di raggi |
| 236 | N | Ricevitore per tracciamento di raggi |
| 237 | N | Legge angolare di scattering |
| 238 | P | Effetti ondulatori limitati alla griglia dei bassi |
| 239 | P | Durata fissata e controllo del fondo in misura |
| 240 | N | Fusione di immagini e raggi tardivi |

## Materiali avanzati

Moduli principali · Model, Acoustics, Build, LayerAudit, PorousFluid, PorousPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 241 | A | Convenzione temporale e verso dichiarati nel modulo LayerAudit |
| 242 | A | Impedenza complessa normalizzata nella sola anteprima |
| 243 | A | Riflessione obliqua a reazione locale per l’anteprima |
| 244 | N | Inversione non univoca con insieme di soluzioni |
| 245 | A | Reazione estesa per fluido equivalente e aria, opzione di anteprima |
| 246 | A | Poroso empirico con resistività impostabile |
| 247 | A | Densità e modulo complessi JCA per scheletro rigido |
| 248 | A | JCAL con permeabilità termica e variazioni di ±10% |
| 249 | N | Scheletro mobile |
| 250 | E | Strato poroso con terminazione rigida |
| 251 | A | Matrici per aria e materiale fibroso, fronte resistivo |
| 252 | A | Cascata applicata dal fondo rigido al fronte |
| 253 | N | Lastra elastica multistrato |
| 254 | N | Vibroacustica accoppiata |
| 255 | A | Verifica passività e validità del modello nella sola anteprima |

## Solutori

Moduli principali · Acoustics, engine.c, Strumenti/fisica.swift

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 256 | E | Propagazione nel dominio del tempo |
| 257 | P | Campionamento in frequenza senza solutore armonico distinto |
| 258 | P | Modi analitici per parallelepipedo |
| 259 | E | Risposta simulata sorgente e ricevitore |
| 260 | N | Elementi finiti |
| 261 | N | Controllo della mesh FEM |
| 262 | N | Mesh per mezzi eterogenei |
| 263 | N | Elementi di contorno |
| 264 | E | Schema temporale a differenze finite |
| 265 | P | Correzione numerica senza confronto sistematico tra direzioni |
| 266 | P | Frequenze logaritmiche predefinite |
| 267 | P | Durata interna configurabile in codice |
| 268 | E | Distribuzione interpolata di sorgenti e ricevitori |
| 269 | N | Raccordo onde e raggi con fase e livello |
| 270 | P | Risoluzione variabile senza certificazione automatica della convergenza |

## Verifica e ottimizzazione

Moduli principali · Learn, Proof, RoomAudit, Layout, Tests

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 271 | A | Ultima seduta separata da un massimo di tre misure di addestramento |
| 272 | E | Test in stanza rettangolare nota |
| 273 | P | Controlli geometrici prima del calcolo |
| 274 | P | Adattamento di pochi parametri |
| 275 | A | Sensibilità dimensionale dei modi |
| 276 | P | Stime offline e perturbazioni locali |
| 277 | A | RMS su banda logaritmica 20–200 Hz dopo allineamento |
| 278 | P | Test su frequenze note senza stima automatica dello scarto reale |
| 279 | N | Errore temporale sulle riflessioni misurate |
| 280 | A | Deviazione standard locale per frequenza |
| 281 | A | Media energetica per frequenza |
| 282 | P | Costo di spostamento e penalità empiriche |
| 283 | A | Griglia e raffinamento dei finalisti |
| 284 | A | Campione riproducibile di posizioni, senza materiali e porte aleatori |
| 285 | P | Margine euristico, senza significatività statistica della scelta |

## Ascolto e collaudo

Moduli principali · Extras, Listen, ListeningTest, FilmTest, Proof, Steps, RoomAuditPage

| N. | Stato | Riscontro nel codice o limite |
|---:|:---:|---|
| 286 | P | Impulso derivato e statistiche, senza archivio grezzo |
| 287 | P | Convoluzione per confronto |
| 288 | N | Quattro percorsi fisici indipendenti verso le orecchie |
| 289 | P | Resa HRTF di sistema nel cinema, non personalizzata |
| 290 | N | Risposte binaurali della stanza misurate |
| 291 | P | Movimento nella scena, senza aggiornamento BRIR |
| 292 | P | Ascolto in cuffia senza compensazione dedicata |
| 293 | A | A/B casuale con nomi nascosti e livelli RMS pareggiati, senza correzione psicoacustica |
| 294 | P | Confronto prima e dopo senza isolamento obbligatorio delle cause |
| 295 | A | Confronto indipendente della nuova taratura su una seduta esclusa |
| 296 | P | Rimisurazione disponibile ma non imposta per ogni posto |
| 297 | P | Controllo di sensibilità e compatibilità degli stati, senza scenari combinati |
| 298 | A | Esportazione della zona utile e avvisi per aperture |
| 299 | P | Coordinate principali, senza scheda completa dei preset |
| 300 | P | Avvisi sulle stime, senza certificazione di validità per stato e banda |
