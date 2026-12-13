class_name Guida
extends RefCounted
## Testi del regolamento completo e delle lezioni del tutorial.

const ORO := "#e8c46c"

static func pagine_regolamento() -> Array:
	return [
		{"titolo": "1. Di che cosa si tratta", "testo": """Siete [b]criptozoologi[/b]: studiate le creature leggendarie (il serpente marino, lo yeti, il chupacabra) e siete vicinissimi a scoprire dove vive la [b]creatura[/b]. Ma la gloria della scoperta è troppo preziosa per dividerla.

Ogni giocatore riceve un [b]indizio[/b] segreto: un'informazione vera sull'habitat della creatura. Alcuni indizi dicono dove la creatura [i]può[/i] trovarsi, altri (solo nel gioco avanzato) dove [i]non può[/i] trovarsi. Messi tutti insieme, gli indizi indicano [b]una sola casella[/b] della mappa: l'habitat.

Durante la partita vi fate domande a vicenda per indovinare gli indizi degli altri, cercando di rivelare il meno possibile del vostro. [b]Vince il primo che cerca nella casella giusta.[/b]

[color=%s]Materiale[/color]: 6 tessere della mappa (ognuna di 18 caselle esagonali), 4 pietre erette (ottagoni) e 4 capanne abbandonate (triangoli) in quattro colori, un segnaposto, cubi e dischi del colore di ogni giocatore. In questa versione gli indizi li prepara il computer, come l'app ufficiale.""" % ORO},
		{"titolo": "2. La mappa", "testo": """La mappa è fatta di 6 tessere numerate, montate in un ordine e con un orientamento che cambiano a ogni partita. Ogni casella ha:

• un [b]terreno[/b]: [color=#3f8f3a]foresta[/color], [color=#e9b824]deserto[/color], [color=#5aa0e8]acqua[/color], [color=#a68bbd]palude[/color] o [color=#c9ccd0]montagna[/color];
• forse un [b]territorio animale[/b]: le caselle con il bordo [color=#e05a4a]rosso continuo[/color] sono territorio del [b]puma[/b], quelle con il bordo [b]nero tratteggiato[/b] territorio dell'[b]orso[/b];
• forse una [b]struttura[/b]: una [b]pietra eretta[/b] (ottagono) o una [b]capanna abbandonata[/b] (triangolo), di colore bianco, verde, blu o nero.

Nel gioco [b]normale[/b] ci sono 3 pietre e 3 capanne (bianche, verdi e blu); nel gioco [b]avanzato[/b] anche quelle nere.

Le caselle hanno un nome: una lettera per la colonna (da A a L, da sinistra) e un numero per la riga (da 1 a 9, dall'alto). Le colonne B, D, F, H, J, L sono spostate in basso di mezza casella."""},
		{"titolo": "3. Gli indizi", "testo": """Tutti gli indizi parlano di [b]distanze[/b] da qualcosa che si vede sulla mappa. Un elemento è a [b]zero caselle da sé stesso[/b]: «entro una casella da foresta» comprende tutte le caselle di foresta e tutte quelle che toccano una foresta.

[color=%s]I sei tipi di indizio[/color]
1. [b]Su uno di due terreni[/b] - «su foresta o palude».
2. [b]Entro una casella da un terreno[/b] - «entro una casella da deserto».
3. [b]Entro una casella da un territorio animale[/b] (orso o puma, uno qualsiasi).
4. [b]Entro due caselle da un tipo di struttura[/b] - pietra eretta o capanna abbandonata, di qualsiasi colore.
5. [b]Entro due caselle dal territorio di un animale[/b] - solo l'orso, oppure solo il puma.
6. [b]Entro tre caselle da un colore di struttura[/b] - bianca, verde, blu o nera, pietra o capanna che sia.

Nel gioco avanzato ogni indizio può essere [b]rovesciato[/b]: «l'habitat NON è entro due caselle dal territorio dell'orso» significa che l'habitat è in una casella lontana più di due caselle da ogni territorio dell'orso.

Due giocatori non hanno mai lo stesso indizio, e in questa versione ogni indizio [b]serve[/b]: togliendone uno, le caselle possibili sarebbero più di una.""" % ORO},
		{"titolo": "4. La condivisione iniziale", "testo": """Si sceglie a caso chi comincia. Prima del primo turno c'è la [b]condivisione iniziale[/b]: il primo giocatore mette un [b]cubo[/b] del suo colore in una casella dove, secondo il suo indizio, la creatura [b]non può[/b] vivere. Poi tocca al giocatore alla sua sinistra, e così via in senso orario, finché [b]ognuno ha messo due cubi[/b].

Si può mettere un pezzo su una casella con una struttura, ma [b]mai[/b] su una casella che ha già il cubo di un altro giocatore.

[color=%s]Consiglio[/color]: i cubi iniziali sono il primo indizio che regalate agli altri. Sceglieteli in modo che vadano d'accordo con molti indizi diversi, non solo con il vostro.

Poi il primo giocatore gioca il primo turno.""" % ORO},
		{"titolo": "5. Il turno: la domanda", "testo": """Nel tuo turno puoi [b]fare una domanda[/b] oppure [b]cercare[/b]. Poi il turno passa al giocatore alla tua sinistra.

[color=%s]Domanda[/color]
Metti il segnaposto su una casella qualsiasi senza cubi e chiedi a [b]un altro giocatore[/b]: «La creatura può essere qui?». Puoi scegliere qualunque casella, anche una che sai già impossibile: è un ottimo modo per depistare gli altri.

Il giocatore interrogato risponde [b]onestamente[/b] secondo il suo indizio:
• [b]disco[/b] del suo colore: «sì, può essere qui»;
• [b]cubo[/b] del suo colore: «no, non può essere qui».

Se ha messo un [b]cubo[/b], anche tu devi mettere un tuo cubo in un'altra casella dove, secondo il tuo indizio, la creatura non può vivere.

Non puoi chiedere a un giocatore che ha già un suo pezzo su quella casella (la risposta la conosci già).""" % ORO},
		{"titolo": "6. Il turno: la ricerca", "testo": """[color=%s]Ricerca[/color]
Metti il segnaposto su una casella che, secondo il tuo indizio, [b]può[/b] essere l'habitat, e dichiara la ricerca. Metti subito un tuo [b]disco[/b] sulla casella. Se c'era già un tuo disco, ne metti uno in un'altra casella possibile secondo il tuo indizio, dove non hai ancora pezzi.

Poi, in senso orario, ogni altro giocatore dichiara se secondo il suo indizio la creatura può essere lì e mette un disco o un cubo. Chi ha già un suo disco su quella casella passa.

[b]Appena qualcuno mette un cubo, la ricerca si ferma[/b]: nessun altro risponde, e tu devi mettere un tuo cubo in un'altra casella dove il tuo indizio dice «non può essere qui».

Se [b]nessuno[/b] mette un cubo, hai trovato l'habitat: hai vinto! Poi si mostrano tutti gli indizi.""" % ORO},
		{"titolo": "7. I principi fondamentali", "testo": """Qualunque cosa tu faccia, valgono sempre queste regole:

• [b]Onestà[/b]: i pezzi si mettono sempre secondo il proprio indizio. (In questa versione è il computer a garantirlo: non ti lascia sbagliare.)
• [b]I pezzi non si tolgono mai[/b] dalla mappa.
• [b]Le caselle con un cubo sono fuori gioco[/b]: non ci si può fare domande, cercare o mettere pezzi.
• Se nel tuo turno fai mettere un cubo a qualcuno, [b]devi mettere anche tu un cubo[/b], che tu abbia chiesto o cercato.
• Su una casella dove hai già un tuo pezzo [b]non puoi metterne un altro[/b].

[color=%s]Mentire senza mentire[/color]: le risposte sono oneste, ma spesso puoi scegliere [i]dove[/i] mettere il tuo cubo. Se hai già un cubo su una montagna, metterne un altro su un'altra montagna farà pensare che il tuo indizio sia «non su montagna»... anche se non lo è.""" % ORO},
		{"titolo": "8. Due giocatori", "testo": """In due si prepara la partita come per quattro: ognuno ha [b]due indizi[/b] e [b]due colori[/b] di pezzi, uno per indizio (nessuno riceve due indizi del tipo «su un terreno o un altro»).

• Nella condivisione iniziale ognuno mette due cubi, anche di colori diversi.
• Quando devi rispondere a una domanda o a una ricerca:
  - se la casella è possibile per [b]entrambi[/b] i tuoi indizi metti un disco di [b]ciascun colore[/b];
  - se è impossibile per [b]uno solo[/b] dei due metti un cubo del colore di quell'indizio;
  - se è impossibile per [b]tutti e due[/b] scegli tu di quale colore mettere il cubo (un'occasione per bluffare).
• Per cercare la casella deve essere possibile per entrambi i tuoi indizi: metti due dischi.
• Quando devi mettere un cubo nel tuo turno scegli tu il colore.

Si mette sempre un solo cubo oppure dischi, mai le due cose insieme."""},
		{"titolo": "9. Aiuti, onestà ed errori", "testo": """[color=%s]Aiuti[/color]
Se il tavolo è proprio bloccato si può chiedere un aiuto, che deve essere approvato da tutti (con 4 o 5 giocatori da tutti meno uno). L'aiuto dice qualcosa che vale per tutti gli indizi in gioco, ad esempio «Non ci sono indizi entro tre caselle» o «Nessun indizio nomina la palude». Qui si chiede con il pulsante [b]Aiuto[/b].

[color=%s]Onestà ed errori[/color]
Il gioco funziona solo se tutti mettono i pezzi onestamente. Nel gioco da tavolo chi si accorge di aver sbagliato lo dice subito e corregge. Qui il computer controlla ogni pezzo: un cubo dove il tuo indizio direbbe «sì» (o un disco dove direbbe «no») non viene accettato, e ti spiega il perché.

[color=%s]Taccuino[/color]
Nel gioco vero conviene prendere appunti su carta. Qui c'è il [b]Taccuino[/b]: segna per ogni giocatore gli indizi ancora possibili e quelli esclusi, con il motivo.""" % [ORO, ORO, ORO]},
		{"titolo": "10. Strategia", "testo": """• [b]Conosci tutti gli indizi possibili[/b]: sono 23 nel gioco normale, 48 nell'avanzato. Il Taccuino li elenca.
• [b]Leggi i cubi[/b]: un cubo esclude tutti gli indizi che direbbero «sì» in quella casella. Dopo due cubi di solito restano pochi indizi possibili per ogni giocatore.
• [b]Chiedi dove divide[/b]: la domanda migliore è quella la cui risposta, sì o no, elimina circa metà degli indizi possibili di chi interroghi. Il Consiglio te la suggerisce.
• [b]Chiedi dove il tuo indizio dice «no»[/b] se vuoi depistare, ma attento: se l'altro mette un cubo dovrai metterne uno anche tu e rivelare qualcosa.
• [b]Cubi che depistano[/b]: quando devi mettere un cubo scegli una casella dove molti indizi diversi direbbero «no».
• [b]Cerca con giudizio[/b]: una ricerca fallita ti costa un cubo, ma costringe un avversario a rispondere. Se l'avversario dopo di te è vicino alla soluzione, a volte conviene rischiare.
• [b]Guarda le domande degli altri[/b]: dove chiedono e dove cercano dice molto sul loro indizio e su che cosa sanno."""},
		{"titolo": "11. Questa versione digitale", "testo": """[color=%s]Mappa[/color] - Mouse: trascina per spostare, rotella per lo zoom, tasto destro trascinato per ruotare (nel 3D anche inclinare). iPad e telefoni: un dito sposta, due dita zoom e rotazione nel verso delle dita (nel 3D salendo o scendendo insieme inclinano). Tocca una casella per selezionarla.

[color=%s]Deduzione automatica[/color] - Il Taccuino esclude da solo gli indizi contraddetti dai pezzi già sulla mappa e spiega il motivo di ogni esclusione. Con la deduzione [b]completa[/b] usa anche le garanzie del gioco (indizi diversi, una sola casella, ogni indizio serve). Quando l'indizio di un giocatore diventa certo compare un avviso con il ragionamento. Le caselle che non possono più essere l'habitat vengono [b]sbiadite[/b]; quanto sbiadirle lo scegli tu.

[color=%s]Modi di gioco[/color] - Su questo dispositivo (con avversari del computer di tre livelli), online con un link, oppure [b]TV e telefoni[/b]: la mappa sulla TV, l'indizio segreto e le scelte sul telefono di ciascuno (QR code).

[color=%s]Replay[/color] - A fine partita si può rivedere tutta la partita in un replay continuo.""" % [ORO, ORO, ORO, ORO]},
	]

## lezioni del tutorial: testo, cosa evidenziare e che cosa si aspetta dal giocatore
## attende: "avanti" (pulsante), "cubo", "domanda", "ricerca", "taccuino", "qualsiasi" (una mossa qualsiasi)
static func lezioni() -> Array:
	return [
		{"titolo": "Benvenuto, criptozoologo", "attende": "avanti", "testo": "Su questa mappa vive una creatura misteriosa. Tu e gli altri due cercatori avete ciascuno un indizio vero sul suo habitat. Messi insieme, gli indizi indicano una sola casella. Vince chi la trova per primo."},
		{"titolo": "I terreni", "attende": "avanti", "evid": "terreni", "testo": "Ogni casella ha uno di cinque terreni: foresta, deserto, acqua, palude e montagna. Ne ho evidenziata una per tipo. Puoi spostare la mappa trascinandola e fare zoom con la rotella o con due dita."},
		{"titolo": "Animali e strutture", "attende": "avanti", "evid": "animali", "testo": "Le caselle con il bordo rosso sono territorio del puma, quelle con il bordo nero tratteggiato territorio dell'orso. Gli ottagoni sono pietre erette, i triangoli capanne abbandonate: hanno un colore (bianco, verde, blu e, nel gioco avanzato, nero)."},
		{"titolo": "Le distanze", "attende": "avanti", "evid": "distanza", "testo": "Gli indizi parlano di distanze. Attenzione: un elemento è a zero caselle da sé stesso. Le caselle evidenziate sono tutte «entro una casella» dalla casella al centro, compresa la casella stessa."},
		{"titolo": "Il tuo indizio", "attende": "avanti", "evid": "indizio", "testo": "Il tuo indizio è nel riquadro a destra: tienilo segreto! Ho evidenziato in verde le caselle dove, secondo il tuo indizio, la creatura può vivere. Le altre sono impossibili per te."},
		{"titolo": "La condivisione iniziale", "attende": "cubo", "evid": "cubo", "testo": "Prima del primo turno ognuno mette due cubi dove, secondo il suo indizio, la creatura NON può vivere. Tocca una delle caselle evidenziate per mettere il tuo primo cubo. Consiglio: scegli una casella dove molti indizi diversi direbbero «no», così riveli poco."},
		{"titolo": "Il secondo cubo", "attende": "cubo", "evid": "cubo", "testo": "Gli altri hanno messo i loro cubi. Ora il tuo secondo cubo: ricorda che non puoi metterlo dove c'è già il cubo di un altro giocatore."},
		{"titolo": "Leggere i cubi: il Taccuino", "attende": "taccuino", "testo": "Ogni cubo degli altri esclude gli indizi che in quella casella direbbero «sì». Il Taccuino lo fa per te e spiega il motivo di ogni esclusione. Apri il Taccuino con il pulsante a destra (o con il nome di un giocatore)."},
		{"titolo": "Fare una domanda", "attende": "domanda", "testo": "È il tuo turno. Tocca una casella senza cubi, poi scegli a chi chiedere «La creatura può essere qui?». Risponderà con un disco (sì) o un cubo (no). Conviene chiedere dove la risposta divide a metà gli indizi possibili di chi interroghi: il pulsante Consiglio te lo suggerisce."},
		{"titolo": "La risposta", "attende": "avanti", "testo": "Se ti hanno risposto con un cubo hai dovuto mettere anche tu un cubo: è la regola (chi fa mettere un cubo ne mette uno). Se invece è un disco, hai saputo qualcosa senza rivelare nulla. Ora gli altri giocano il loro turno: guarda dove chiedono, dice molto sul loro indizio."},
		{"titolo": "Depistare onestamente", "attende": "avanti", "testo": "Le risposte devono essere oneste, ma dove mettere i tuoi cubi lo scegli tu. Puoi anche chiedere su caselle che sai già impossibili per te, per confondere gli altri: vedranno il segnaposto lì e penseranno che per te sia possibile."},
		{"titolo": "La ricerca", "attende": "ricerca", "testo": "Quando pensi di sapere dove vive la creatura, tocca la casella e premi «Cerca qui». Deve essere possibile per il tuo indizio. Metti un disco, poi gli altri rispondono in senso orario: se nessuno mette un cubo hai vinto; al primo cubo la ricerca si ferma e devi mettere un tuo cubo. Gioca fino alla fine: il Consiglio e il Taccuino ti aiutano."},
	]
