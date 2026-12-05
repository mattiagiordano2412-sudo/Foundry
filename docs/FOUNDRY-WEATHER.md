# Meteo dinamico · build 35

Il meteo è uno strato della mappa unica e usa lo stesso cielo e la stessa ora del giorno già in uso. Il prologo mantiene luce e regia dedicate. Nel menu di pausa si leggono condizione, ora, temperatura e previsione. Nel pannello di sviluppo si può passare da un’anteprima alla successiva e riprendere la sequenza automatica senza cambiarla.

## Quello che cambia
- Sereno, nubi sparse, coperto, nebbia, pioviggine, pioggia, temporale, raffiche, fronte freddo e schiarite. L’ordine dei fronti varia. Condizioni, vento e luce si interpolano; il fronte non scatta al passaggio da una zona all’altra.
- Umidità, altezza e ora influenzano visibilità e temperatura. Sotto quota termica cade neve; uno stesso fronte può dare pioggia in Marina e neve sulle alture. Resta copertura e fonde gradualmente.
- Asfalto, pavimentazione, terreno, costa e materiali di Hood e Pine Creek sono rivestiti dal meteo. L’asfalto si scurisce, i ristagni increspano sotto la pioggia e asciugano dopo, il grip si riduce entro un limite senza riscrivere la guida. Raffiche su acqua e chiome e audio originale separato per pioggia, vento e tuono.
- Rendering Compatibility: nebbia di profondità e altezza, copertura nuvole calcolata in cielo, due gruppi localizzati di precipitazione (massimo 420 gocce e 150 fiocchi simultanei in profilo mobile), niente nebbia volumetrica o riflessi schermo. La luce temporalesca è un lampo singolo smorzato, non uno strobo; tuono ritardato e audio più basso in auto o al coperto.

## Fonti consultate
- [Godot: funzioni dei renderer](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) e [Environment e post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html): nebbia compatibile con il percorso grafico esistente.
- [UCAR: nuvole e fronti](https://scied.ucar.edu/learning-zone/clouds/cloud-form-weather-fronts): sequenze ispirate a fronti, non un modello meteorologico reale.
- [Sébastien Lagarde: pioggia dinamica e asciugatura](https://seblagarde.wordpress.com/2013/01/03/water-drop-2b-dynamic-rain-and-its-effects/): separazione fra pioggia istantanea e umidità residua del materiale.

Test in Godot: ciclo completo, discontinuità massima, pioggia costiera e neve in quota nello stesso fronte, riparo fisico, lampo singolo, suono/muto, asciugatura ritardata, prologo preservato. Resta da provare il rendering e il bilanciamento su iPhone fisico.
