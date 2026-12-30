# Editor layout UI

L’editor è pubblicato insieme al gioco:

**https://fugna88.github.io/MiniRacer/editor/**

## Come modificare il layout

1. Apri l’editor dal telefono o dal PC.
2. Scegli la schermata e l’orientamento (orizzontale 16:9 o verticale 9:16).
3. Trascina o ridimensiona gli elementi, oppure inserisci X/Y/larghezza/altezza, layer Z e dimensione font.
4. Per l’ordine di sovrapposizione usa **Su di uno**, **Giù di uno**, **In primo piano** e **In fondo**. Il pannello **Livelli** elenca gli elementi dallo strato più alto: tocca una riga per selezionare anche ciò che è coperto.
5. Premi **Scarica ui_layout.json**. Ogni riordino entra in **Annulla** e **Ripristina tutto** riporta i layer originali.

## Come pubblicare la modifica

1. Dall’app GitHub su Android apri il repository MiniRacer.
2. Entra in `data/ui_layout.json` e carica il file appena scaricato, sovrascrivendo quello esistente.
3. Attendi il workflow **Deploy Web to GitHub Pages**.
4. Ricarica il gioco: il nuovo layout è online.

Lo screenshot di riferimento resta solo nel browser e non viene caricato da nessuna parte.
