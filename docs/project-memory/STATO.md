# Stato e continuità

Aggiornato il 5 dicembre 2026. Godot 4.7.2, renderer Compatibility, progetto Alpha Sandbox / Foundry. Il nome definitivo del gioco non è deciso. GitHub: `mattiagiordano2412-sudo/Foundry`.

## Base verificata
- **0.7.5 / build 33**, sorgente `55cc30afbf5ef580eb5dc56c3f050430e61f2e9a`, ramo `codex/foundry-pursuit-and-streets`. IPA non firmata consegnata. Mantiene mappa unica, rotazione orizzontale nei due versi, prologo alla ferrovia, pedoni distribuiti e otto famiglie di edifici.
- **0.7.6 / build 34**, sorgente `5648388c37cb0d877b01318723263e7bd20fcaf9`, ramo `codex/foundry-facades`: revisione delle finestre e delle palette, con questa cartella di memoria.
- **0.7.7 / build 35**: meteo dinamico sulla mappa unica, con pausa che mostra condizioni e previsione. Non sostituisce la luce della scena introduttiva.
- **0.7.8 / build 36**: primo giro di revisione a livello strada, [diario delle ispezioni](../FOUNDRY-STREET-QA.md). Ramo di lavoro `codex/foundry-street-polish`; seguiranno ulteriori passaggi.
- Il giocatore firma e installa l’IPA da sé: pubblicare il file IPA diretto, non chiedergli di estrarre uno ZIP. Specificare se sono stati verificati solo il pacchetto e i replay oppure anche l’installazione fisica. Non confondere i rami con quello predefinito.
- La build 33 ha superato i replay Godot di prologo, inseguimento a veicolo fermo, NPC, percorsi, architettura e rotazione. Mantiene 400 residenti persistenti e limite mobile di 16 corpi attivi. Questi risultati non provano il framerate sul dispositivo.

## Riprendere il lavoro
1. Leggere il feedback più recente e [FEEDBACK-APERTO.md](FEEDBACK-APERTO.md).
2. Partire dalla build indicata, preservare gli altri rami e controllare il confronto con l’ultima build consegnata.
3. Prima di chiudere: aggiornare questa pagina e il feedback con cosa è cambiato e quali verifiche mancano.

Vedi anche [recap della build 33](../FOUNDRY-BUILD33-REVIEW.md) e [allineamento del prologo all’alba](../FOUNDRY-PROLOGUE-DAWN.md).
