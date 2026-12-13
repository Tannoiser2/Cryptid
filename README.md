# Cryptid - versione digitale

Versione digitale in Godot 4.7 di **Cryptid** (Ruth Veevers e Hal Duncan, illustrazioni di Kwanchai Moriya,
Osprey Games, 2018): un gioco di deduzione e di «onesto depistaggio». Ogni cercatore ha un indizio segreto
sull'habitat della creatura; messi insieme gli indizi indicano una sola casella. Vince chi la trova per primo.

Si gioca nel browser: <https://tannoiser2.github.io/Cryptid/> (e nella ludoteca).

## Cosa c'è

- **Regole complete**: gioco normale e avanzato (indizi con il NON, strutture nere), da 3 a 5 cercatori e
  **variante ufficiale per due** (due indizi e due colori a testa). Condivisione iniziale, domande, ricerche,
  cubi obbligatori, dischi spostati, tutti i principi fondamentali. Il computer garantisce l'onestà dei pezzi.
- **Mappa con le 6 tessere originali** (dal modulo TTS), montate e girate a caso come nell'app ufficiale;
  pietre erette e capanne in quattro colori. Il generatore è quello del modulo «Scripted Edition»:
  indizi tutti diversi, una sola casella, ogni indizio serve, al massimo due indizi «su X o Y».
- **Cursore «Esclusi» sopra la mappa** (0-100): rende trasparenti, in 2D e in 3D, le caselle escluse dalla
  deduzione insieme a tutto quello che c'è sopra (montagne, alberi, acqua, recinti, animali, strutture).
- **Riquadro di fine turno** in una striscia in fondo alla mappa: domanda o ricerca, risposte, cubi obbligati ed esito, con il pulsante
  **Continua** (sulla TV prosegue da solo dopo qualche secondo; si può disattivare dal Menu).
- **Vista 2D e 3D**. Nel 3D (rilievi disattivabili dal Menu) niente grafica delle tessere: caselle in rilievo del
  colore del terreno, montagne (diorama Meshy), foreste con gli alberi
  di Ambush, acqua e palude animate (con canne), **orso** e **puma** animati che camminano da una casella all'altra dei loro territori chiusi da **recinti**
  (palizzata rossiccia per il puma, staccionata scura a tratti per l'orso), **menhir** per le pietre erette e
  **capanna con il teschio** per le capanne abbandonate, tinti del colore della struttura. Cubi e dischi fermi sul tavolo,
  luce morbida.
  Mouse: trascina = sposta, rotella = zoom, tasto destro = ruota (nel 3D anche inclina).
  iPad e telefoni: un dito sposta, due dita zoom, rotazione nel verso delle dita e (nel 3D) inclinazione.
- **Taccuino con deduzione automatica**: per ogni cercatore gli indizi ancora possibili e quelli esclusi,
  ognuno con il **motivo** (quale disco o cubo lo contraddice). Con la deduzione **completa** usa anche le
  garanzie del gioco. Quando un indizio diventa certo compare l'avviso con il ragionamento; le caselle che non
  possono più essere l'habitat vengono **sbiadite** (quanto, lo scegli tu).
- **Avversari del computer** (Facile, Normale, Esperto): elencano le combinazioni di indizi compatibili con
  i pezzi, fanno la domanda che divide meglio le possibilità, cercano quando sono sicuri e mettono i cubi
  dove depistano di più (consigli dei giocatori esperti e dei risolutori di Cryptid in rete).
- **Partita online** (link da mandare agli amici: ognuno vede solo il suo indizio) e **TV e telefoni**
  (QR code: mappa sulla TV, sul telefono l'indizio segreto, la piccola mappa per le mosse, la conferma delle
  risposte e il taccuino), con Firebase (progetto comune della ludoteca, radice `cryptid`, regola comune).
- **Filtri sul telefono**: pulsanti sopra la mappa per accendere e spegnere ogni cercatore, modo
  **Automatico** (tutti i cercatori, aggiornati a ogni pezzo) o **A richiesta**, **ipotesi** su un indizio
  preciso (dal pannello Filtri o toccando l'indizio nel taccuino), **tipi di indizio** ammessi (Su X o Y,
  Entro 1/2/3, Con il NON) e quanto attenuare gli esagoni esclusi. Toccando una casella il telefono dice chi
  la esclude e perché. Calcoli fatti sul telefono (`web/js/filtri.js`, identici al motore del gioco).
- **Salvataggio** automatico (sul dispositivo e su Firebase) e ripresa dal menu.
- **Diario per turni**: un riquadro per turno (condivisione iniziale, poi «Giro N - giocatore»), dall'alto in
  basso, con il colore di chi gioca, la domanda o la ricerca, le risposte, i cubi obbligati e l'esito; l'ultimo
  turno è evidenziato. Finestra con tutto il diario a pagine e diario anche sul telefono.
- **Tutorial passo passo** in 12 lezioni sulla mappa vera, **Consiglio** a ogni decisione (partita guidata),
  **regolamento** completo in italiano (11 pagine con strategia), **aiuti** come nel regolamento,
  **replay finale** continuo.

## Struttura

- `scripts/dati.gd` tessere, territori, i 48 indizi, colori
- `scripts/regole.gd` motore: mappa, generatore, mosse, fasi
- `scripts/deduzione.gd` indizi possibili, motivi, combinazioni, caselle escluse
- `scripts/ia.gd` giocatore artificiale
- `scripts/main.gd` interfaccia (menu, tavolo, taccuino, online, tutorial, regolamento, replay)
- `scripts/mappa2d.gd`, `scripts/mappa3d.gd` la mappa; `scripts/tocco_mappa.gd` i gesti con le dita
- `scripts/guida.gd` pagine del regolamento e lezioni del tutorial
- `web/` pagina del gioco, ponte JavaScript con Firebase, pagina dei telefoni
- `tools/prepara_grafica.py` ricava tessere, modelli e copertina dal modulo TTS estratto
- `tools/fbx_in_glb.gd`, `tools/importa_meshy.py` conversione e alleggerimento dei modelli Meshy
  (montagna e menhir in `assets/modelli/`; orso e puma animati con `tools/animali_animati.gd`; la capanna da STL con `tools/importa_capanna_stl.py`); trame degli alberi da Ambush in `assets/trame3d/`
- `scripts/rilievi3d.gd`, `scripts/acqua3d.gdshader` gli elementi in rilievo della vista 3D
- `tools/costruisci_web.sh` esportazione web; `tools/controlla_glifi.py` controllo dei caratteri dei font;
  `tools/foto.sh` screenshot

## Pubblicazione

Il workflow `Pubblica` parte solo a mano (Actions → Pubblica → Run workflow) oppure con un commit che
contiene `[pubblica]` nel messaggio. Alla ludoteca privata su Cloudflare pensa il repository della ludoteca.

## Prove

    godot --headless --path . --script res://tests/sim.gd -- 12 1 0      # partite IA contro IA (livello normale)
    godot --headless --path . --script res://tests/sim.gd -- 12 -1 1     # livelli misti, gioco avanzato
    godot --headless --path . --script res://tests/interfaccia.gd        # partite complete dall'interfaccia
    godot --headless --path . --script res://tests/lezioni.gd            # il tutorial si può completare
    python3 tools/controlla_glifi.py
