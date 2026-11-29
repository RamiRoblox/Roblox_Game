--!strict
-- Animaciones del viewmodel escritas como keyframes (datos para src/client/KeyframeTrack.luau).
--
-- Tiempos normalizados: t = 0 empieza, t = 1 termina. La duración la pone quien la reproduce (la recarga dura
-- `reloadTime` de WeaponConfig, que cuenta el servidor). Posiciones en studs y giros en grados (cabeceo X, giro Y,
-- ladeo Z), en los ejes del arma: X = derecha, Y = arriba, Z = atrás. Lo que un keyframe no dice lo hereda del
-- anterior. Dos keyframes en el mismo t = cambio instantáneo.
--
-- Estas tablas NO van en ViewmodelConfig.valores: el modo ajuste (WeaponTuning) solo acepta números, Vector3 y
-- booleanos. Lo que conviene ajustar en vivo (dónde agarran las manos, cómo cae el cargador) está en
-- ViewmodelConfig.valores.recarga.

local S = Enum.EasingStyle
local D = Enum.EasingDirection

local ViewmodelClips = {}

-- Recarga (2,3 s con reloadTime de la AK-47): pensada para que se VEA el cambio de cargador. El orden sale del
-- video de referencia, pero más lento y con el arma de costado delante de la cámara, así el cargador viejo se ve
-- salir y volar y el nuevo se ve entrar. Los valores se midieron en Studio con el visor de poses (el cargador en %
-- del alto de pantalla).
--   0.00-0.10 el arma sube y se ladea a la derecha mostrando el costado izquierdo y el hueco del cargador; la mano
--             izquierda va al cargador (queda al 64 % del alto)
--   0.12-0.16 lo destraba (lo hamaca hacia adelante)
--   0.16-0.26 lo saca hacia abajo y a la izquierda, a la vista (baja al 81 %)
--   0.28      lo tira con un golpe de muñeca: la copia vuela a la izquierda y cae (WeaponEffects, marca
--             "SueltaCargador"); el arma acompaña con un tirón
--   0.29-0.36 la mano baja fuera de pantalla a buscar el cargador nuevo
--   0.36-0.50 trae el cargador nuevo desde abajo a la izquierda y lo alinea debajo del hueco
--   0.50-0.56 lo mete y encaja con un golpecito del arma (marca "EntraCargador")
--   0.56-0.63 la mano izquierda vuelve al guardamanos
--   0.62-0.78 el arma va al centro, ladeada al revés, y la mano derecha tira de la manija del cerrojo
--   0.78-1.00 el arma baja casi fuera de pantalla y vuelve a la cadera
-- Pistas: "arma" (el arma entera), "Mag" y "Bolt" (piezas, por el nombre de su Motor6D; el peso de "Mag" dice si se
-- ve: 1 = sí, 0 = no), "manoIzquierda" y "manoDerecha" (peso = cuánto va la mano a su pieza).
ViewmodelClips.recarga = {
	pistas = {
		arma = {
			{ t = 0, pos = Vector3.zero, rot = Vector3.zero },
			{ t = 0.1, pos = Vector3.new(-0.1, 0.45, -0.3), rot = Vector3.new(30, 10, -40) }, -- de costado, a la vista
			{ t = 0.24, pos = Vector3.new(-0.1, 0.42, -0.3), rot = Vector3.new(32, 10, -42) },
			-- Tirón al tirar el cargador viejo.
			{
				t = 0.28,
				pos = Vector3.new(-0.05, 0.5, -0.3),
				rot = Vector3.new(24, 10, -34),
				estilo = S.Quad,
				direccion = D.Out,
			},
			{ t = 0.4, pos = Vector3.new(-0.1, 0.45, -0.3), rot = Vector3.new(30, 10, -40) },
			{ t = 0.54, pos = Vector3.new(-0.1, 0.45, -0.3), rot = Vector3.new(32, 10, -40) },
			{ t = 0.56, rot = Vector3.new(37, 10, -42), estilo = S.Quad, direccion = D.Out }, -- golpecito al encajar
			{ t = 0.6, pos = Vector3.new(-0.1, 0.45, -0.3), rot = Vector3.new(30, 10, -40) },
			{ t = 0.68, pos = Vector3.new(-0.15, -0.1, 0.25), rot = Vector3.new(10, 15, -30) }, -- al centro: cerrojo
			{ t = 0.77, pos = Vector3.new(-0.1, -0.25, 0.25), rot = Vector3.new(5, 10, -25) },
			{ t = 0.87, pos = Vector3.new(0, -0.85, 0), rot = Vector3.new(0, 5, -5) }, -- casi fuera de pantalla
			{ t = 1, pos = Vector3.zero, rot = Vector3.zero, estilo = S.Back, direccion = D.Out },
		},
		Mag = {
			{ t = 0, peso = 1 },
			{ t = 0.12, pos = Vector3.zero, rot = Vector3.zero },
			{ t = 0.16, pos = Vector3.new(0, -0.08, 0), rot = Vector3.new(-8, 0, 0) }, -- lo destraba
			{ t = 0.26, pos = Vector3.new(-0.45, -0.5, 0.3), rot = Vector3.new(-15, 0, 25) }, -- afuera, a la vista
			{ t = 0.29, pos = Vector3.new(-0.7, -0.6, 0.4), rot = Vector3.new(-20, 0, 40) },
			{ t = 0.29, peso = 0, corte = true }, -- se esconde: el que vuela es una copia
			-- Escondido, baja "con la mano" hasta fuera de pantalla (así la mano no salta de golpe).
			{ t = 0.36, pos = Vector3.new(-3, -2, 0.2), rot = Vector3.new(-10, 0, -20) },
			{ t = 0.36, peso = 1, corte = true }, -- reaparece fuera de pantalla: es el cargador nuevo
			{ t = 0.44, pos = Vector3.new(-0.3, -1.3, 0.2), rot = Vector3.new(-10, 0, -10) }, -- entra abajo a la izquierda
			{ t = 0.5, pos = Vector3.new(0, -0.35, 0.05), rot = Vector3.new(-6, 0, 0) }, -- alineado debajo del hueco
			{ t = 0.54, pos = Vector3.new(0, -0.1, 0), rot = Vector3.new(-3, 0, 0) },
			{ t = 0.56, pos = Vector3.zero, rot = Vector3.zero, estilo = S.Quad, direccion = D.Out }, -- encaja
		},
		manoIzquierda = {
			{ t = 0.03, peso = 0 },
			{ t = 0.11, peso = 1 }, -- agarra el cargador
			{ t = 0.56, peso = 1 },
			{ t = 0.63, peso = 0 }, -- vuelve al guardamanos
		},
		Bolt = {
			{ t = 0.69, pos = Vector3.zero },
			{ t = 0.73, pos = Vector3.new(0, 0, 0.3), estilo = S.Quad, direccion = D.Out }, -- atrás
			{ t = 0.75, pos = Vector3.new(0, 0, 0.3) },
			{ t = 0.77, pos = Vector3.zero, estilo = S.Quad, direccion = D.In }, -- lo suelta: vuelve de golpe
		},
		manoDerecha = {
			{ t = 0.62, peso = 0 },
			{ t = 0.68, peso = 1 },
			{ t = 0.78, peso = 1 },
			{ t = 0.85, peso = 0 },
		},
	},
	-- Eventos para el código (el cargador que vuela) y, más adelante, para los sonidos de la recarga.
	marcas = {
		{ t = 0.29, nombre = "SueltaCargador" },
		{ t = 0.56, nombre = "EntraCargador" },
		{ t = 0.75, nombre = "Cerrojo" },
	},
}

return ViewmodelClips
