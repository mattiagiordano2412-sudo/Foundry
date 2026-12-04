# UNHINGED v5 | Quartieri e collegamenti

Questa revisione parte dalla build v5 già ampliata. Mantiene il contorno, le quote del terreno, la posizione dei quartieri e la geometria dei nove tracciati principali. Aggiunge 19 strade locali con curve, fronti sfalsati, corti, verande e soglie. Le strade interne si innestano sulle esistenti e i rami brevi si chiudono con uno spazio di volta. I quartieri hanno più tipi di edificio e di lotto. Le fasce fra gli insediamenti comprendono boschetti, bordi rocciosi, cura dei raccordi, marciapiedi e arredi.

## Misure della scena

| Misura | Versione di partenza | Revisione |
| --- | ---: | ---: |
| Edifici registrati a preset mobile | 940 | 1.213 |
| Gruppi di dettagli registrati a preset mobile | 963 | 1.236 |
| Punti con almeno un edificio o una struttura a lato della strada | 449 su 518 | 494 su 518 |
| Punti con almeno un elemento edificato per ciascun lato della strada | 238 su 518 | 445 su 518 |
| Lunghezza delle mezzerie registrate | 31,352 km | 41,381 km |
| Terreno connesso campionato a reticolo da 8 m | circa 7,98 km² | circa 7,84 km² |

Il controllo dei margini usa i centri di edifici e strutture registrati entro 60 m, con proiezione laterale di almeno 7 m. I 518 campioni sono identici nelle due build. La metrica misura la presenza di elementi ai lati e va letta insieme alle fotografie a quota giocatore, che mostrano visibilità, dislivelli e dettaglio. Le coordinate dei nove tracciati principali producono lo stesso hash SHA-256 nelle due build. L’area percorribile stimata esclude anche celle occupate da edifici. Il rilievo fisico campionato e la superficie totale dell’isola sono misure distinte.

## Revisione delle immagini

I confronti dei collegamenti mostrano nove posizioni fisse a quota giocatore. Le differenze più leggibili sono i fronti vicini e i marciapiedi fra porto e città, i nuovi edifici e alberi sulla salita tra lido e aerodromo e le facciate che incorniciano l’arrivo in marina. In valle si leggono meglio i bordi della strada e le strutture industriali, con intervalli ancora ampi fra gli edifici. In aerea restano riconoscibili le griglie del nucleo downtown e della marina, accanto ai nuovi tracciati curvi e ai blocchi con corte.

Le sei scene principali sono verificate anche contro le reference originali. Nel vicolo si leggono murale a sinistra, segni d’uso nel piazzale e furgone a destra. Nel bosco il sentiero entra in campo davanti al ponte e la cascata è visibile sul fondo. Il porto conserva una prua più piccola in campo e l’aerodromo ha un piazzale più semplice. La piazza ha meno facciate articolate e il faro del lido resta lontano. La densità e la qualità della tavola aerea sono ancora superiori, in particolare lungo i grandi versanti e nei quartieri di transizione.

## Prove

Le prove della scena con preset mobile percorrono centro–porto, lido–aerodromo e valle–costa. Verificano la flotta, le transizioni dei veicoli, la piazza, il vicolo, la spiaggia e i ponti del bosco. Il PCK viene avviato anche fuori dal repository sotto Godot 4.7.2 su Linux. Il file scaricabile include il runtime per Windows x64, la cui esecuzione resta da verificare su Windows.

Il benchmark con preset mobile è eseguito in Linux con rendering software. I 30 fps su iPhone restano da verificare su hardware reale. I crediti per gli asset sono riportati nella [scheda licenze](../assets/island_packs/SOURCES.md).

```bash
godot --path .
godot --headless --path . --fixed-fps 60 --script tests/unhinged_region_test.gd -- --island-mobile
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --script tools/validation/review_unhinged_corridors.gd -- /cartella/assoluta/collegamenti
```
