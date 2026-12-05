# Foundry · Ciclo giorno-notte
Le scene di esplorazione riusano l'orologio dei civili (45 secondi reali per
ora, 18 minuti per 24 ore). Parte dalle 08:30 in una nuova sessione, si ferma
in pausa e continua quando si cambia mappa nella stessa sessione. Muove la
luce principale e miscela panorama, colore ambiente, foschia e ombre. Il
prologo mantiene la luce narrativa. Nessun download o account in gioco.

I panorami da 2048 × 1024 sono ricavati dagli HDRI di Poly Haven, convertiti
in sRGB e corretti sotto l'orizzonte per non mostrare paesaggi fotografici.
La sfumatura usa al massimo due campioni del panorama. La cubemap di luce
è ridotta sul profilo mobile. I lampioni registrati e le luci del distributore
usano un pool con massimo 4 luci locali in mobile (7 su desktop), senza
ombre per queste sorgenti puntuali.

## Crediti dei panorami
Tutti gli asset originali sono [CC0](https://polyhaven.com/license).
- [Qwantani Sunrise (Pure Sky)](https://polyhaven.com/a/qwantani_sunrise_puresky) · Greg Zaal, Jarod Guest.
- [Kloppenheim 03 (Pure Sky)](https://polyhaven.com/a/kloppenheim_03_puresky) · Greg Zaal, Jarod Guest.
- [Qwantani Sunset (Pure Sky)](https://polyhaven.com/a/qwantani_sunset_puresky) · Greg Zaal, Jarod Guest.
- [Qwantani Moonrise (Pure Sky)](https://polyhaven.com/a/qwantani_moonrise_puresky) · Greg Zaal, Jarod Guest.

Studio dei toni in `tools/validation/prepare_foundry_skies.py`: gli HDRI
sorgente vanno in una cartella separata, non nel pacchetto del gioco.

## Test
`tests/day_night_test.gd` prova continuità, sincronizzazione oraria, luci
locali e isolamento del prologo. `tools/validation/review_day_night.gd`
cattura quattro momenti con telecamere identiche. Il profilo mobile del
renderer desktop non sostituisce una misura su iPhone fisico.
