---
name: meshy-6-lite
description: Usa Meshy 6 Lite nel browser per ricavare una mesh 3D gratuita e senza texture da una reference approvata; poi rifiniscila in Blender ed esportala in GLB per Godot o Alpha Sandbox. Usa la skill quando viene chiesto Meshy, non per generare texture.
---

# Meshy 6 Lite → Blender → Godot

## Prima di generare

- Prendi nome dell'asset, reference, destinazione e vincoli già dati. Per una tavola con più auto isola il solo veicolo richiesto, intero, con contorno leggibile e senza testo. Preferisci il tre quarti. Usa la reference esistente: non rigenerarla senza motivo.
- Usa il browser autorizzato dell'ambiente e il sito ufficiale https://www.meshy.ai/. Riusa un solo account Free dell'utente. Se manca la sessione, fai completare all'utente l'accesso o la registrazione nel browser autorizzato. Non raccogliere password o codici in chat o nel repo. Non usare caselle usa e getta per creare account a rotazione, né aggirare quote, paywall o verifiche.
- Prima di caricare reference private o non autorizzate per Meshy, chiedi il permesso. Non caricare file di progetto che non servono.
- Verifica nella UI che siano selezionabili **Meshy 6 Lite** e il download gratuito senza texture. Controlla il costo mostrato e se restano crediti e download. Non acquistare nulla e non ripiegare su Meshy 6, 7 o 3D Agent senza una nuova istruzione. Se browser, accesso o quota bloccano il flusso, fermati e indica il passaggio esatto. Se l'utente fornisce un GLB ottenuto normalmente, riprendi da Blender.

## Genera e scarica

1. Apri **Image to 3D** e carica la reference singola. Seleziona esattamente **Meshy 6 Lite**. Lascia disattivati Texture, Auto Texture e ogni passaggio di retexturing o rigging. Usa al massimo una generazione per asset salvo diversa istruzione; non rilanciare una generazione che potrebbe essere già partita.
2. Quando è pronto, ruota il modello e confronta frontale, profilo, retro e tre quarti con la reference. Per le auto controlla specialmente cofano, proporzioni, passaruota, calandra, fari e paraurti. Non spendere una quota di download su una mesh palesemente sbagliata. Segnala il difetto o correggilo in Blender se la base è comunque utile.
3. Scarica una sola volta in **GLB** senza texture, se disponibile. Non attivare la texture per migliorare l'anteprima: può rendere quel modello non scaricabile sul piano Free. Se GLB non è offerto ma OBJ è scaricabile gratuitamente, esporta OBJ e convertilo in Blender. Verifica che il download sia completo e che il file si apra. Un'anteprima nel browser non è un asset consegnato.

## Rifinisci e consegna

- Conserva separatamente l'originale. In Blender verifica scala, assi, orientamento, pivot, normali e geometria. Ripara i difetti e riduci i poligoni senza perdere silhouette. Per un'auto guidabile, separa le ruote dal corpo con pivot corretti; preserva gli agganci, la collisione e i parametri di guida del progetto se sostituisci un modello.
- Se servono texture, crea le UV e applica **ImageGen fuori da Meshy**. Per elementi unici, esporta layout UV e guida degli spigoli allineati; fornisci a ImageGen layout, guida e reference. Reimporta il risultato in Blender e controlla cuciture e deformazioni.
- Salva il .blend editabile e il .glb finale. Se il progetto è disponibile, importa in Godot e verifica scala, inquadratura e collisioni. Per un veicolo prova almeno sterzata e rotazione delle ruote. Riporta cosa hai testato e cosa no.
- Registra asset, modello usato, data, reference di origine e attribuzione Meshy nel file dei crediti del progetto. Per output Free, verifica i termini CC BY 4.0 e indica le modifiche apportate. Esempio: “Mesh base generata con Meshy 6 Lite (Meshy, CC BY 4.0), modificata per Alpha Sandbox in Blender.”
- Se devi fermarti, lascia un checkpoint con il nome dell'asset, l'ultima fase completata e, se presente, il file scaricato, così il task può ripartire senza consumare un'altra generazione.

Riferimenti ufficiali:
- Download sul piano Free: https://help.meshy.ai/it/articles/10421033-why-can-t-i-download-my-model
- Quota e licenza: https://help.meshy.ai/it/articles/15696428-what-is-included-on-the-free-plan
- CC BY 4.0: https://creativecommons.org/licenses/by/4.0/
