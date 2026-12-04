--!strict
-- Valores de "sensación" del arma en primera persona (viewmodel). Todo lo que se ajusta a ojo está acá.
--
-- Unidades: posiciones en studs, ángulos en grados (como la propiedad Orientation de Studio).
-- Ejes de la cámara: X = derecha, Y = arriba, Z = atrás (o sea, hacia adelante es Z NEGATIVO).
--
-- Modo ajuste (solo en Studio): durante el Play, estos mismos valores aparecen como atributos de
-- ReplicatedStorage.AjustesArma (en la vista Cliente del Explorer). Si los cambiás en Propiedades, el arma
-- cambia al instante. Para guardarlos, tildá el atributo "_Imprimir": se escriben en el Output y los copiás acá.
-- Los atributos se llaman "seccion_clave" (por ejemplo "cadera_posicion").

local ViewmodelConfig = {}

ViewmodelConfig.valores = {
	-- RÁFAGA APUNTANDO: cómo patea el arma en cada tiro mientras apuntás (2026-12-04, @vFrangi). Lo que más se ajusta, acá
	-- arriba. Medido de sus fotos de referencia: el arma viene hacia atrás (el alza se ve ~20 % más grande) y el guion casi no
	-- se mueve, así la mira se sigue viendo. Desde la cadera manda la sección "retroceso", como siempre.
	-- Todo esto se multiplica por apuntar.retroceso (0,6): sirve para subir o bajar la patada entera de una.
	rafaga = {
		atras = 0.5, -- fuerza del kick: studs que viene hacia vos en cada tiro
		arriba = 1.7, -- grados que sube el cañón en cada tiro (poco: si sube mucho se pierde la mira)
		costado = 0.9, -- grados que gira a un costado al azar
		ladeo = 1.5, -- grados que se ladea al azar
		recuperacion = 8, -- qué tan rápido vuelve entre tiro y tiro (más = más rápido y más seco)
		empuje = 0.14, -- studs que se va quedando atrás mientras mantenés el gatillo (0 = nada)
		asentado = 0.25, -- segundos que tarda en asentarse suave al soltar el gatillo
	},

	-- SWAY Y BOB APUNTANDO: cuánto se mueve la mira al girar el mouse y al caminar (2026-12-04, @vFrangi). Desde la cadera
	-- mandan "balanceo" y "paso", como siempre.
	movimientoMira = {
		sway = 1, -- al mover el mouse el arma se atrasa un poco (0 = nada, 1 = normal, 2 = el doble)
		bob = 0.35, -- grados que se balancea la mira al caminar (0 = nada; más = se mueve más)
		inclinacion = 6, -- grados que se inclina el arma hacia el lado al que te movés (0 = nada); la mira queda centrada
		inclinacionRapidez = 3, -- qué tan rápido se inclina y vuelve (más = más rápido)
	},

	-- Tamaño del arma en primera persona (solo la ve el jugador; la de tercera persona no cambia).
	-- Se aplica al volver a equipar el arma.
	arma = {
		escala = 1.3, -- 1 = tamaño real del modelo; 1.3 = 30% más grande
	},

	-- Dónde está el arma cuando no apuntás. Es la posición del Handle respecto de la cámara.
	cadera = {
		-- Calculado a partir de la captura de referencia: en pantalla 16:9 la punta del cañón queda en (58%, 59%) y
		-- la parte de atrás del receptor sale por la esquina de abajo a la derecha.
		posicion = Vector3.new(1.02, -0.7, -1.36), -- derecha, abajo, adelante
		rotacion = Vector3.new(4.8, 8.4, 0), -- X positivo = cañón hacia arriba; Y positivo = gira hacia el centro
	},

	-- Apuntar (clic derecho o gatillo izquierdo del joystick): el arma va al centro y la mira (Aim_Att del arma)
	-- queda alineada con el centro de la pantalla, con un zoom suave.
	apuntar = {
		-- Medido del video de referencia: entra en ~0.15 s (arranca rápido y se acomoda despacio) y sale casi de golpe.
		tiempoEntrada = 0.16, -- segundos que tarda en llevar el arma a la mira
		tiempoSalida = 0.05, -- segundos que tarda en volver a la cadera al soltar el botón
		ladeo = 12, -- grados que se ladea a mitad de camino (+ = sube el lado derecho); al llegar ya no está ladeada
		distancia = 1.6, -- qué tan lejos del ojo queda la mira (studs); menos = el arma se ve más grande
		-- Imagen de mira: Aim_Att está arriba del alza, así que con (0, 0, 0) el alza queda en el centro y tapa el
		-- guion. Bajando un poco el arma (posicion Y-) y levantando el cañón (cabeceo +) la punta del guion queda en el
		-- centro y el alza un poco más abajo, como en la referencia. Medido en Play: guion 50.0%, alza 53.0% de la
		-- pantalla (en el video: ~50% y ~53%).
		posicion = Vector3.new(0, -0.075, 0), -- studs que se corre la mira respecto del ojo (Y- = el arma más abajo)
		cabeceo = 1.6, -- grados que se levanta el cañón al apuntar (gira sobre la mira); + = el guion sube
		salto = 0.15, -- cuánto rebote de salto y de flotar queda al apuntar (1 = todo, 0 = nada)
		campoVision = 55, -- campo de visión al apuntar (el normal de Roblox es 70; menos = más zoom)
		sensibilidad = 0.75, -- sensibilidad del mouse al apuntar (1 = igual que sin apuntar)
		balanceo = 0.3, -- cuánto balanceo queda al apuntar (1 = todo, 0 = nada)
		paso = 0.25, -- cuánto movimiento de paso queda al apuntar
		retroceso = 0.6, -- cuánta patada del arma queda al apuntar
		manoIzquierda = Vector3.new(0, -0.25, -0.3), -- dónde va la mano izquierda al apuntar (desde LeftGrip_Att)
	},

	-- Correr: al moverse rápido por el piso el arma baja y se cruza delante del cuerpo (cañón a la izquierda).
	-- Disparar, apuntar, recargar o inspeccionar la vuelven a subir enseguida.
	correr = {
		-- studs/s: desde esta velocidad cuenta como correr. Tiene que quedar POR ENCIMA de caminar (WalkSpeed 16 en
		-- Roblox): caminando el arma va en la cadera, como en los shooters de referencia. No hay sprint con Shift:
		-- correr rápido es la habilidad Tailwind (Q, WalkSpeed 32), y ahí el arma baja sola a esta pose.
		velocidadMinima = 20,
		-- Calculado del video de referencia: en 16:9 la punta del cañón queda en (35%, 73%) y el receptor en (66%, 80%).
		posicion = Vector3.new(-0.38, -0.57, -1.14), -- studs que se corre el arma respecto de la cadera
		rotacion = Vector3.new(-5, 50, 0), -- grados (cabeceo, giro, ladeo); Y+ = el cañón apunta a la izquierda
		entrada = 6, -- qué tan rápido baja al empezar a correr (más = más rápido)
		salida = 16, -- qué tan rápido sube al frenar, disparar o apuntar
		pausaTrasDisparo = 0.35, -- segundos después de un tiro en los que no vuelve a bajar
		-- Slide (C): el arma queda en la pose normal mientras se desliza y estos segundos después (al terminar todavía
		-- va rápido). Más = tarda más en poder bajar a correr después de un slide.
		pausaTrasSlide = 0.3,
	},

	-- Los resortes de abajo usan dos valores:
	--   frecuencia: qué tan rápido vuelve el arma a su lugar (más = más rápido y más duro).
	--   amortiguacion: 1 = vuelve sin rebotar; más bajo = rebota más antes de quedarse quieta.

	-- Balanceo: al girar la cámara el arma se atrasa un poco y vuelve sola con un resorte.
	balanceo = {
		intensidad = 0.025, -- grados de atraso por cada grado/segundo que gira la cámara
		maximo = 6, -- tope del atraso (grados)
		inclinacion = 0.6, -- cuánto se ladea al girar a los costados (0 = nada, negativo = al revés)
		desplazamiento = 0.015, -- cuánto se corre de lugar por cada grado de atraso (studs)
		frecuencia = 7,
		amortiguacion = 0.55,
	},

	-- Paso: el arma se mueve con cada pisada; cuanto más rápido vas, más se mueve.
	paso = {
		largoCiclo = 7, -- studs que caminás en un ciclo completo (un paso con cada pie)
		velocidadReferencia = 16, -- a esta velocidad (caminar normal) el movimiento es el de "amplitud" y "rotacion"
		maximo = 1.8, -- tope al correr: hasta cuántas veces la amplitud de caminar
		amplitud = Vector3.new(0.045, 0.035, 0), -- studs: de costado, arriba/abajo, adelante/atrás
		rotacion = Vector3.new(0.8, 1.2, 1.5), -- grados: cabeceo, giro, ladeo
		suavizado = 8, -- qué tan rápido arranca y se frena el movimiento al empezar o dejar de caminar
	},

	-- Salto y caída: un rebote del arma al despegar del piso y al aterrizar, y en el aire "flota" con la velocidad.
	-- Medido en Play con un salto normal (boca del arma, % del alto de pantalla; + = más abajo): despegue +17.6,
	-- cayendo -9.4, aterrizaje +18.6, de vuelta en su lugar en ~0.4 s. En el video de referencia: +18, -10, +19.
	-- Al apuntar queda solo una parte (apuntar.salto).
	salto = {
		impulsoSalto = 14, -- fuerza del rebote al saltar (más = baja más)
		impulsoAterrizaje = 27, -- fuerza del rebote al caer
		caidaReferencia = 50, -- velocidad de caída (studs/s) que da el rebote completo; caídas más lentas rebotan menos
		-- En el aire el arma sigue a la velocidad vertical, como en la referencia: subiendo queda un poco más abajo y
		-- cayendo flota más arriba. Al aterrizar vuelve a su lugar junto con el rebote de caída.
		flotar = 0.009, -- studs que se corre por cada stud/s de velocidad vertical (0 = sin flotar)
		flotarMaximo = 0.45, -- tope de ese corrimiento (studs), para que una caída larga no saque el arma de pantalla
		frecuenciaAire = 3, -- qué tan rápido sigue a la velocidad (más = más pegado, menos = más suave)
		inclinacion = 15, -- grados que cabecea el arma por cada stud de rebote
		frecuencia = 2.5, -- más blando que los demás resortes: el arma se hunde más y vuelve en ~0.4 s
		amortiguacion = 0.5,
	},

	-- Retroceso del arma en cada disparo: patea hacia atrás y hacia arriba y vuelve con un resorte.
	-- Los valores son aproximadamente cuánto se mueve con UN disparo; en ráfaga se suman un poco.
	retroceso = {
		atras = 0.12, -- studs hacia atrás
		arriba = 0.03, -- studs hacia arriba
		cabeceo = 3, -- grados que sube el cañón
		lateral = 1, -- grados de giro hacia un costado (al azar, izquierda o derecha)
		ladeo = 2, -- grados de ladeo (al azar)
		frecuencia = 4,
		amortiguacion = 0.6,
	},

	-- Retroceso de la cámara: sube un poco en cada disparo y vuelve sola a donde estabas mirando.
	retrocesoCamara = {
		arriba = 0.6, -- grados que sube por disparo
		lateral = 0.25, -- grados hacia un costado (al azar)
		frecuencia = 4,
		amortiguacion = 0.9,
	},

	-- Brazos del viewmodel (copias de los brazos R15 de tu avatar, con su color y su camisa).
	-- "mostrar" y "escala" se aplican al volver a equipar el arma.
	brazos = {
		mostrar = true,
		escala = 0.8, -- grosor/tamaño de los brazos (1 = igual que el avatar). Se aplica al equipar el arma
		-- Cada brazo es la mano + el antebrazo RECTO, sin codo: sale de la mano en una dirección fija respecto del
		-- arma (ejes del arma: X = derecha, Y = arriba, Z = atrás) y es lo bastante largo para salir de la pantalla.
		-- Como la dirección es respecto del arma, el brazo la acompaña en todas las poses.
		largoAntebrazo = 3, -- studs (más largo que la pantalla, así nunca se ve dónde termina)
		-- Hacia atrás (a la cámara), abajo y un poco a la izquierda: el brazo va estirado en diagonal desde abajo de la
		-- pantalla hasta el guardamanos, como en la referencia. Más Z = más acostado a lo largo del arma; más Y- = más
		-- vertical; más X- = entra más desde la izquierda. Con la mano centrada en el guardamanos, si el brazo va más
		-- acostado (más Z) pasa por adentro del cargador, que empieza justo detrás.
		antebrazoIzquierdo = Vector3.new(-0.8, -0.8, 0.6),
		antebrazoDerecho = Vector3.new(0.4, 0.19, 0.9), -- al correr, entra horizontal desde el borde derecho
		-- Cuando la mano va a una pieza (recarga: la izquierda al cargador, la derecha al cerrojo) el antebrazo sale en
		-- esta dirección, en ejes de la CÁMARA (X derecha, Y arriba, Z atrás): desde abajo de la pantalla.
		antebrazoIzquierdoPieza = Vector3.new(-0.35, -1, 0.3), -- desde abajo a la izquierda
		antebrazoDerechoPieza = Vector3.new(0.6, -0.8, 0.4), -- desde abajo a la derecha
		-- Dónde va la punta de cada mano, desde su attachment del arma (ejes del arma).
		-- La izquierda se eligió en Play, mirando de cerca: centrada a lo largo del guardamanos (no en la punta) y a una
		-- altura en la que el brazo llega a su borde de abajo sin dejar espacio. Como el brazo es recto e inclinado, en
		-- el medio se mete un poco (como una mano que lo rodea). Y más abajo de -0,33 deja ver el piso entre la mano y
		-- el arma; más arriba de -0,23 la manga tapa la madera y parece mezclada. Con Z por encima de -0,3 el antebrazo
		-- entra en el cargador. Lo mismo vale para apuntar.manoIzquierda.
		manoIzquierda = Vector3.new(0, -0.25, -0.3), -- desde LeftGrip_Att: debajo del medio del guardamanos
		manoDerecha = Vector3.new(0, -0.1, 0.15), -- desde RightGrip_Att: rodeando la empuñadura
		-- El brazo derecho solo se muestra cuando hace falta (corriendo, o tirando del cerrojo en la recarga).
		-- Disparando o apuntando no se ve, como en los shooters de referencia.
		derechoSoloCuandoHaceFalta = true,
	},

	-- Recarga (tecla R, o X en joystick). Dura lo que diga "reloadTime" en WeaponConfig (lo cuenta el servidor).
	-- Los movimientos (arma, cargador, cerrojo, manos) son keyframes en src/shared/Weapons/ViewmodelClips.luau,
	-- el orden sale del video de referencia: la mano izquierda saca el cargador viejo y lo tira, trae uno nuevo, el arma
	-- sube y gira para meterlo y la mano derecha tira del cerrojo. Acá queda lo que se ajusta en vivo.
	-- Ejes del arma: X = derecha, Y = arriba, Z = atrás.
	recarga = {
		-- Dónde agarra la mano izquierda el cargador (desde su bisagra). Bien abajo, para que la mano no lo tape.
		manoCargador = Vector3.new(0, -0.55, 0.1),
		manoCerrojo = Vector3.new(0.3, -0.05, 0.05), -- dónde agarra la mano DERECHA la manija del cerrojo (lado derecho)
		-- El cargador viejo que se tira: una copia solo visual y solo para vos, que vuela en el espacio de la cámara.
		-- Sale de abajo al centro de la pantalla (la mano ya lo sacó), así que se tira hacia la izquierda y un poco
		-- arriba: hace un arco girando y cae por el borde izquierdo.
		caidaVelocidad = Vector3.new(-5, 3.5, 0), -- studs/s con que sale (ejes de la cámara: X- izquierda, Y+ arriba)
		caidaGravedad = 20, -- studs/s² hacia abajo (más = sale de pantalla antes; la del mundo es 196)
		caidaGiro = 8, -- qué tan rápido gira al volar (radianes/s)
		caidaDuracion = 1, -- segundos que dura antes de borrarse (para entonces ya salió de la pantalla)
	},

	-- Inspeccionar (tecla V, o flecha arriba en joystick): el arma se acerca y gira para mostrar un costado y
	-- después el otro. Disparar, apuntar o recargar la cortan. Los "momentos" van de 0 a 1, como en la recarga.
	inspeccion = {
		duracion = 3.5, -- segundos que dura
		desplazamiento = Vector3.new(-0.55, 0.4, 0.1), -- studs que se corre (hacia el centro y arriba)
		primerGiro = Vector3.new(5, 55, -10), -- grados de la primera pose (muestra el lado izquierdo)
		segundoGiro = Vector3.new(-10, 25, 70), -- grados de la segunda pose (muestra el lado derecho y arriba)
		entrada = 0.15, -- parte del tiempo que tarda en llegar a la primera pose
		cambio = 0.45, -- momento en que empieza a girar a la segunda pose
		cambioDuracion = 0.15, -- parte del tiempo que tarda en ese giro
		salida = 0.15, -- parte del tiempo que tarda en volver al final
	},

	-- Cuando hay una pared delante, el arma se retira y se baja para no atravesarla.
	antiPared = {
		margen = 0.4, -- studs de más delante del cañón en los que ya empieza a retirarse
		profundidad = 1.5, -- si el cañón se metería esto (o más) en la pared, el arma se retira del todo
		retroceso = 0.8, -- cuánto se va hacia atrás con la pared pegada (studs)
		bajada = 0.2, -- cuánto baja (studs)
		rotacion = Vector3.new(-20, -45, 0), -- giro con la pared pegada (X- = cañón abajo, Y- = cañón a la derecha)
		velocidad = 12, -- qué tan rápido se acomoda (más = más brusco)
	},

	-- Efectos propios de la skin (partículas y luces de la Glaciar, por ejemplo) en el viewmodel.
	skin = {
		particulas = true,
	},
}

return ViewmodelConfig
