# MiniRacer

Prototipo **Block 6** di un gioco di corse in stile Mini4WD: menu pre-gara **Scegli Auto → Scegli Pista → Officina / Gara**, poi gara osservabile a **4 macchine** su **ovale puro a 4 corsie**, con cambio corsia a ponte, dossi, parabolica sopraelevata, salti selettivi, settori, officina e **Tipo Telaio**. Grafica 2D pixel-art isometrica, sprite multi-angolo e ombre dinamiche.

Il giocatore **non guida**. Come nelle Mini4WD reali, si osserva la gara: contano setup, telaio, pista, caso seminato e tenuta in curva/dosso/rampa.

## Requisiti

- [Godot 4.3+](https://godotengine.org/download) (consigliato 4.x stabile; il progetto è stato verificato con Godot 4.8)
- PC, browser (versione web), oppure export Android/iOS in seguito (renderer GL Compatibility)

## Come aprire e avviare

1. Installa Godot 4 e apri il Project Manager.
2. Scegli **Importa** e seleziona la cartella che contiene `project.godot`.
3. Apri il progetto e premi **F5** (o Play). La scena principale è `scenes/game.tscn`.

Da terminale:

```bash
godot --path .
```

Verifica headless (se Godot è nel `PATH`):

```bash
godot --headless --path . -s res://tests/run_headless.gd
```

## Gioca nel browser

La versione web è pubblicata su GitHub Pages:

**https://fugna88.github.io/MiniRacer/**

Si apre da PC e da smartphone. Sul telefono usa i pulsanti **Setup / Officina** e **Riavvia**.

### Prima pubblicazione (una tantum)

GitHub Pages gratuito richiede un repository **pubblico**.

1. Apri il repository su GitHub.
2. Vai in **Settings → Pages**.
3. In **Build and deployment**, imposta **Source** su **GitHub Actions**.
4. Fai merge su `main`, oppure apri **Actions** e lancia a mano il workflow **Deploy Web to GitHub Pages**.
5. Quando il workflow è verde, il gioco è online all’indirizzo sopra.

Da quel momento ogni push su `main` riesporta il gioco e aggiorna la pagina.

## Controlli

All'avvio si apre il flusso pre-gara in italiano:

1. **Scegli Auto**: 9 vetture HD (solo in questo menu). Ogni modello preimposta un **Tipo Telaio**, ancora modificabile in officina.
2. **Scegli Pista**: 4 circuiti giocabili — **Ovale Mini4WD — Blocco 5**, **Pista 01 — Facile**, **Pista 02 — Media**, **Pista 03 — Difficile**.
3. **Officina / Gara**: configuratore e simulatore esistenti. **Cambia Auto/Pista** (o **Menu** in verticale) torna alla selezione.

La gara parte da sola dopo un breve countdown. In pista ci sono **4 macchine**: la tua, configurabile dall'officina, e 3 avversarie con upgrade e telaio casuali. In gara restano gli sprite generici Mini4WD, non le foto HD del menu.

- Pulsante **Setup / Officina**: apre il pannello comprimibile (PC e mobile)
- Pulsante **HUD: Orizz.** / **HUD: Vert.**: passa dal layout orizzontale (monitor PC) a quello verticale (telefono in portrait), anche nei menu
- Pulsante **Cambia Auto/Pista**: torna a Scegli Auto / Scegli Pista
- **Tipo Telaio**: Posteriore RWD, Posteriore 4WD, Anteriore FWD, Anteriore 4WD
- Per ciascuna delle 8 categorie: `Stock / V1 / V2 / V3 / Estrema`
- Ogni cambio aggiorna le statistiche e **riavvia subito** la gara
- **Riavvia**, tasto `R` o Invio: nuova gara, avversari ri-estratti dal seed
- Minimappa in basso a destra: ovale visto dall'alto, ponte del cambio corsia, dossi, parabolica e **4 pallini** colorati

Il pannello mostra le statistiche aggregate: **Vel**, **Acc**, **Grip**, **Stab**, **Risk %**, **Totale CR**.  
L'HUD mostra **Giro**, **Settore X/4**, **Pos: N° / 4**, velocità, tempo, batteria e stabilità.

## Architettura

Separazione netta tra simulazione e presentazione, pensata per garage, negozi, overworld e multiplayer futuro.

```
data/                  JSON di pezzi, telai, loadout, catalogo 9 auto e menu piste
assets/cars/menu/      9 immagini HD usate solo in Scegli Auto (e miniatura in officina)
scripts/sim/           Simulazione deterministica (niente SceneTree)
scripts/data/          Catalogo: assembla Vel/Acc/Grip/Stab/Risk, Tipo Telaio, auto e piste
scripts/presentation/  Proiezione isometrica, sprite, pista, HUD/officina, menu selezione
scripts/game/          Flusso pre-gara, timestep fisso, camera ravvicinata, input
scenes/game.tscn       Scena principale: Scegli Auto → Scegli Pista → Officina / Gara
scenes/race.tscn       Simulatore di gara
tests/run_headless.gd  Check determinismo / fisica / pista / setup / 4 auto / cataloghi Block 6
```

### Simulazione

- Classi `RefCounted`, indipendenti da nodi, rendering e `SceneTree`
- Passo fisso `1/60 s`
- RNG seminato (`SeededRng`)
- Input di gara serializzabile: `RaceConfig` = `{ track_id, seed, setups[], player_lane, lanes[] }`
- Stesso seed + stesso setup = stessa gara (utile per lockstep / replay)

La presentazione legge solo snapshot (`posizione`, heading, batteria, stabilità, ponte/sottopasso, salto, dosso, parabolica, fuori pista, settore, posizione) e interpola. Camera, sprite e HUD non modificano la fisica.

### Dati

I pezzi stanno in `data/parts.json`: **8 categorie × 4 tier**, più l'opzione **Stock** a bonus zero.  
I 4 telai stanno in `data/layouts.json`.  
Il loadout iniziale è in `data/loadout.json` (tutto Stock, telaio Posteriore 4WD).  
`Catalog.assemble_setup()` somma i bonus e applica il Tipo Telaio.  
Le 9 vetture del menu stanno in `data/cars.json`: nome, categoria motore, immagine HD e Tipo Telaio predefinito.  
Il menu piste sta in `data/track_menu.json`: aggiungere un circuito giocabile significa abilitare una voce e il relativo JSON.  
Gli avversari ricevono un loadout casuale `Stock…Estrema` e un telaio casuale, riestratti a ogni riavvio dal seed di gara.  
Le piste stanno in `data/tracks/`: ovale Block 5 più Pista 01/02/03. Sono preset dati, senza toccare il motore fisico per aggiungere altri circuiti.

## Pista

Il menu propone 4 circuiti giocabili a **4 corsie**: l'ovale Block 5 e tre piste di difficoltà crescente (Facile, Media, Difficile). L'ovale resta il preset base:

Ovale puro a **4 corsie**: due rettilinei paralleli e due curve a 180°.

- Spondine esterne e muretti divisori tra tutte le corsie
- **Rettilineo di partenza**: 2 dossi in sequenza, lontani dal traguardo
- **Curva piatta** a un'estremità e **parabolica sopraelevata** all'altra
- **Cambio corsia** sul rettilineo opposto: la corsia interna (Lane 0) sale su un ponte graduale, attraversa in diagonale le altre 3 corsie e scende in Lane 3; le corsie a terra scalano `3→2`, `2→1`, `1→0`
- Ogni passaggio sul traguardo avanza un **Settore**; 4 settori (tutte le corsie, `0→3→2→1→0`) fanno **1 Giro**
- Occlusione isometrica: in sottopasso il ponte diagonale copre la macchina; sul ponte la macchina sta sopra l'impalcato
- Ombre: la macchina proietta l'ombra sul piano percorso; in salto l'ombra resta a terra e si stacca dalla carrozzeria

La macchina è in scala Mini4WD rispetto alla corsia, con spazio libero verso le spondine. La camera isometrica resta centrata sulla macchina del giocatore.

## Setup: 8 categorie + Tipo Telaio

Ogni pezzo modifica le statistiche aggregate. Stock = nessun bonus, così si può partire dalla macchina base e salire fino a Estrema.

| Categoria | Effetto tipico |
|---|---|
| **Motore** | Alza Vel e Acc, aumenta Risk |
| **Rapporti** | Trade-off Vel / Acc |
| **Trasmissione** | Vel e Acc più efficienti |
| **Gomme & Ruote** | Grip, con effetti su Vel/Acc/Risk |
| **Telaio & Rigidità** | Stabilità, meno Risk, attutisce gli atterraggi |
| **Rulli & Guide** | Tenuta sulle spondine, più Stab |
| **Batteria** | Vel/Acc, più Risk sui pack estremi |
| **Aero & Pesi** | Grip, Stab, deportanza (`g_eff`) e Risk in calo |

| Tipo Telaio | Carattere |
|---|---|
| **Posteriore RWD** | Più punta in rettilineo, posteriore nervoso, muso più leggero su ponte e dossi |
| **Posteriore 4WD** | Buona accelerazione e trazione in uscita, un po' più di attrito della 2WD |
| **Anteriore FWD** | Muso piantato su ponte/dossi, ingresso curva stabile, lancio più debole |
| **Anteriore 4WD** | Massima tenuta su salti/dossi e in curva, lieve penalità di punta |

### Come le statistiche guidano la fisica

| Stat | Ruolo in gara |
|---|---|
| **Vel** | Velocità massima |
| **Acc** | Quanto in fretta si raggiunge la punta |
| **Grip** | Tenuta in curva |
| **Stab** | Recupero, rampa/ponte, resistenza al deragliamento |
| **Risk %** | Probabilità di fuori pista su curve veloci, atterraggi e zona critica |
| **Downforce** | Alza `g_eff` e riduce i salti in cresta |
| **Tipo Telaio** | Massa, ripartizione, trazione, attrito e tendenza al salto |

In curva la simulazione confronta la domanda (`velocità² × curvatura`) con la capacità data da Grip, Stab, telaio e banking. La parabolica alza la tenuta e la velocità sostenibile rispetto alla curva piatta.  
Stock, V1 e V2 restano piantati. Solo i setup veloci V3 / Estrema possono fare un **salto breve** in cresta al ponte o sui dossi.  
In volo conta l'offset laterale rispetto alla corsia: dentro = atterraggio, sul bordo = rischio seminato, oltre la spondina = **Course Out**.  
Fuori pista: penalità di **1.0 s** ferma sul punto di uscita, poi ripartenza da `v = 0`.  
Usciti da curva o atterrati, la stabilità aspetta **~0.35 s** e poi risale rapidamente al 100%.

La batteria si scarica durante i giri: calano velocità e accelerazione. Setup più spinti consumano di più.

## Presentazione

- Pista logica 3D a 4 corsie proiettata in 2D isometrica
- Layer separati per suolo, ombra del ponte e impalcato diagonale, per l'occlusione al crossover
- Dossi con shading/strisce rialzate; parabolica con corsia esterna più alta e sprite leggermente inclinati
- Sprite pixel-art delle macchine generati a runtime su **16 angoli**
- Ombra sul piano corrente; in `SALTO` la macchina si alza e l'ombra resta sotto
- HUD: Giro, Settore X/4, Posizione, velocità, tempo, batteria, stabilità, stato (`SALTO`, `ATTERRAGGIO`, `FUORI PISTA`, Sottopasso, Ponte, Dosso, Parabolica)
- Layout HUD orizzontale o verticale, minimappa top-down in basso a destra con 4 pallini
- Pista e sfondo minimappa statici: niente `queue_redraw()` a ogni frame; geometria precalcolata e pallini separati

## Note

Questo è il Block 6: selezione vettura e pista prima dell'officina, catalogo dati per 9 auto HD e slot modulari futuri. Il loop di gara resta quello del Block 5. Garage persistente, negozi, storia e netcode restano per i blocchi successivi.
