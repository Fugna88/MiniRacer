# MiniRacer

Prototipo **v0.1** di un gioco di corse in stile Mini4WD: macchinine elettriche osservabili, pista ad anello, grafica 2D pixel-art isometrica con sprite multi-angolo e ombre dinamiche.

Il giocatore **non guida**. Come nelle Mini4WD reali, si osserva la gara: contano setup, pista, caso seminato e tenuta in curva/rampa.

## Requisiti

- [Godot 4.3+](https://godotengine.org/download) (consigliato 4.x stabile; il progetto è stato verificato con Godot 4.8)
- PC, oppure export Android/iOS in seguito (renderer GL Compatibility)

## Come aprire e avviare

1. Installa Godot 4 e apri il Project Manager.
2. Scegli **Importa** e seleziona la cartella che contiene `project.godot`.
3. Apri il progetto e premi **F5** (o Play). La scena principale è `scenes/race.tscn`.

Da terminale:

```bash
godot --path . 
```

Verifica headless (se Godot è nel `PATH`):

```bash
godot --headless --path . -s res://tests/run_headless.gd
```

## Controlli del prototipo

La gara parte da sola dopo un breve countdown.

- Pulsanti HUD: **Bilanciata**, **Alta Velocità**, **Alta Stabilità**, **Riavvia**
- Tasti: `1` / `2` / `3` cambiano setup, `R` o Invio riavviano
- Su mobile usa i pulsanti in basso (layout adattivo)

Cambiando setup si riavvia subito la gara, così si vedono gli 8 parametri in azione. In pista ci sono anche le altre due configurazioni, per confrontare velocità e stabilità.

## Architettura

Separazione netta tra simulazione e presentazione, pensata per garage, negozi, overworld e multiplayer futuro.

```
data/                  JSON di pezzi, preset e pista
scripts/sim/           Simulazione deterministica (niente SceneTree)
scripts/data/          Catalogo: assembla i setup dai pezzi
scripts/presentation/  Proiezione isometrica, sprite, pista, HUD
scripts/game/          Ponte: timestep fisso, camera, input
scenes/race.tscn       Scena giocabile
tests/run_headless.gd  Check determinismo / fisica / pista
```

### Simulazione

- Classi `RefCounted`, indipendenti da nodi, rendering e `SceneTree`
- Passo fisso `1/60 s`
- RNG seminato (`SeededRng`)
- Input di gara serializzabile: `RaceConfig` = `{ track_id, seed, setups[] }`
- Stesso seed + stessi setup = stessa gara (utile per lockstep / replay)

La presentazione legge solo snapshot (`posizione`, heading, batteria, stabilità, fuori pista) e interpola. Camera, sprite e HUD non modificano la fisica.

### Dati

I pezzi stanno in `data/parts.json` (motori, telai, gomme, rulli, rapporti, batterie).  
I preset in `data/presets.json` scelgono un pezzo per slot.  
`Catalog.assemble_setup()` produce gli **8 attributi** usati dalla simulazione.  
La pista è in `data/tracks/loop_v01.json` (rettilinei, curve, rampa).

In futuro un garage o un match multiplayer possono scambiarsi setup + seed senza toccare il renderer.

## Gli 8 parametri

| Parametro | Ruolo in gara |
|---|---|
| **Potenza motore** | Velocità massima. Più potenza = più veloce, più consumo e più rischio in curva/rampa. |
| **Accelerazione** | Quanto in fretta si raggiunge la velocità. Conta in uscita di curva e dopo un fuori pista. |
| **Peso** | Più peso = accelerazione più lenta, ma più inerzia e stabilità. |
| **Gomme** | Grip. Alzano il limite di tenuta in curva. |
| **Rulli** | Guidano la macchina sulle sponde. Migliorano la stabilità in curva e riducono il rischio di deragliamento. |
| **Telaio** | Stabilità generale, recupero dopo le sollecitazioni, tenuta sul dosso. |
| **Rapporti** | Trade-off: rapporti lunghi privilegiano la velocità massima, corti l'accelerazione. |
| **Batteria** | Erogazione iniziale e durata. Durante i giri si scarica: calano velocità e accelerazione. |

### Fuori pista

In curva la simulazione confronta la domanda (`velocità² × curvatura`) con la capacità data da gomme, rulli, telaio, peso e banking.  
Sulla rampa contano velocità, pendenza, telaio e peso.  
Se la stabilità crolla, lo scostamento laterale supera la sede, oppure scatta il rischio seminato, la macchina **esce di pista**, perde tempo e rientra.

Preset del prototipo:

- **Bilanciata**: compromesso per chiudere i 3 giri
- **Alta Velocità**: più punta e rapporti lunghi, meno tenuta
- **Alta Stabilità**: più grip, rulli e telaio, meno velocità

## Presentazione v0.1

- Pista logica in 3D (anello chiuso con rampa) proiettata in 2D isometrica
- Sprite pixel-art della macchina generati a runtime su **16 angoli** (nessun asset mancante)
- Ombra a terra: resta sul piano mentre la macchina sale sulla rampa
- Camera isometrica centrata sulla macchina del giocatore
- HUD: giro, velocità, tempo, batteria, stabilità / fuori pista, setup

## Note

Questo è un prototipo di loop di gara, non ancora garage, negozi, storia o netcode. L'architettura è già pronta per innestarli.
