---
name: ipa
description: Crea e consegna una IPA iOS di Foundry dal commit remoto esatto usando il workflow GitHub Actions. Usa questa skill quando l'utente invoca $ipa o chiede una build IPA del gioco.
---

# Creare una IPA di Foundry

Leggi `../../foundry-release.md` rispetto a questo file. Usa il repository e il workflow indicati lì. Prendi il ramo di riferimento salvo indicazione esplicita dell'utente. Interpreta `$ipa` senza argomenti come richiesta di una IPA firmata per iPhone e `$ipa non firmata` come richiesta di un pacchetto senza firma.

1. Verifica che il riferimento esista su GitHub, risolvi lo SHA completo e tienilo come riferimento della build. Se l'utente chiede di includere modifiche locali ancora assenti da GitHub, integrale e pubblicale con il flusso di `$merge` quando autorizzato. Su Linux usa il workflow macOS del repository.
2. Prima del dispatch, leggi i run esistenti per quel workflow e quello SHA. Se esiste già un artefatto disponibile con il tipo di firma richiesto per lo stesso SHA, puoi consegnarlo direttamente. Altrimenti registra i run esistenti e avvia `gh workflow run ios.yml --repo OWNER/REPO --ref REF -f signed=true`, usando `signed=false` per una build esplicitamente non firmata.
3. Usa l'ID del dispatch se GitHub lo restituisce. Altrimenti cerca con `gh run list --workflow ios.yml --branch REF --commit SHA --event workflow_dispatch --json databaseId,headBranch,headSha,createdAt,status,conclusion,url` e identifica il nuovo ID rispetto a quelli già presenti. Controlla che l'ID corrisponda allo SHA previsto. Se il ramo avanza durante il dispatch, ricontrolla il riferimento e risolvi il disallineamento prima di consegnare una build. Se più run restano indistinguibili, segnala l'ambiguità.
4. Monitora il run identificato fino all'esito. In caso di errore, leggi i log del job fallito e correggi gli impedimenti recuperabili entro la richiesta. Se la firma Apple o l'accesso a GitHub bloccano la build, spiega il requisito specifico mancante. Una build richiesta firmata va consegnata solo con la firma prevista.
5. Dopo il successo, usa `gh run download RUN_ID --repo OWNER/REPO --name Pine-Creek-iPhone-signed --dir DIR` o il nome `Pine-Creek-iPhone-unsigned` secondo la richiesta. Controlla che il file `.ipa` si apra come ZIP e contenga `Payload/*.app/Info.plist`. Riporta il link al file scaricabile e al run, il ramo, lo SHA e lo stato della firma. Il workflow conserva l'artefatto per 14 giorni.
