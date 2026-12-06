# Il carico delle Vele · Prova di missione

Sulla mappa unica di Unhinged, il **Retificio del Golfo** è il contatto, il **Deposito delle Vele** è il bersaglio e un varco sulla stessa riva è il punto di consegna. L'incarico usa le strutture e la geometria esistenti: nessuna seconda mappa, nessun edificio o tratto di asfalto aggiunto.

- Raggiungi il simbolo **INCARICO** al Porto. Usa il tasto **G** su desktop o il pulsante indicato sull'HUD su telefono, a piedi.
- Raggiungi il cartello **CARICO**, recupera la cassa e torna al **VARCO** entro 75 secondi. Il segnalino si sposta con l'obiettivo.
- La pausa congela il timer. Scadenza o ritorno al punto di rinascita fanno perdere la cassa ma non bloccano un nuovo tentativo. La missione completata non si riavvia da sola.
- Nessun collegamento canonico con il dopotreno finché non è definito: è una prova separata nel mondo aperto. Il sistema non include ancora archetipi di rapina diversi, salvataggi permanenti, inseguitori dedicati, mutanti o arrampicata.

Da riprovare con `godot --headless --path . --fixed-fps 60 --script tests/port_heist_test.gd -- --island-mobile --empty`. Il profilo mobile e l'input touch simulato non sono un collaudo fisico su iPhone.
