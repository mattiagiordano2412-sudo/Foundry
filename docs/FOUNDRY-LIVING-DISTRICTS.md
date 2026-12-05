# Quartieri vivi · prima versione giocabile

## Base recuperata
Riparte da codex/civilian-population (c6a1937): 400 residenti, 25 corridoi,
precedenza, reazioni a vista e rumore, urti, clacson e autodifesa.
Integra i 40 profili personalizzati di codex/foundry-civilian-style e la mappa
più le livree della build 24. Non modifica il prologo né i parametri di guida.

## Come funziona
- Tre fasce dell'orologio di gioco: mattina (06–12), pomeriggio/sera (12–22),
  notte (22–06). Un'ora simulata dura 45 secondi, e il gioco inizia alle 08:30.
  Questo passaggio cambia popolazione e routine, non l'illuminazione globale.
- Tutti i 400 ID sono mantenuti. I 25 luoghi hanno un ritmo distinto e
  priorità locali: consegne e uffici al mattino, passeggiata alla Marina e
  partite al campetto più presenti nel pomeriggio. Gli abitanti di alcuni
  luoghi vicini fanno commissioni fuori dalla zona di partenza.
- Un visitatore non duplica il residente e mantiene temperamento, salute e
  aspetto; si attiva solo quando non è già presente e in un punto nascosto.
  Chi è davanti alla camera o molto vicino resta in scena quando cambia l'ora.
  I corridoi sono verificati contro il terreno. Restano i limiti di 16
  personaggi attivi in mobile e 24 su desktop.
- Look, temperamento, andatura, pause e tempo di risposta contribuiscono alla
  varietà; i 40 profili d'autore restano distinti. Non tutti i 400 hanno un'IA
  scritta a mano o un dialogo esclusivo.
- Segnaletica a terra, inserti, griglie e indicazioni per attività reali
  completano i luoghi senza nuove collisioni. Auto, livree e funzioni del
  clacson convivono. Non è stato aggiunto traffico AI autonomo.

## Prove
Il workflow Foundry living districts review esporta confronto orario in
Pine Creek, Hood e Metropoli, copertura e budget, test del prologo, delle
reazioni e della flotta. La prova iPhone fisica è indipendente dai test Godot.
