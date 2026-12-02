# Anteprime

- **Alpha 0.3**. [14 filmati di IA, gruppi, danno e movimento](alpha03/README.md).

- **Profilo Alpha 0.2.1**. [Video PRIMA/DOPO a 1× e 0,5×](profile-before-after.mp4) · [Fotogrammi affiancati](profile-before-after.jpg).
- **Combattimento Alpha 0.2**. [PRIMA/DOPO](combat-before-after.mp4) · [Confronto a 0,5×](combat-before-after-slow.mp4) · [Combo CLAWS da cinque mosse](combat-five-hit.mp4) · [Combat Animation Lab](combat-lab.png).
- **Pose Alpha 0.2**. [UNARMED 1](combat-unarmed-1.jpg) · [UNARMED 2](combat-unarmed-2.jpg) · [CLAWS 1](combat-claw-1.jpg) · [CLAWS 2](combat-claw-2.jpg).

- **[Confronto movimento prima e dopo](motion-before-after.mp4)** · [Ripresa ravvicinata della revisione](motion-after.mp4).
- **[Prima sequenza in gioco](gameplay.mp4)**. Idle, camminata, corsa, inversione, salto, pugno, artigli, caduta e rialzo. Cattura Godot a 960 × 540 dai fotogrammi della simulazione.
- Catture della prima sequenza. [Sandbox](sandbox.png) · [Artigli](artigli.png) · [Pannello Admin](admin.png).
- **Studio Blender**. [Fronte](01-front.png) · [Fianco](02-side.png) · [Retro](03-back.png) · [Tre quarti con quattro artigli](04-claws.png).
- **Deformazioni**. [Pugno](05-punch.png) · [Atterraggio duro](06-landing.png) · [Fendente](07-slash.png) · [Wireframe](08-wire.png) · [Rig](09-rig.png).
- **Fasi delle azioni**. [Locomozione](locomozione.jpg) · [Salto](salto.jpg) · [Combattimento](combattimento.jpg) · [Reazioni](reazioni.jpg). Quattro istanti per clip con angoli diversi. Le pose di estrazione e retrazione mostrano mani e polsi. Il filmato in gioco mostra lo scorrimento delle lame.

Per ripetere la cattura a finestra attiva:

```sh
godot --path . --resolution 960x540 --fixed-fps 60 --script tools/validation/capture_game.gd -- --capture --capture=/tmp/alpha-capture
ffmpeg -framerate 20 -i /tmp/alpha-capture/frame-%05d.jpg -c:v libx264 -pix_fmt yuv420p gameplay.mp4
```
