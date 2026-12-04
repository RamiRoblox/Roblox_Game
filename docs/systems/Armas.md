# Armas

- **Creado por:** código escrito directo en Studio; pasado a Git por @vFrangi. Viewmodel, munición y animaciones: @vFrangi (rama `feature/viewmodel`). No hay dueño: cualquiera del equipo puede trabajar acá.
- **Estado:** en progreso (funciona en playtest; falta el sonido del disparo, el contador de balas en pantalla y la tercera persona)
- **Última actualización:** 2026-11-29

## Propósito
Todo lo de las armas (por ahora la AK-47 y su skin Glaciar):
- **Disparo:** el cliente apunta y pide disparar, el servidor valida (cadencia, munición, posición), hace el raycast y aplica el daño, y todos los clientes dibujan los efectos (fogonazo, trazadora, casquillo, impacto).
- **Munición:** cargador de 30 contado por el servidor, recarga con R validada por el servidor.
- **Primera persona (viewmodel):** con el arma en la mano el juego pasa a primera persona y se ve una copia local del arma con los brazos (manga recta alineada con el arma). Balanceo, paso, salto (rebote al despegar y al caer, y en el aire el arma sigue a la velocidad: subiendo baja y cayendo flota más arriba), retroceso del arma y de la cámara, apuntar con clic derecho (zoom; entra en 0,16 s arrancando rápido y con un ladeo a mitad de camino, y sale en 0,05 s, medido de un video de referencia; la punta del guion queda en el centro, asomando por encima del alza; apuntando, el salto se achica al 15 %), recarga de 2,3 s pensada para que se vea el cambio de cargador (el arma se pone de costado delante de la cámara, la mano izquierda saca el cargador viejo a la vista y lo tira hacia la izquierda, trae uno nuevo, lo alinea y lo encaja con un golpecito, y la mano derecha tira del cerrojo), inspección (V), pose de correr y anti-pared.
- **Tercera persona (por ahora):** la Tool real en la mano, con la mano izquierda en el guardamanos por IK (R15).

NO maneja compra ni skins (las skins son Tools aparte; ver "Skins" en `WeaponConfig`).

## Archivos
| Archivo | Lado | Rol |
|---|---|---|
| `src/server/WeaponService.luau` | Server | Valida el disparo (cadencia por "turnos", munición, cañón cerca del cuerpo), raycast, daño (headshot, sin fuego amigo), recarga (`WeaponReload`), IK de la mano izquierda. |
| `src/client/WeaponController.luau` | Client | Input (clic izq./der., R, V), sesión del arma, primera persona, cadencia del lado cliente, munición predicha, apuntar (FOV y sensibilidad), pose de correr, retroceso de cámara. |
| `src/client/WeaponViewmodel.luau` | Client | Arma clonada + brazos pegados a la cámara; esconde la Tool real solo para el jugador; anti-pared; aplica movimiento, apuntar, correr y animaciones. |
| `src/client/WeaponMotion.luau` | Client | Resortes: balanceo, paso, salto/caída (con flotar en el aire), retroceso del arma y de la cámara. |
| `src/client/WeaponAnimations.luau` | Client | Recarga (clip de keyframes de `ViewmodelClips`) e inspección (por código). Devuelve una `Pose`: el arma, las piezas (`Mag`, `Bolt`) por sus Motor6D, las manos, qué piezas se esconden y los eventos del clip (por ejemplo `SueltaCargador`). |
| `src/client/KeyframeTrack.luau` | Client | Evalúa clips de keyframes escritos como datos: tiempo normalizado (0 a 1), easing de TweenService, peso por pista y marcas para eventos. |
| `src/client/WeaponTuning.luau` | Client | Modo ajuste (solo Studio): `ReplicatedStorage.AjustesArma` con los valores de `ViewmodelConfig` como atributos editables en vivo. |
| `src/client/WeaponEffects.luau` | Client | Solo cosmético: fogonazo, luz, sonido, casquillo, trazadora, impacto y el cargador viejo que se tira al recargar (copia local que vuela en el espacio de la cámara). |
| `src/shared/Weapons/WeaponConfig.luau` | Shared | Stats de cada arma (clave = `Name` de la Tool), skins, nombres de RemoteEvents y atributos. |
| `src/shared/Weapons/ViewmodelConfig.luau` | Shared | **Todos** los valores de "sensación" en primera persona (posición, tamaño, brazos, balanceo, paso, salto, retroceso, apuntar, correr, recarga, inspección, anti-pared). |
| `src/shared/Weapons/ViewmodelClips.luau` | Shared | Animaciones del viewmodel como keyframes (hoy: la recarga). Tablas que el modo ajuste no puede mostrar, por eso van aparte de `ViewmodelConfig`. |

Fuera de Git (viven en Studio): las Tools `StarterPack.AK-47` y `StarterPack.AK-47 Glaciar`, los modelos de `ReplicatedStorage.Armas` (AK47, AK47_dorada, AK47_hielo, AK47_Glaciar, AK47_Cristal) y el ModuleScript `ReplicatedStorage.SkinsLegendarias` (código fuera del repo).

## API pública
```lua
-- WeaponConfig (shared)
export type WeaponStats = {
	damage: number, headshotMultiplier: number, fireRate: number, range: number, spreadDegrees: number,
	tracerSpeed: number, magazineSize: number, reloadTime: number, fireSoundId: string,
}
function WeaponConfig.get(weaponName: string): WeaponStats?   -- también resuelve skins ("AK-47 Glaciar" → "AK-47")
WeaponConfig.ammoAttribute = "Municion"        -- atributo que pone el servidor en la Tool
WeaponConfig.reloadingAttribute = "Recargando"

function WeaponService.start(): ()     -- desde Main.server.luau
function WeaponController.start(): ()  -- desde Main.client.luau
function WeaponEffects.playMuzzle(shooter: Model?, toolName: string, origin: Vector3): ()
function WeaponEffects.playMuzzleFrom(muzzle: Attachment?, ejection: Attachment?, toolName: string, origin: Vector3): ()
function WeaponEffects.playBullet(origin: Vector3, endPosition: Vector3, normal: Vector3, hitHumanoid: boolean, speed: number): ()
```
`WeaponViewmodel`, `WeaponMotion`, `WeaponAnimations` y `WeaponTuning` son internos del cliente (los usa `WeaponController`).

## RemoteEvents
Los crea `WeaponService.start()` dentro de `ReplicatedStorage.Remotes`.

| Nombre | Dirección | Argumentos | Validación en el servidor |
|---|---|---|---|
| `WeaponFire` | C→S | `aimPoint: Vector3` | `typeof` Vector3; descarta NaN/inf y coordenadas > 1e6; jugador vivo con una Tool equipada que sea un arma de `WeaponConfig`, con `Handle.Muzzle_Att`; **munición > 0 y no recargando**; cadencia por "turnos" (cada tiro ocupa 60/fireRate s, con 0.1 s de margen por la red: en promedio nunca más rápido que el arma); el cañón a ≤ 12 studs del cuerpo; punto de mira a ≥ 0.5 studs del cañón. El origen lo pone el servidor (cañón real). Descuenta una bala. |
| `WeaponReload` | C→S | — | Jugador vivo con un arma equipada; no estar recargando; cargador no lleno. Pasado `reloadTime`, si sigue con el arma en la mano, llena el cargador. Guardar el arma cancela la recarga. |
| `WeaponEffect` | S→All | `userId, toolName, origin, endPosition, normal, hitHumanoid` | Lo manda el servidor. El cliente igual chequea los tipos antes de dibujar. |

## Datos que guarda
| DataStore / clave | Estructura | Cuándo se guarda |
|---|---|---|
| — | — | No guarda nada. La munición vive en el atributo `Municion` de la Tool (solo durante la partida). |

## Dependencias
- Usa: la Tool del arma en Studio (nombre igual a una clave o skin de `WeaponConfig`), con `Handle`, los Motor6D a cada pieza (`Mag`, `Bolt`, ...) y los attachments `Muzzle_Att`, `Ejection_Att`, `Aim_Att`, `RightGrip_Att`, `LeftGrip_Att`.
- Lo usan: `Main.server.luau` y `Main.client.luau`.

## Trampas conocidas
- **No editar estos scripts en Studio.** El código vive en `src/` y Rojo pisa lo que esté en Studio.
- Si se renombra la Tool, una pieza o un attachment del `Handle`, el arma deja de funcionar sin dar error (el servidor ignora el disparo; las animaciones buscan los Motor6D por nombre). Una Tool de skin nueva hay que sumarla a `skins` en `WeaponConfig`.
- Los Motor6D del modelo tienen el C0 girado 90°: las animaciones convierten los movimientos de piezas (escritos en ejes del arma) con la rotación de C0.
- El script de cámara de Roblox arranca cada frame desde la cámara anterior: el retroceso de cámara suma solo el **cambio** de la patada (si no, la mira sube para siempre).
- Los brazos del viewmodel solo aparecen con avatares R15 (con R6 se ve solo el arma). La IK de tercera persona también es solo R15.
- `fireSoundId` está vacío: no hay sonido de disparo. No hay contador de balas en pantalla y la reserva es infinita.
- Apuntar es solo visual: el servidor usa la misma dispersión apuntando o no.
- `reloadTime` de la AK-47 es 2,3 s (era 2,2; el 2026-11-29 se probó 2,8 y se dejó en 2,3, pedido de vFrangi). Es tiempo de juego, no solo de animación: el servidor no llena el cargador antes.
- La recarga esconde el `Mag` del viewmodel mientras vuela su copia (`LocalTransparencyModifier`). Sin animación no se esconde nada, así que si la recarga se corta (guardar el arma) el cargador vuelve a verse. Los eventos del clip (`SueltaCargador`, `EntraCargador`, `Cerrojo`) están listos para sumar sonidos de recarga.
- `Aim_Att` está sobre el techo del alza: con `apuntar.posicion = (0, 0, 0)` el alza queda en el centro y tapa el guion. Se compensa con `apuntar.posicion` Y = -0.075 y `apuntar.cabeceo` = 1.6 (medido: guion en el 50 % de la pantalla, alza en el 53 %). Si se mueve `Aim_Att` o se cambia el alza/guion en el modelo, hay que volver a medir estos dos valores.
- La pose de correr se activa por velocidad (`correr.velocidadMinima` = 20 studs/s), que tiene que quedar **por encima de caminar** (WalkSpeed 16): si no, el arma baja cada vez que caminás. No hay sprint con Shift (se sacó el 2026-11-29): la pose aparece con Tailwind (Q), que sube WalkSpeed a 32. Ojo: mira solo la velocidad, no la dirección (caminando hacia atrás a esa velocidad también baja el arma).
- **Brazo izquierdo:** va estirado en diagonal desde abajo de la pantalla hasta la punta del guardamanos (`brazos.antebrazoIzquierdo` = (-0,8, -0,8, 0,6), `brazos.escala` = 0,8; 2026-11-29, calcado de una captura de referencia de vFrangi). La mano va **debajo del medio** del guardamanos, tocándolo sin dejar espacio: `brazos.manoIzquierda` y `apuntar.manoIzquierda` = (0, -0,25, -0,3), elegido en Play mirando de cerca (con Y por debajo de -0,33 se ve el piso entre la mano y el arma; por encima de -0,23 la manga tapa la madera; más atrás, el antebrazo entra en el cargador). Como el brazo es un bloque recto inclinado, en el medio se mete un poco, como una mano que rodea el guardamanos. El antebrazo toma su dirección del arma **sin** el giro de la recarga/inspección, así siempre entra desde abajo de la pantalla (antes, al ladear el arma para el cerrojo, quedaba acostado cruzando la pantalla). `escala` se aplica al equipar el arma: en el modo ajuste hay que guardar y volver a sacar el arma para verla.
- **Movimiento al apuntar (2026-12-04):** kick corto hacia atrás (`rafaga`), sway, bob e inclinación hacia el lado al que te movés (`movimientoMira`). Los valores están arriba de `ViewmodelConfig` y se ajustan en vivo con `AjustesArma`. La inclinación gira sobre el eje de la vista, así la mira queda centrada.
- **Ojo:** al 2026-12-04 el código de Studio es más nuevo que el del repo. No conectar Rojo hasta que todo el trabajo del equipo esté en Git.
- **Slide (C):** va a 78-96 studs/s, pero el arma se queda en la pose normal (ni pose de correr ni paso). El sistema de movimiento (`MovementController`, solo en Studio) pone el atributo local `Deslizando = true` en el Humanoid mientras dura; `WeaponController` lo lee y, además, sigue ignorando la velocidad `correr.pausaTrasSlide` (0,3 s) después, porque al terminar el slide todavía va a 35-43 studs/s.
- El anti-pared también reacciona a las **paredes invisibles del borde del mapa** (`Workspace.Wall`, transparencia 1): pegado a una, el arma baja aunque no se vea nada delante.

## Cómo ajustar la sensación
Todos los valores están en `src/shared/Weapons/ViewmodelConfig.luau`, comentados. Durante un Play en Studio aparecen como atributos de `ReplicatedStorage.AjustesArma` (vista Cliente): se cambian en vivo desde Propiedades; tildar `_Imprimir` escribe los valores en el Output para copiarlos al archivo. `arma.escala` y `brazos.mostrar`/`brazos.escala` se aplican al volver a equipar.

Los movimientos de la recarga (dónde está el arma, el cargador y el cerrojo en cada momento) son keyframes en `src/shared/Weapons/ViewmodelClips.luau`: se cambian en el archivo y se prueba de nuevo (no están en el modo ajuste). Lo que sí se ajusta en vivo de la recarga: dónde agarran las manos (`recarga.manoCargador`, `recarga.manoCerrojo`), cómo cae el cargador viejo (`recarga.caida*`) y de dónde salen los antebrazos cuando la mano va a una pieza (`brazos.antebrazoIzquierdoPieza`, `brazos.antebrazoDerechoPieza`).

## Cómo testearlo
1. `rojo serve` + Connect en Studio.
2. Play, equipar la AK-47: primera persona con arma y brazos. Disparar (patada y fogonazo desde el cañón que se ve), apuntar con clic derecho, caminar (el arma se queda en la cadera y solo se mece con el paso), R (recarga), V (inspección), pegarse a una pared (el arma se retira). Para ver la pose de correr: en combate, caminar y apretar Q (Tailwind); o en la vista Cliente poner `WalkSpeed = 24` al Humanoid (el arma baja y se cruza).
3. Vaciar el cargador: frena en el tiro 30 y recarga sola.
4. En el Output, solo los dos `[Shared] Sincronización OK` (y el aviso conocido del plugin de Rojo, ver `PROJECT_STATE.md`). Mandar `WeaponFire` con NaN o con un string, o a más velocidad que la cadencia, no tiene que hacer nada.
