# Cyclades — Edizione Leggendaria (versione digitale)

Conversione digitale in Godot 4.7 di **Cyclades: Legendary Edition** (Bruno Cathala e Ludovic Maublanc, illustrazioni di Miguel Coimbra) per la ludoteca digitale.

Le fazioni greche si contendono con aste d'oro il favore di Zeus, Atena, Poseidone, Ares, Era e Apollo: flotte e opliti, Edifici e Filosofi, Eroi del mito e Creature mitologiche, fino alle tre Metropoli della vittoria.

## Cosa c'è

- **Regole complete della Legendary Edition**: asta degli dei con scalzamenti, reddito, mantenimento delle creature, azioni gratuite e a pagamento di tutti gli dei, movimenti e battaglie di terra e di mare con ritirate, Mosse eroiche, 16 Eroi con potere militare e di sacrificio, 31 Creature (13 con miniatura), Metropoli economiche, culturali, eroiche e conquistate con i bonus della versione Ultimate, eliminazione e vittoria a fine Ciclo.
- **Da 2 a 6 fazioni**: ognuno per sé (3-5), a squadre (4 e 6, oro comune, Metropoli di squadra) e partita a 2 (ogni giocatore guida due fazioni).
- **Tabellone 3D** con le tessere arcipelago originali composte come nel modulo TTS (disposizioni consigliate del regolamento), aree evidenziate, miniature del modulo per Eroi, Creature, Truppe, Flotte, Metropoli e sagome di cartone per le altre; mouse e tocco su iPad (un dito sposta, due dita zoom, rotazione nel verso delle dita e inclinazione).
- **Avversari del computer** per i posti vuoti, con strategie raccolte dai consigli dei giocatori esperti (più strade verso le Metropoli, aste per negare il dio a chi sta per vincere, attacchi solo con margine, Metropoli presidiate, creature decisive).
- **Gioco online** con Firebase (radice `cyclades`, regola comune della ludoteca): stanza con link e codice QR, ogni giocatore dal suo dispositivo; chi manca lo gioca il computer. Salvataggio automatico sul dispositivo e su Firebase.
- **Partita guidata** (tutorial) e **guida passo passo** attivabile: spiegazioni di ogni fase e di ogni decisione, con il suggerimento del computer.
- **Regolamento completo in italiano** (20 pagine, senza barre di scorrimento) e **carte Creatura ed Eroe tradotte in italiano** sulla grafica originale.

## Struttura

- `scripts/motore.gd` — regole e stato della partita (dizionario JSON salvabile); chiede le decisioni con `richiesta` e riceve `rispondi`.
- `scripts/ia.gd` — giocatore artificiale.
- `scripts/tavolo3d.gd` — tabellone 3D (shader con il raster delle aree, miniature, camera e gesti).
- `scripts/main.gd` — schermate, interfaccia, online, salvataggi. `scripts/guida.gd` — tutorial e regolamento.
- `assets/dati/mappa.json` — grafo delle aree (adiacenze, isole, cornucopie, siti, sacerdotesse) ricavato dalle tessere del modulo con `tools/mappa/*.py` e `tools/prepara_mappa.py`.
- `tools/carte.py` — ricompone le carte in italiano; `tools/modelli.py` — converte i modelli OBJ del modulo in GLB; `tools/prepara_grafica.py` — dei, tabellone, segnalini.

## Prove

```
godot --headless --path . --script tests/sim.gd -- 4 3        # 3 partite fra IA con 4 fazioni
godot --headless --path . --script tests/ui_auto.gd -- 3 g    # partita completa usando l'interfaccia, con la guida
python3 tools/controlla_glifi.py                              # nessun carattere mancante nei font
```

## Pubblicazione

Solo su richiesta: Actions → *Pubblica* → *Run workflow*, oppure un commit con `[pubblica]` nel messaggio. La ludoteca privata su Cloudflare prende il pacchetto da GitHub da sola.
