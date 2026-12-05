# Metodo e soglia di qualità

1. Prima di fare aggiunte, riprodurre problemi e verificare ciò che esiste già. Riutilizzare lavoro buono invece di ricominciare a ogni sessione. Tenere un checkpoint con ramo, file, cosa è stato provato e passo seguente.
2. Generare reference quando aiutano, non come sostituto della scena. Fare anche confronti dalla stessa camera della build reale: a livello dei piedi, vicino e di fianco alle facciate, da entrambi i lati della strada, con e senza controluce. Verificare che il renderer di anteprima non perda i materiali o deformi le UV.
3. Variazioni architettoniche: controllare **più edifici adiacenti**, non i migliori esempi isolati. Rifiutare vetrate tagliate da bordo di muro, copertura, rientranza o balcone. Verificare anche fiancate e retro quando accessibili. Rifiutare ringhiere senza appoggio, dettagli senza funzione e tratti pedonali occupati da elementi sospesi.
4. Livello strada: testare percorsi completi a piedi e in auto con input touch simulati, da più zone e in orari diversi. Misurare persone vicine e quanti isolati occupano, non solo il totale. Riprendere NPC che camminano realmente e controllare contatto, attraversamenti e reazioni.
5. Il replay del prologo deve coprire la pressione prima del pickup, la guida, la discesa, il binario e lo sguardo indietro. Fare anche la prova ferma e un checkpoint.
6. L’IPA va verificata dopo l’export: versione e build, arm64, firma assente se l’utente la farà, ZIP integro, replay dal pack esatto. Dichiarare quando performance grafica, audio e installazione fisica non sono state provate. Le foto offline vanno chiamate render.
7. Ciclo di lavoro richiesto: analizza → migliora → guarda il risultato in gioco → critica → perfeziona → controlla cosa manca. Non fermarsi al primo test verde. Se una parte non arriva alla barra qualitativa, dirlo.

Riferimenti tecnici: `project.godot`; `scripts/prologue`; `scripts/civilians`; `scripts/island`; `scripts/hood`; test in `tests/`. Non scrivere su rami di altri lavori o sul ramo predefinito per errore.
