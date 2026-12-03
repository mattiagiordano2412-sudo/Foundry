# Hit Feel in Foundry 0.6.0 beta 4

Danno, reazione e feedback partono dal primo contatto dello sweep con la hurtbox. L'hitstop ferma il movimento e la posa di protagonista e bersaglio, mentre la simulazione dell'arena continua. L'input viene raccolto anche durante il fermo. Le finestre del catalogo continuano a determinare quali colpi possono concatenarsi.

Il gruppo **Feedback** in `scripts/tuning.gd` permette di regolare hitstop, knockback, camera, segnale audio, flash, frammenti e scie. La modalità a basso consumo limita frammenti e scie. Rage e Focus mantengono le proprie regole e si possono usare anche durante le ondate.

La scena di avvio resta Pine Creek + Hood. Il menu Admin ripristina i comandi **Avvia / riavvia ondate** e **Ferma ondate**. Le mappe usano il proprio punto di partenza se non c'è spazio per un avversario vicino al protagonista.
