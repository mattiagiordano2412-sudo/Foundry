# Foundry 0.9.12 (iOS build 60): difetti confermati dell'audit

- **Vegetazione:** i punti dell'audit con radice dentro un volume di fabbricato vengono controllati dopo che sono stati costruiti anche i fronti manuali. L'albero viene ricollocato intero, alla quota del suolo, senza cambiare specie/scala. Edifici, strade, percorsi registrati, altri alberi e acqua limitano la ricollocazione. Se non c'è una posizione valida non viene eliminato. Il selettore opera sulle coordinate dell'audit, non risemina la mappa.
- **Marina:** superficie continua al raccordo tra la passeggiata e la piazza della Terrazza delle Barche. La nuova superficie ha la stessa elevazione continua per tutte le tessere e conserva l'aiuola sotto la torre, i percorsi preesistenti e la viabilità. Chiome della torre e della veleria spostate fuori dalle rispettive strutture.
- **Valle ed Est:** cemento fra il fronte costruito e il marciapiede del raccordo nella Valle, e attorno al fianco e al retro del fronte a est con la parete prima attraversata dalla chioma. Le superfici seguono le quote locali e non invadono la carreggiata.

Lo scanner della 59 conta candidati, non bug tutti confermati. Questo giro corregge i riscontri visivi e i conflitti di vegetazione selezionati a partire dalle coordinate dell'audit, non trasforma in cemento i cortili e i suoli naturali soltanto perché compaiono nel CSV.

Ripetere `tests/audit_ground_fix_test.gd` e `tests/marina_cordai_test.gd` con `--island-mobile`, insieme alle prove della mappa unica e del prologo. Il pacchetto è non firmato; resa e prestazioni su iPhone fisico non sono ancora misurate.
