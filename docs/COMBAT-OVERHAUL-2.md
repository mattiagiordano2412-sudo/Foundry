# Alpha 0.5.0 · Combat Overhaul 2.0

Nel pannello **Admin → IA e fazioni → Spawn**, **Spawn All Types** crea un esemplare di ogni profilo disponibile, inclusi Training Dummy e Guard armato. Ogni profilo mantiene la fazione predefinita. Il gioco riserva una posizione libera per ciascun nemico e crea il gruppo nello stesso tick. Se manca spazio o il limite è troppo basso, il gruppo rimane invariato.

Durante admin e pausa, Godot inoltra il touch ai controlli e ai popup nativi. Aprire il pannello cancella i comandi di gameplay in coda e libera joystick, visuale e attacchi. Chiudere il pannello restituisce il controllo anche se un dito era ancora premuto.

## Sprint e salto

Con **Corsa** attiva e stick avanti, il personaggio accelera fino a **6,10 m/s** su due gambe. Il ferale richiede **1,30 s** consecutivi sopra **5,65 m/s** e una direzione compatibile. Le pose di caricamento e discesa del busto preparano gli appoggi anteriori. Il ciclo di galoppo alterna raccolta, spinta e sospensione animata. Il controller raggiunge **10,60 m/s** senza impulsi verticali ripetuti.

Il salto usa la componente verticale della velocità e conserva la spinta orizzontale. Con l’input mantenuto, la fase aerea ferale porta direttamente all’atterraggio ferale. Accanto a un muro, la velocità effettiva riduce la trazione e un arresto azzera il ferale. [Video prima e dopo a 1× e 0,5×](previews/overhaul2/sprint-prima-dopo.mp4)

Nel confronto registrato con gli stessi input, la velocità scendeva da **5,85 a 4,85 m/s** durante salto e atterraggio nella 0.4.1. Nella 0.5.0 rimane circa **10,60 m/s** sul rettilineo. Il test indipendente ha completato **100** ripetizioni, con **100%** di velocità orizzontale al primo tick di volo, e ha verificato il passaggio contro il muro.

## Combattimento e laboratorio

- **Attacco** e **Pesante** sono indipendenti. Il clic destro seleziona Pesante su desktop. Gli artigli cambiano entrambi i comandi. Il buffer conserva una sola richiesta e il grafo vincola il prossimo colpo.
- Il catalogo comprende 36 attacchi. Aggiunti calci con contatto del piede, pesanti supplementari a terra, due pesanti aerei e quattro attacchi ferali. Due colpi aerei possono concatenarsi con l’input appropriato finché la traiettoria lo consente. Impatto, ragdoll e danno localizzato seguono i contatti swept.
- Il Combat Animation Lab mantiene la selezione delle clip e include riproduzione delle otto sequenze L/H per modalità, cronologia della fase attiva, pausa, singolo tick, scheletro, appoggi e lettura delle velocità. Le regolazioni del Lab agiscono sulla sessione corrente.

## Verifiche

- Suite admin su viewport orizzontale con eventi `InputEventScreenTouch` elaborati da Godot, incluse selezione popup, multitouch, pausa, riapertura, pressione interrotta da F1, spawn con ostacolo e limite. Tasti desktop F1 ed Esc verificati sullo stesso flusso.
- Suite di combattimento con otto pattern L/H in entrambi i moveset, quattro partenze ferali, contatto, cambio artigli e ritorno al controllo. Griglia di contatto ripetuta su 15 punti per attacco, con almeno un contatto valido per ciascuna delle 36 mosse.
- Suite sandbox, IA e sprint. Import ed esportazione dei sorgenti Blender verificati. Il GLB del protagonista contiene 110 clip distinte, il modello nemico 93.

Le prove mobile sono emulazioni Godot su Linux. Resa, input fisico e prestazioni richiedono un passaggio su dispositivi Android e iOS. Le varianti specializzate degli artigli in aria e l’intera libreria di curve, urti e atterraggi contestuali descritta nella specifica restano aperte. Le riprese di confronto di questa consegna mostrano lo sprint di profilo. L’archivio della 0.4.1 rimane il punto di rollback.

## Materiale di riferimento

- L’integrazione fra posa e gameplay del talk Insomniac e le traiettorie leggibili in Sifu hanno guidato le finestre di contatto e la distinzione di ritmo fra leggero e pesante. [Insomniac, GDC](https://www.gdcvault.com/play/1025971/The-Animation-of-Marvel-s) · [Sifu, PlayStation Blog](https://blog.playstation.com/2021/11/18/how-sifus-kung-fu-combat-works/)
- Il feedback di God of War e gli aggiornamenti di Gang Beasts hanno orientato il fermo locale all’impatto e la conservazione del contatto geometrico durante la reazione. [God of War, PlayStation Blog](https://blog.playstation.com/2022/10/04/game-developers-explain-what-makes-god-of-war-2018s-combat-tick/) · [Boneloaf](https://gangbeasts.game/posts/)
- Da Arkham Knight ho ripreso il trasferimento intenzionale verso un altro bersaglio. Da Devil May Cry ho ripreso la distinzione fra opzioni di combo a terra e in aria. [Guida FreeFlow](https://primagames.com/eguides/batman-arkham-knight-eguide/story-mode/chapter-1-its-going-to-be-a-long-night) · [Intervista Capcom](https://blog.playstation.com/2019/03/08/old-dante-new-tricks-capcom-talks-devil-may-cry-5-out-today-on-ps4/)
- La documentazione di Godot distingue velocità richiesta, spostamento reale e velocità risultante dalle collisioni. Lo sprint usa questa distinzione per caricare la transizione e conservare la velocità al salto. [CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html)
