class_name Guida
extends RefCounted
## Testi della guida passo passo, del tutorial e del regolamento completo (Cyclades, Edizione Leggendaria).

const INTRO_TUTORIAL := """Guidi [b]Atene[/b] (Blu) contro due avversari del computer: [b]Corinto[/b] (Giallo) e [b]Sparta[/b] (Rosso).

[b]Lo scopo[/b]: essere i primi a controllare [b]3 Metropoli[/b] alla fine di un Ciclo.

Le Metropoli si fondano in tre modi: con i quattro Edifici base (Porto, Fortezza, Tempio, Università), con quattro Filosofi oppure sacrificando un Eroe. Oppure si conquistano con le armi.

Ogni Ciclo fai un'[b]offerta in oro a un dio[/b]: solo chi offre di più ottiene il suo favore e le sue azioni. Ogni dio dà azioni diverse: Poseidone le flotte, Ares le truppe, Atena i Filosofi, Zeus le Sacerdotesse, Era i Mercenari e gli Eroi, Apollo un po' d'oro e la Prosperità.

A ogni decisione leggerai qui a destra una spiegazione e un [b]suggerimento[/b] (la mossa che farebbe il computer): puoi seguirlo con un tocco oppure decidere tu. Si comincia piazzando le prime colonie."""

const FASI := {
	"piazzamento": ["Il piazzamento iniziale", """Si comincia con due giri di piazzamento.

[b]Primo giro[/b], nell'ordine di turno: ognuno sceglie [b]due terre libere su due isole diverse[/b], ci mette un segnalino di controllo e una [b]Flotta[/b] in un mare libero accanto.

[b]Secondo giro[/b], in ordine inverso: una terza terra (anche su un'isola dove sei già) con la sua Flotta; poi distribuisci [b]3 Truppe[/b] sulle tue tre terre.

Le terre con il simbolo della [b]Sacerdotessa[/b] te ne danno subito una. Cerca terre con [b]cornucopie[/b] (reddito) e con [b]siti di costruzione[/b] (i riquadri col tempietto): serviranno per gli Edifici e le Metropoli."""],
	"offerte": ["Le offerte agli dei", """Nell'ordine indicato dalle pedine, ognuno mette la sua pedina su un dio e sceglie [b]quanto offrire[/b] (0, 1, 2, 3, 5, 7, 10, 15, 20, 25 oro).

Un dio concede il favore a [b]un solo giocatore[/b]: se scegli un dio già preso devi offrire di più, e chi viene scalzato deve [b]subito[/b] offrire a un altro dio. Apollo è gratuito e non si può scalzare.

Alla fine ognuno paga la sua offerta; ogni [b]Sacerdotessa[/b] sconta 1 oro (e resta tua). Non puoi offrire più di quanto puoi pagare.

Le tessere girate sono gli dei che in questo Ciclo non ascoltano. Il primo dio a sinistra agisce per primo; Apollo sempre per ultimo, ma chi lo sceglie farà la prima offerta al Ciclo dopo."""],
	"mantenimento": ["Il mantenimento delle creature", """Le Creature con miniatura (Kraken, Medusa, Minotauro...) restano sul tabellone solo se paghi il loro mantenimento: [b]scarti una Sacerdotessa per ogni Creatura[/b] che vuoi tenere.

Quando la mantieni puoi anche spostarla in un'area adiacente del tipo giusto (terra o mare) senza un'altra Creatura. Se non paghi, la miniatura torna fuori e la carta va negli scarti."""],
	"dio_atena": ["Il favore di Atena", """Prima le azioni [b]gratuite e obbligatorie[/b]: costruisci un'[b]Università[/b] su un sito libero di una tua terra e recluta un [b]Filosofo[/b].

Poi, a pagamento e nell'ordine che vuoi: un secondo Filosofo per 4 oro, Creature del tracciato, Mosse eroiche dei tuoi Eroi.

Con il [b]quarto Filosofo[/b] scarti i quattro e fondi subito una Metropoli: è la via della cultura, senza combattere."""],
	"dio_zeus": ["Il favore di Zeus", """Gratis e obbligatorio: un [b]Tempio[/b] e una [b]Sacerdotessa[/b].

A pagamento: un'altra Sacerdotessa per 4 oro; una volta per Ciclo puoi [b]guardare in segreto la prima Creatura del mazzo[/b] e giocarla per 1 oro; Creature del tracciato; Mosse eroiche.

Ogni Tempio sconta di 1 oro l'acquisto delle Creature (una volta per Ciclo ciascuno). Le Sacerdotesse scontano le offerte e pagano il mantenimento delle Creature."""],
	"dio_poseidone": ["Il favore di Poseidone", """Gratis e obbligatorio: un [b]Porto[/b] e una [b]Flotta[/b] in un mare accanto a una tua terra (vuoto o già tuo).

A pagamento: fino a 3 Flotte in più (1, 2 e 3 oro); [b]movimenti di flotte[/b] a 1 oro l'uno (tutte o parte delle flotte di un mare in un mare adiacente: se ci sono flotte nemiche si combatte); Creature; Mosse eroiche.

Le Flotte servono anche come [b]ponte[/b]: le truppe possono passare da un'isola all'altra lungo una catena di mari controllati dalle tue flotte."""],
	"dio_ares": ["Il favore di Ares", """Gratis e obbligatorio: una [b]Fortezza[/b] e una [b]Truppa[/b] su una tua terra.

A pagamento: fino a 3 Truppe in più (2, 3 e 4 oro); [b]movimenti di terra[/b] a 1 oro l'uno (truppe, mercenari ed eroi da una terra a una adiacente della stessa isola, o su un'altra isola lungo una catena di tue flotte); Creature.

Con Ares gli Eroi si muovono insieme alle truppe (niente Mosse eroiche). Non puoi attaccare l'ultima terra di un giocatore, a meno che conquistarla ti dia la vittoria."""],
	"dio_era": ["Il favore di Era", """Gratis e obbligatorio: costruisci un [b]Edificio base a tua scelta[/b] fra quelli che non hai ancora, e recluta un [b]Mercenario[/b].

A pagamento: fino a 3 Mercenari in più (1, 3 e 5 oro); [b]un Eroe[/b] per 4 oro; Creature; Mosse eroiche.

Era è preziosa per completare il quartetto Porto, Fortezza, Tempio, Università. Gli Eroi combattono (forza 1), permettono le Mosse eroiche senza Ares e possono essere sacrificati per fondare Metropoli."""],
	"dio_apollo": ["Il favore di Apollo", """Chi sceglie Apollo riceve [b]2 oro[/b] e [b]due segnalini Prosperità[/b] (uno su una sua terra e uno su un suo mare): ognuno vale una cornucopia in più per sempre.

Non può comprare Creature né usare gli Eroi. In compenso al prossimo Ciclo farà [b]la prima offerta[/b]."""],
}

const DIO := {
	"zeus": "Zeus: un Tempio e una Sacerdotessa gratis; Sacerdotesse e Creature a pagamento.",
	"atena": "Atena: un'Università e un Filosofo gratis; un altro Filosofo per 4 oro. Quattro Filosofi = una Metropoli.",
	"poseidone": "Poseidone: un Porto e una Flotta gratis; altre Flotte e movimenti in mare a pagamento.",
	"ares": "Ares: una Fortezza e una Truppa gratis; altre Truppe e movimenti di terra (attacchi) a pagamento.",
	"era": "Era: un Edificio a scelta e un Mercenario gratis; altri Mercenari e un Eroe a pagamento.",
}

static func spiega(m: Motore, f: int, r: Dictionary) -> String:
	var k: String = r.get("chiave", "")
	match k:
		"piazza_terra":
			return "Scegli terre con cornucopie e siti di costruzione, lontane dagli avversari, con mari liberi accanto. Al primo giro le due terre devono essere su isole diverse."
		"piazza_flotta":
			return "La Flotta controlla il mare (e ne incassa le cornucopie). Più avanti farà da ponte per portare le truppe su altre isole."
		"piazza_truppa":
			return "Le truppe difendono le terre: una terra con solo il segnalino di controllo si prende senza combattere. Metti più truppe dove i nemici possono arrivare."
		"offerta":
			return "Pensa a cosa ti serve: il quarto edificio diverso (Metropoli!), un Filosofo, flotte per attaccare, truppe per difenderti. Tieni d'occhio chi è vicino alla vittoria e togligli il dio che gli serve."
		"menu":
			var d: String = r.get("dio", "")
			return "Le azioni gratuite sono già fatte. Ora puoi pagare le azioni extra di %s, comprare una Creatura (tocca la carta) o usare gli Eroi; quando hai finito, concludi il turno." % Dati.NOME_DIO.get(d, d)
		"costruisci":
			if r.get("edificio", "") == "metropoli":
				return "La Metropoli vale come tutti gli edifici insieme ed è un obiettivo per gli altri: mettila nella terra meglio difesa."
			return "Gli edifici restano nella terra: se la perdi passano al nemico. Costruisci nelle terre più sicure."
		"recluta_flotta":
			return "Metti la flotta dove serve: per difendere un tuo mare minacciato o per preparare un ponte verso le terre nemiche."
		"recluta_truppa", "recluta_mercenario":
			return "Rinforza la terra più minacciata o quella da cui partirai all'attacco."
		"mare_da", "mare_a", "quante_flotte":
			return "Ogni movimento costa 1 oro. Se entri in un mare con flotte nemiche si combatte: dado + numero di flotte + porti che danno sul mare."
		"terra_da", "terra_a", "quante_truppe", "quanti_mercenari":
			return "In battaglia ognuno lancia il dado (0, 1, 1, 2, 2, 3) e aggiunge una forza per ogni Truppa, Mercenario ed Eroe; chi difende aggiunge le Fortezze. Chi ha meno perde un'unità (in pareggio entrambi)."
		"ritirata":
			return "Dopo ogni round chi difende può ritirarsi in una terra libera o sua; poi chi attacca. Una Metropoli conviene difenderla fino in fondo."
		"compra_creatura":
			return "Le Creature hanno effetti immediati (e alcune restano sul tabellone). Il costo dipende dalla posizione sul tracciato; ogni tuo Tempio sconta 1 oro."
		"mantieni":
			return "Ogni Creatura costa una Sacerdotessa per restare. Tienila solo se ti dà ancora un vantaggio."
		"era_edificio":
			return "Scegli il tipo che ti manca: con tutti e quattro i tipi fondi subito una Metropoli."
		"scegli_eroe":
			return "Ogni Eroe ha un potere militare e un potere di sacrificio (spesso una Metropoli). Non si può sacrificare nel Ciclo in cui lo recluti."
		"prosperita":
			return "Il segnalino Prosperità vale una cornucopia in più per sempre: mettilo dove sei al sicuro."
	return ""

const REGOLAMENTO := [
	["Lo scopo del gioco", """Benvenuto nell'arcipelago delle Cicladi, terra di leggende dove gli dei osservano le grandi fazioni che si contendono il dominio. Guidi una di queste fazioni e costruisci [b]Metropoli[/b], simbolo della tua supremazia.

[b]Scopo del gioco[/b]: vince chi, alla [b]fine di un Ciclo[/b], controlla [b]3 Metropoli[/b] (nel gioco a squadre la squadra insieme). Se più giocatori le hanno, vince chi ne ha di più; in caso di parità chi ha più oro dietro lo schermo; se c'è ancora parità la vittoria è condivisa.

[b]Materiale[/b] (tutto presente nell'app con la grafica originale): il tabellone delle offerte, 5 grandi tessere degli dei (Zeus, Atena, Poseidone, Ares, Era) più Apollo stampato sul tabellone, 12 tessere arcipelago a doppia faccia, 31 carte Creatura (13 con miniatura), 16 carte Eroe con miniatura, 20 Sacerdotesse e 20 Filosofi, 40 Edifici base (Porti, Fortezze, Templi, Università), 24 Metropoli con il loro bonus, 30 segnalini Prosperità, 16 Mercenari grigi, l'oro.

Ogni giocatore ha la sua pedina delle offerte, 7 segnalini di controllo, 8 Truppe, 8 Flotte e uno schermo dietro cui tiene l'oro segreto.

L'oro, i segnalini di controllo e quelli Prosperità sono illimitati.""", "res://assets/img/mappa_piccola.webp"],
	["La preparazione", """[b]Gli dei[/b]: le 5 tessere degli dei si mescolano e si mettono, scoperte, sui cinque spazi sopra Apollo. Il numero di dei che ascoltano dipende dai giocatori: con 5 fazioni si gira l'ultima tessera (la più vicina ad Apollo), con 2 e 4 le ultime due, con 3 le ultime tre. Con 6 fazioni ascoltano tutti.

[b]Le Creature[/b]: si mescola il mazzo e si scoprono le prime 4 carte sugli spazi del tracciato (costano 2, 3, 4 e 5 oro). [b]Gli Eroi[/b]: si mescola il mazzo e se ne scoprono 2 sul tracciato degli Eroi. Accanto vanno Sacerdotesse, Filosofi, oro, Edifici, Metropoli e Mercenari.

[b]L'arcipelago[/b]: si prendono [b]2 tessere per ogni fazione[/b] e si compongono al centro del tavolo, tutte sulla stessa faccia. Nell'app si usano le disposizioni consigliate del regolamento: 6 tessere con 3 fazioni, 8 con 2 o 4, 10 con 5 o 6.

Il tabellone è fatto di [b]aree di terra[/b] e [b]aree di mare[/b]; una o più terre adiacenti circondate dal mare formano un'[b]isola[/b]. Due aree sono adiacenti quando hanno un confine in comune (linea bianca). Nelle terre ci sono i [b]siti di costruzione[/b] (riquadri col tempietto), le [b]cornucopie[/b] (reddito) e a volte il simbolo della [b]Sacerdotessa[/b].

Ogni giocatore riceve [b]5 oro[/b] (nel gioco a squadre la squadra parte con 10 oro in comune). Le pedine delle offerte si mettono a caso sul tracciato dell'ordine di turno."""],
	["Il piazzamento iniziale", """La partita comincia con [b]due giri di piazzamento[/b].

[b]Primo giro[/b] — nell'ordine del tracciato, ogni giocatore sceglie [b]due terre libere su due isole diverse[/b]. Su ognuna mette un suo segnalino di controllo; se la terra ha il simbolo della Sacerdotessa, pesca subito una carta Sacerdotessa. Poi mette una [b]Flotta[/b] in un mare libero adiacente a ciascuna delle due terre.

[b]Secondo giro[/b] — in ordine inverso, ogni giocatore sceglie una [b]terza terra libera[/b] (questa volta anche su un'isola dove è già presente), ci mette un segnalino di controllo e una Flotta in un mare libero adiacente. Poi prende [b]3 Truppe[/b] e le distribuisce come vuole sulle sue tre terre. I segnalini di controllo delle terre con truppe si tolgono; le terre senza truppe restano sue finché un avversario non le conquista.

[b]Squadre[/b] (4 e 6 fazioni, e 2 giocatori): al primo giro i compagni di squadra non possono mettersi sulla stessa isola.

[b]Nell'app[/b] scegli le terre toccandole sulla mappa: le aree selezionabili brillano in oro. Con la guida attiva l'area suggerita brilla in azzurro."""],
	["Il Ciclo", """La partita si gioca in [b]Cicli[/b], ognuno con queste fasi:
1. Preparazione del Ciclo
2. Reddito
3. Offerte
4. Mantenimento delle creature
5. Azioni
6. Fine del Ciclo

[b]1 - Preparazione[/b]
[b]Dei[/b]: al primo Ciclo l'ordine è quello della preparazione. Poi, all'inizio di ogni Ciclo, il dio in cima (il più lontano da Apollo) va in fondo e tutti gli altri salgono di un posto. Con meno di 6 fazioni il numero di dei scoperti resta lo stesso: il dio appena spostato in fondo si gira, e si scopre il più alto fra quelli coperti. Apollo è sempre disponibile e agisce sempre per ultimo.
[b]Eroi[/b]: se nel Ciclo prima sono stati reclutati Eroi, si riempiono gli spazi vuoti con nuove carte dal mazzo.
[b]Creature[/b]: se c'è una carta sullo spazio da 2 oro, si scarta. Le altre scendono a occupare gli spazi meno cari e i posti liberi si riempiono con nuove carte dal mazzo.

[b]2 - Reddito[/b]
Ogni giocatore riceve [b]1 oro per ogni cornucopia[/b] (stampata o su un segnalino Prosperità) nelle aree di terra e di mare che controlla. Controlli un'area quando ci hai un segnalino di controllo, una Truppa, una Flotta o un Eroe. L'oro resta segreto dietro lo schermo."""],
	["Le offerte agli dei", """Per ottenere il favore degli dei e le loro azioni bisogna sacrificare un po' di ricchezza.

Nell'ordine del tracciato, ogni giocatore sceglie un dio e mette la sua pedina sullo spazio dell'offerta che vuole fare: [b]0, 1, 2, 3, 5, 7, 10, 15, 20 o 25 oro[/b].

[b]Un dio concede il favore a un solo giocatore![/b] Se scegli un dio già scelto da un altro, devi fare un'offerta più alta. Il giocatore scalzato riprende la sua pedina e deve [b]subito[/b] offrire a [b]un altro dio[/b].

Nota 1: chi viene scalzato può a sua volta scalzare un giocatore che ha già offerto a un altro dio. Tutto si risolve prima che il prossimo giocatore del tracciato faccia la sua offerta.
Nota 2: se vieni scalzato dal secondo dio che hai scelto, puoi tornare sul primo.
Nota 3: chi offre ad [b]Apollo[/b] non può essere scalzato (Apollo è gratuito).
Nota 4: non si può offrire più di 25 oro.

La fase finisce quando ogni giocatore ha la pedina su un dio diverso. Poi si pagano le offerte: ogni [b]Sacerdotessa[/b] che possiedi sconta 1 oro (se lo sconto supera l'offerta non paghi nulla) e non si scarta.

[b]Importante[/b]: è vietato offrire più di quanto puoi pagare. Gli dei si arrabbierebbero moltissimo! (Nell'app le offerte troppo alte non si possono scegliere.)

[b]4 - Mantenimento[/b]: chi controlla Creature con miniatura può tenerle scartando [b]una Sacerdotessa per ogni Creatura[/b]; pagando, può anche spostarla in un'area adiacente valida (del tipo indicato sulla carta e senza un'altra Creatura)."""],
	["Le azioni degli dei", """[b]5 - Azioni[/b]
Si attivano gli dei nell'ordine stabilito a inizio Ciclo. Chi ha vinto l'offerta sul primo dio (il più lontano da Apollo) esegue le sue azioni:
- [b]prima[/b] le azioni [b]gratuite obbligatorie[/b] di quel dio;
- [b]poi[/b], nell'ordine che preferisce e anche alternandole, le azioni [b]facoltative a pagamento[/b].
Quando ha finito, mette la pedina sull'ultimo spazio libero del tracciato dell'ordine di turno: così chi ha giocato Apollo farà la prima offerta al Ciclo successivo.

[b]ATENA[/b]
Gratuite obbligatorie: [b]costruisci un'Università[/b] su un sito di costruzione libero di una terra che controlli; [b]recluta un Filosofo[/b].
Se non c'è un sito libero puoi rinunciare a costruire, oppure togliere uno dei tuoi Edifici base e costruire al suo posto.
L'Università non ha effetti, ma è uno dei 4 Edifici base che servono per la Metropoli.
[b]Filosofi[/b]: appena recluti il quarto, scarti le quattro carte e fondi una Metropoli.
A pagamento: [b]un Filosofo in più per 4 oro[/b] (uno solo); Creature; Mosse eroiche.

[b]ZEUS[/b]
Gratuite obbligatorie: [b]costruisci un Tempio[/b]; [b]recluta una Sacerdotessa[/b].
Tempio: ogni Tempio sconta di 1 oro l'acquisto di una delle 4 Creature del tracciato (anche fino a 0), una volta per Ciclo.
Sacerdotesse: 1 oro di sconto sull'offerta di ogni Ciclo; si scartano per mantenere le Creature.
A pagamento: [b]una Sacerdotessa in più per 4 oro[/b]; [b]una volta per Ciclo guarda in segreto la prima Creatura del mazzo[/b] e, se vuoi, giocala per 1 oro (lo sconto dei Templi non vale), altrimenti rimettila in cima; Creature; Mosse eroiche."""],
	["Poseidone e la battaglia navale", """[b]POSEIDONE[/b]
Gratuite obbligatorie: [b]costruisci un Porto[/b] (sta a cavallo fra una terra e il mare); [b]recluta una Flotta[/b] in un mare adiacente a una tua terra, vuoto o già controllato dalle tue flotte.
Porto: le tue Flotte hanno forza +1 nelle battaglie nel mare del Porto.
A pagamento: [b]Flotte in più[/b] (la 1ª costa 1 oro, la 2ª 2, la 3ª 3; massimo 3 per Ciclo), nei mari vuoti o già tuoi adiacenti alle tue terre; [b]movimenti in mare[/b] a 1 oro l'uno, quante volte vuoi; Creature; Mosse eroiche.

[b]Movimento in mare[/b]: sposta una o più Flotte dallo stesso mare a un mare adiacente (non per forza tutte). Se nel mare d'arrivo ci sono flotte nemiche, si combatte subito. Un mare vuoto non è controllato da nessuno.

[b]Battaglia navale[/b] — si combatte a round finché una parte è eliminata o si ritira. In ogni round:
1. Ognuno calcola la forza: lancia il dado (facce 0, 1, 1, 2, 2, 3) e aggiunge 1 per ogni sua Flotta e 1 per ogni suo Porto nel mare della battaglia.
2. Chi ha la forza più bassa perde il round e toglie una Flotta (in parità entrambi ne tolgono una).
3. Se entrambi hanno ancora flotte, chi difende può ritirarsi in un mare adiacente libero o suo; se non vuole o non può, può ritirarsi chi attacca. Altrimenti si combatte un altro round.
4. Chi resta da solo nel mare ne prende il controllo. Se si eliminano a vicenda il mare non è di nessuno."""],
	["Ares e la battaglia di terra", """[b]ARES[/b]
Gratuite obbligatorie: [b]costruisci una Fortezza[/b] (forza +1 in difesa nella sua terra); [b]recluta una Truppa[/b] in una terra che controlli.
A pagamento: [b]Truppe in più[/b] (2, 3 e 4 oro; massimo 3 per Ciclo) nelle tue terre; [b]movimenti di terra[/b] a 1 oro l'uno, quante volte vuoi; Creature. Con Ares non ci sono Mosse eroiche: gli Eroi si muovono come le truppe.

[b]Movimento di terra[/b]: sposta una o più Truppe, Mercenari ed Eroi dalla stessa terra a una terra raggiungibile: adiacente sulla stessa isola, oppure su un'altra isola collegata da una [b]catena di mari controllati dalle tue Flotte[/b]. Se svuoti la terra di partenza ci lasci un segnalino di controllo: resta tua finché un nemico non la prende. Se arrivi in una terra con solo il segnalino di un avversario, la prendi senza combattere. Prendendo una terra con il simbolo della Sacerdotessa ne peschi una.
[b]Vietato[/b] attaccare l'ultima terra di un giocatore, salvo che conquistarla ti dia le Metropoli per vincere: in quel caso la partita finisce alla fine del Ciclo.

[b]Battaglia di terra[/b] — a round, come in mare: dado + 1 per ogni Truppa, Mercenario ed Eroe; chi difende aggiunge 1 per ogni Fortezza della terra. Chi perde il round toglie una Truppa (le basi tornano nella sua riserva, i Mercenari nella riserva comune) oppure un Eroe (che si scarta). In parità entrambi perdono un'unità; se non resta nessuno, chi difendeva conserva il controllo con un segnalino. Dopo ogni round può ritirarsi chi difende (in una terra raggiungibile vuota o sua), poi chi attacca. Chi resta da solo prende il controllo della terra."""],
	["Era, gli Eroi e Apollo", """[b]ERA[/b]
Gratuite obbligatorie: [b]costruisci un Edificio base a tua scelta[/b] fra quelli che non hai ancora; [b]recluta un Mercenario[/b] grigio dalla riserva comune su una tua terra.
I Mercenari sono Truppe del tuo colore a tutti gli effetti: si muovono e combattono con le altre (con Ares o con gli Eroi). Se muoiono tornano nella riserva comune.
A pagamento: [b]Mercenari in più[/b] (1, 3 e 5 oro; massimo 3); [b]un Eroe per 4 oro[/b]; Creature; Mosse eroiche.

[b]Gli Eroi[/b]: quando ne recluti uno metti la miniatura in una tua terra e tieni la carta. Ogni Eroe è un'unità con forza 1 e ha due poteri:
- il [b]Potere militare[/b], che vale solo se l'Eroe partecipa all'azione (battaglia, movimento...);
- il [b]Potere di sacrificio[/b], il più forte, che spesso fonda una Metropoli: se ne hai le condizioni, durante le azioni del tuo dio puoi sacrificare l'Eroe (esce dal gioco) e applicarlo.
Un Eroe non si può sacrificare nel Ciclo in cui è stato reclutato, né se hai scelto Apollo.

[b]APOLLO[/b]
Chi sceglie Apollo gioca per ultimo e ha azioni molto limitate: non compra Creature e non usa gli Eroi. Riceve [b]2 segnalini Prosperità[/b] (uno su una sua terra e uno su un suo mare, sul lato da una cornucopia: valgono 1 oro di reddito in più per sempre; un'area può averne più d'uno) e [b]2 oro[/b]. Scegliere Apollo è quasi come saltare il turno per risparmiare... e fare la prima offerta al Ciclo seguente.""", "res://assets/img/dei/era.webp"],
	["Le Metropoli", """Una [b]Metropoli[/b] è un super-edificio con gli effetti di tutti gli Edifici base insieme (vale come Porto, Fortezza e Tempio). Si fonda in tre modi:

[b]Sviluppo economico[/b]: appena hai tutti e quattro i tipi di Edificio base (Porto + Fortezza + Tempio + Università), ovunque siano nelle tue terre, li togli (tornano nella riserva) e metti una Metropoli su un sito libero di una tua terra.
[b]Sviluppo culturale[/b]: appena hai 4 Filosofi, li scarti e fondi una Metropoli.
[b]Azione eroica[/b]: molti Eroi, sacrificati, fondano una Metropoli se ne soddisfi le condizioni.
Se non c'è un sito libero devi distruggere uno dei tuoi Edifici base e mettere la Metropoli al suo posto.

C'è un quarto modo: [b]conquistare una terra che ha già una Metropoli[/b]! Chi la perde riceve subito il bonus di quella Metropoli; chi la conquista non lo riceve, ma lo riceverà se la perderà a sua volta.

[b]Bonus delle Metropoli[/b] (versione Ultimate, usata nell'app): quando fondi una Metropoli peschi un segnalino bonus e ne ottieni subito l'effetto:
- [b]due Flotte[/b] in uno o due mari che già controlli;
- [b]due Truppe[/b] in una o due terre che già controlli;
- [b]una Truppa e una Flotta[/b] in aree che già controlli;
- [b]prenota una Creatura[/b]: un tuo segnalino su una Creatura del tracciato, che solo tu potrai comprare finché resta lì;
- [b]una Sacerdotessa[/b]; [b]un Edificio base[/b] su un tuo sito libero;
- [b]un segnalino Prosperità[/b] su una tua area; [b]3 oro[/b].""", "res://assets/img/segnalini/bonus_creatura.webp"],
	["Creature, Mosse eroiche e fine del Ciclo", """[b]Creature mitologiche[/b] — con ogni dio tranne Apollo puoi comprare le Creature del tracciato pagando il costo dello spazio (2-5 oro, meno gli sconti dei Templi), quante ne vuoi. La maggior parte ha un effetto immediato e una sola volta: si usa subito (non si può tenere per dopo) e poi la carta si scarta; se non si può usare, si scarta senza effetto.
Alcune hanno una [b]miniatura[/b]: la metti in un'area del tipo indicato sulla carta (anche non tua), senza un'altra Creatura. Resta sotto il tuo controllo, con i suoi effetti, finché paghi il mantenimento.

[b]Mosse eroiche[/b] — con ogni dio tranne Ares e Apollo i tuoi Eroi possono muovere le truppe anche senza il favore di Ares. Muovere un Eroe (con le truppe che lo accompagnano) costa 1 oro per la sua prima Mossa eroica del Ciclo, 2 per la seconda, 3 per la terza e così via. La mossa porta in una terra adiacente o collegata da una catena di tue flotte. Se l'Eroe entra in una terra nemica si combatte: l'Eroe ha forza 1 e, se perdi un round, scegli se perdere una Truppa o l'Eroe. L'Arpia non può distruggere un Eroe.

[b]6 - Fine del Ciclo[/b] — quando tutti hanno giocato e rimesso la pedina sul tracciato, il Ciclo finisce. La partita termina se uno o più giocatori controllano [b]3 o più Metropoli[/b], oppure se un giocatore è stato eliminato in questo Ciclo. Vince chi ha più Metropoli; in parità chi ha più oro; poi la vittoria è condivisa. Altrimenti comincia un nuovo Ciclo."""],
	["Squadre e partita a 2", """[b]Squadre con 4 e 6 fazioni[/b] — con 4 fazioni si può giocare a squadre, con 6 è obbligatorio. Lo scopo è controllare [b]3 Metropoli insieme al compagno[/b] (per partite più lunghe si può giocare a 4).
I compagni giocano vicini per potersi parlare. Ognuno ha i pezzi del suo colore, ma [b]l'oro è in comune[/b]: la squadra parte con 10 oro. Si gestisce l'oro come si vuole, facendo attenzione a non offrire in due più di quanto si ha.
6 fazioni: si usano tutte e 10 le tessere. 4 fazioni a squadre: 8 tessere.
Al primo giro di piazzamento i compagni non possono mettersi sulla stessa isola. Poi si gioca con le regole normali: ognuno muove le sue unità, Sacerdotesse e Filosofi non si mettono in comune (niente Metropoli culturali con i Filosofi di due giocatori).
Ci si può [b]muovere attraverso[/b] le aree del compagno pagando i costi, ma non fermarsi: è impossibile combattere contro il compagno.
Appena un giocatore costruisce un edificio che dà alla squadra tutti e 4 i tipi di Edificio base, [b]deve fondare una Metropoli[/b] con questi quattro, qualunque sia il compagno che li possiede.

[b]Partita a 2 giocatori[/b] — si gioca come la versione a squadre con 4 fazioni: 8 tessere, e ogni giocatore guida due fazioni alleate con le regole delle squadre (oro in comune, 3 Metropoli fra le due fazioni).

[b]Nell'app[/b]: con 2 giocatori ognuno guida due colori; nel gioco online lo stesso telefono o computer decide per entrambe le fazioni del giocatore."""],
	["Le Creature (1)", """[b]Caronte[/b]: scambia uno dei tuoi Eroi con uno di quelli del tracciato; il nuovo Eroe non si può sacrificare in questo Ciclo. Senza Eroi sul tracciato si scarta senza effetto.
[b]Driade[/b]: ruba una Sacerdotessa a un altro giocatore.
[b]Echidna[/b]: ruba una carta Creatura (con miniatura) a un avversario: la carta passa a te e puoi spostare la miniatura in un'area del tipo indicato.
[b]Chimera[/b]: gioca gratis una Creatura dalla pila degli scarti, poi scarta la Chimera. Quando la Chimera va negli scarti (giocata o scartata a inizio Ciclo) si rimescolano mazzo e scarti.
[b]Empusa[/b]: esegui ancora una volta le azioni gratuite obbligatorie del dio di cui hai vinto l'asta in questo Ciclo.
[b]Ciclope[/b]: scambia uno dei tuoi Edifici base con un altro Edificio base della riserva.
[b]Gigante[/b]: ruba tutti i Mercenari di una terra e mettili in una o più terre che controlli.
[b]Grifone[/b]: ruba metà dell'oro (per difetto) di un altro giocatore.
[b]Arpia[/b]: distruggi una Truppa (base o mercenaria) in una terra. Non può distruggere un Eroe.
[b]Ippalettrione[/b]: trasforma 2 tuoi Mercenari in un segnalino Prosperità, una Sacerdotessa o un Filosofo; puoi farlo più volte finché hai Mercenari.
[b]Ippocampo[/b]: trasforma le Flotte di un tuo mare in Mercenari da mettere nelle tue terre (le flotte tornano nella tua riserva).
[b]Sfinge[/b]: pesca 3 Creature, scartane 2 e gioca gratis la terza.
[b]Silfide[/b]: scambia le Flotte di due mari, chiunque le controlli (entrambi i mari devono avere flotte).
[b]Manticora[/b]: distruggi una Creatura o un Eroe sul tabellone.
[b]Erinni[/b]: sposta un segnalino Prosperità da un'area a un'altra.
[b]Pegaso[/b]: sposta gratis tutte o parte delle tue Truppe ed Eroi da una terra a una qualsiasi altra terra, anche lontana (non da o verso l'area di Medusa).
[b]Graie[/b]: ripeti la tua fase di Reddito.
[b]Satiro[/b]: ruba un Filosofo a un altro giocatore (con il quarto fondi subito una Metropoli).
[b]Tritone[/b]: ruba un Edificio base a un avversario e mettilo su un tuo sito (se non ne hai, al posto di un tuo Edificio).""", "res://assets/img/carte/cr_pegaso.webp"],
	["Le Creature con miniatura", """[b]Cariddi e Scilla[/b]: in due mari diversi; per le tue Flotte questi due mari sono adiacenti (i movimenti fra loro si pagano come gli altri).
[b]Cinghiale Calidonio[/b]: su una terra, che diventa inaccessibile. Eroi e Truppe che ci sono vengono spostati da chi controlla il Cinghiale in un'area accessibile, o distrutti se non è possibile.
[b]Chirone[/b]: su una terra, che non può essere bersaglio dell'effetto di nessuna Creatura.
[b]Cerbero[/b]: su una terra: nella fase di Reddito incassi tu il reddito di quell'area al posto di chi la controlla.
[b]Gerione[/b]: su una terra: ogni volta che una Truppa o una Flotta viene distrutta (di chiunque) si mette 1 oro sulla sua area, che andrà nel reddito di chi la controlla.
[b]Idra[/b]: su una terra o un mare: nella fase di Reddito raddoppia il reddito della sua area (lo incassa chi la controlla). Quando arriva e a ogni Mantenimento devi, se possibile, distruggere una Flotta o una Truppa nella sua area o in una adiacente per aggiungere un segnalino Prosperità alla sua area.
[b]Kraken[/b]: in un mare: distrugge tutte le Flotte del mare dove arriva o si sposta e blocca l'accesso a tutte le flotte (anche del suo padrone).
[b]Polifemo[/b]: su una terra: i mari adiacenti diventano inaccessibili; chi lo controlla sposta le flotte che ci sono in aree vicine o le distrugge se non si può.
[b]Medusa[/b]: su una terra: nessuna Truppa né Eroe può entrare o uscire da quell'area (neanche con Pegaso o Perseo).
[b]Minotauro[/b]: su una terra che controlli: è un'unità con forza 2 che non si ritira. Se perdi un round decidi se distruggerlo; se è la tua ultima unità va distrutto.
[b]Tifone[/b]: in un mare: gli Edifici base sulle terre adiacenti non hanno effetto e non contano per la Metropoli (le Metropoli vicine perdono gli effetti degli edifici).
[b]Nereide[/b]: in un mare: finché la controlli incassi tu il reddito di quell'area.""", "res://assets/img/carte/cr_kraken.webp"],
	["Gli Eroi (1)", """[b]Antigone[/b] — Militare: in battaglia il suo 0 del dado diventa 3. Sacrificio: scarta 3 tuoi segnalini Prosperità per fondare una Metropoli.
[b]Achille[/b] — Militare: se l'avversario perde un round deve ritirarsi subito, se può, o è distrutto. Sacrificio: costruisci 2 Edifici base a scelta su 2 siti della stessa terra (se mancano, al posto di tuoi edifici).
[b]Creso[/b] — Militare: ritira il dado di battaglia quante volte vuoi, 1 oro a lancio. Sacrificio: spendi 15 oro per fondare una Metropoli.
[b]Ettore[/b] — Militare: quando delle Truppe invadono la sua area ne distrugge una prima della battaglia. Sacrificio: trasforma 2 Sacerdotesse in 1 Filosofo, più volte.
[b]Aiace[/b] — Militare: ha forza 2. Sacrificio: se controlli 7 terre, fondi una Metropoli.
[b]Elena[/b] — Militare: quando combatte il suo dado vale sempre 2. Sacrificio: con 2 Edifici base di un tipo e 2 di un altro, distruggili e fonda una Metropoli.
[b]Eracle[/b] — Militare: quando passa o arriva in un'area con una Creatura la distrugge e ne mette la carta sotto la sua. Sacrificio: con 2 Creature sotto la sua carta fondi una Metropoli.
[b]Pentesilea[/b] — Militare: se è in una battaglia che finisce in parità, vinci tu. Sacrificio: quando fondi una Metropoli mettila sulla sua carta: non può essere attaccata.""", "res://assets/img/carte/er_achille.webp"],
	["Gli Eroi (2)", """[b]Ippolita[/b] — Militare: in battaglia i tuoi Porti e le tue Fortezze valgono sia come Porto sia come Fortezza (solo per la forza, non per la Metropoli). Sacrificio: se controlli altri 2 Eroi, fondi una Metropoli.
[b]Pericle[/b] — Militare: ogni sua Mossa eroica costa 1 oro. Sacrificio: se tutte le tue 8 Truppe sono sul tabellone, fondi una Metropoli.
[b]Giasone[/b] — Militare: nelle Mosse eroiche può usare anche le Flotte nemiche (non per ritirarsi). Sacrificio: se tutte le tue 8 Flotte sono in gioco, fondi una Metropoli.
[b]Perseo[/b] — Militare: le Truppe che lo accompagnano e che dovrebbero essere distrutte in battaglia possono invece ritirarsi. Sacrificio: sposta tutte o parte delle tue Truppe ed Eroi da una terra a un'altra qualsiasi (non dall'area di Medusa).
[b]Leto[/b] — Militare: con Apollo può fare Mosse eroiche pagando i costi e attivare il suo sacrificio. Sacrificio: se controlli 2 Creature con miniatura, fondi una Metropoli.
[b]Odisseo[/b] — Militare: quando attacca ignora le Fortezze. Sacrificio: con 3 Edifici base dello stesso tipo, distruggili e fonda una Metropoli.
[b]Pandora[/b] — Militare: con lei i Mercenari nemici nell'area della battaglia passano sotto il tuo controllo. Sacrificio: usa il potere di sacrificio di un Eroe del tracciato.
[b]Penelope[/b] — Militare: dà forza +2 alle tue battaglie navali nei mari adiacenti alla sua terra. Sacrificio: se controlli 6 mari, fondi una Metropoli.

Ricorda: il potere militare vale solo se l'Eroe partecipa all'azione; il sacrificio non si può usare nel Ciclo in cui l'Eroe è stato reclutato, né con Apollo (salvo Leto).""", "res://assets/img/carte/er_pentesilea.webp"],
	["Consigli di strategia", """Raccolti dalle esperienze di giocatori esperti (e usati anche dal computer):

[b]Tieni aperte più strade.[/b] Edifici, Filosofi, Eroi e conquista: chi avanza su più fronti è più difficile da fermare.
[b]Contano le aste, non solo la mappa.[/b] Pensa a cosa serve agli altri: a volte conviene prendere un dio solo per toglierlo a chi sta per fondare una Metropoli.
[b]Il primo dio ha la prima mossa.[/b] Il primo dio agisce per primo: è lì che si comprano le Creature migliori prima degli altri.
[b]Apollo non è solo riposo.[/b] Dà oro, Prosperità e la prima offerta al Ciclo dopo: utile quando nessun dio ti serve davvero.
[b]Le Sacerdotesse sono soldi.[/b] Ogni Sacerdotessa sconta ogni offerta, per sempre.
[b]Difendi le Metropoli.[/b] Una Metropoli sguarnita invita gli altri; tieni truppe e Fortezze dove hai le Metropoli e controlla i mari vicini.
[b]Attacca con margine.[/b] Il dado va da 0 a 3: per essere sicuri serve un vantaggio di almeno due unità.
[b]Le flotte sono strade.[/b] Senza una catena di flotte le truppe non lasciano l'isola: chi controlla i mari decide chi può invadere.
[b]Conosci le Creature.[/b] Pegaso porta un esercito ovunque, il Satiro può rubare il quarto Filosofo, il Grifone dimezza l'oro del più ricco, il Kraken affonda una flotta intera.
[b]Occhio all'isola unica.[/b] Chi si chiude su un'isola ricca e accumula oro va disturbato presto (Medusa, flotte, aste)."""],
	["Come si gioca con l'app", """[b]Mappa 3D[/b] — con il mouse: trascina per spostare, tasto destro per ruotare e inclinare, rotella per lo zoom. Su iPad e telefono: [b]un dito[/b] sposta, [b]due dita[/b] pizzicano per lo zoom, ruotano la mappa nel verso delle dita e la inclinano spostandosi insieme in su o in giù. Il pulsante [b]Vista[/b] riporta la mappa com'era.

[b]Scelte[/b] — quando devi scegliere un'area, quelle possibili brillano in oro: toccane una. Le altre scelte compaiono come pulsanti nel riquadro a destra. Toccando un'area quando non devi scegliere ne vedi il contenuto in basso.

[b]Offerte[/b] — tocca la tessera del dio nella barra in alto, poi il valore dell'offerta. Le pedine colorate sulle tessere mostrano chi ha offerto e quanto.

[b]Carte come comandi[/b] — durante il tuo turno tocca una carta Creatura per comprarla o una carta Eroe del tracciato per reclutarlo (con Era); tocca un tuo Eroe a sinistra per sacrificarlo quando puoi. Quando non sono utilizzabili, le carte si ingrandiscono per leggerle.

[b]Guida passo passo[/b] — dal Menu puoi accenderla e spegnerla: spiega ogni decisione e propone la mossa del computer (in azzurro sulla mappa, o con il pulsante "Suggerimento").

[b]Salvataggio[/b] — la partita si salva da sola a ogni turno (sul dispositivo e, nella versione web, su Firebase): dal menu principale puoi riprenderla.

[b]Online[/b] — crea una stanza, manda il link o il codice QR agli amici: ognuno gioca dal suo dispositivo. Chi non arriva viene giocato dal computer."""],
]
