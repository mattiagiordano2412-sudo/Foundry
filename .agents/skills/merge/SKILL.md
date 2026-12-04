---
name: merge
description: Integra nel ramo di riferimento aggiornato di Foundry le modifiche degli agenti, verifica il gioco e pubblica il risultato. Usa questa skill quando l'utente invoca $merge o chiede di unire i lavori sul gioco.
---

# Integrare le modifiche di Foundry

Leggi `../../foundry-release.md` rispetto a questo file. Usa il repository, il remote e il ramo indicati lì. Se il checkout aperto è su una versione precedente, parti comunque dal commit remoto aggiornato del ramo di riferimento.

1. Verifica il remote e il working tree. Aggiorna i riferimenti dei rami Git e cerca le PR aperte con `gh pr list --state open`. Se l'utente ha dato rami o PR precisi, verifica quelli. Altrimenti controlla le PR destinate alla versione corrente e i rami di lavoro attivi di Foundry. Confronta commit e file con la base. Cerca anche i lavori locali non pubblicati e includili solo se il loro contenuto e la loro destinazione corrispondono alla richiesta.
2. Crea un worktree o un checkout separato dal commit remoto verificato. Integra i cambiamenti pertinenti alla beta corrente, una fonte alla volta. Se una fonte deriva da una beta precedente, individua il singolo cambiamento e applicalo alla base corrente, preservando asset, mappe e meccaniche già aggiornati. Salta commit già presenti o equivalenti. Se un conflitto ammette più esiti di gioco e gli appunti non chiariscono quale sia voluto, lascia sospesa quella modifica e continua con quelle indipendenti.
3. Controlla il diff finale e avvia l'import di Godot. Esegui `tests/hood_route_test.gd`, `tests/forest_town_test.gd` e i test pertinenti alle aree toccate. Se sono coinvolti il personaggio o il combattimento, esegui anche `tests/combat_overhaul_test.gd`. Usa le modalità documentate nel repository. Verifica che il commit finale discenda dalla base iniziale e conserva gli asset e la scena iniziale della beta quando il lavoro richiesto li lascia invariati.
4. Quando le verifiche passano, aggiorna il ramo di riferimento su GitHub con un push fast-forward. Se il ramo è avanzato nel frattempo, rifai l'integrazione sul nuovo commit remoto e ripeti i controlli. In caso di impedimento al push, conserva il risultato locale e indica il commit e la causa.
5. Riporta ramo e SHA, modifiche integrate, eventuali lavori rimasti fuori con il motivo e verifiche eseguite. Se tutte le modifiche erano già presenti, riporta il commit remoto confermato.
