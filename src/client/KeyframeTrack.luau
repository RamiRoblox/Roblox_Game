--!strict
-- KeyframeTrack: animaciones por keyframes escritas como DATOS (tablas de Luau), sin subir nada a Roblox.
-- Pensado para el viewmodel: recarga, inspección, equipar, guardar. Es la evolución de las curvas `phase()` de
-- WeaponAnimations: en vez de una fórmula por movimiento, cada cosa que se mueve tiene su lista de keyframes.
--
-- Un "clip" tiene PISTAS (una por cosa que se mueve: "arma", "Mag", "Bolt", "manoIzquierda", ...). Cada pista es
-- una lista de keyframes con el tiempo NORMALIZADO (t = 0 empieza, t = 1 termina): así el mismo clip dura lo que
-- diga el servidor (por ejemplo `reloadTime` de WeaponConfig) sin tocar los tiempos.
--
-- Cada keyframe puede tener:
--   t          momento (0 a 1)
--   pos        Vector3, studs (en los ejes que use quien aplique la pose; en el proyecto: ejes del arma)
--   rot        Vector3, grados (cabeceo X, giro Y, ladeo Z), como la propiedad Orientation de Studio
--   peso       número 0 a 1 (por ejemplo, cuánto va una mano a su objetivo)
--   estilo     Enum.EasingStyle con el que se LLEGA a este keyframe (por defecto Sine)
--   direccion  Enum.EasingDirection con la que se llega (por defecto InOut)
--   corte      true = salta de golpe a este valor al llegar a t (sin interpolar desde el anterior)
-- Lo que un keyframe no dice, lo hereda del anterior (el primero arranca en cero y peso 0).
--
-- Uso:
--   local clip = KeyframeTrack.compile({
--       pistas = {
--           arma = {
--               { t = 0 },
--               { t = 0.12, pos = Vector3.new(0.15, -0.2, 0), rot = Vector3.new(10, 15, 25) },
--               { t = 1, pos = Vector3.zero, rot = Vector3.zero, estilo = Enum.EasingStyle.Back, direccion = Enum.EasingDirection.Out },
--           },
--       },
--       marcas = { { t = 0.16, nombre = "SueltaCargador" } },
--   })
--   local poses, pesos = KeyframeTrack.sample(clip, alpha) -- poses.arma: CFrame; pesos.manoIzquierda: número
--   for _, nombre in KeyframeTrack.marksBetween(clip, alphaAnterior, alpha) do ... end -- sonidos, cargador que cae

local TweenService = game:GetService("TweenService")

export type KeyInput = {
	t: number,
	pos: Vector3?,
	rot: Vector3?,
	peso: number?,
	estilo: Enum.EasingStyle?,
	direccion: Enum.EasingDirection?,
	corte: boolean?,
}

export type Mark = {
	t: number,
	nombre: string,
}

export type ClipInput = {
	pistas: { [string]: { KeyInput } },
	marcas: { Mark }?,
}

type Key = {
	t: number,
	cframe: CFrame,
	peso: number,
	estilo: Enum.EasingStyle,
	direccion: Enum.EasingDirection,
	corte: boolean,
}

export type Clip = {
	pistas: { [string]: { Key } },
	marcas: { Mark },
}

local KeyframeTrack = {}

local function fromDegrees(angles: Vector3): CFrame
	return CFrame.fromOrientation(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
end

local function isFiniteNumber(value: number): boolean
	return value == value and math.abs(value) ~= math.huge
end

-- Ordena por t sin desordenar keyframes con el mismo t (sirve para cortes instantáneos: dos keys en el mismo t).
local function stableSortByTime<T>(list: { T }, getTime: (T) -> number): { T }
	local indexed = {}
	for index, item in list do
		table.insert(indexed, { index = index, item = item })
	end
	table.sort(indexed, function(a, b)
		local ta, tb = getTime(a.item), getTime(b.item)
		if ta == tb then
			return a.index < b.index
		end
		return ta < tb
	end)
	local sorted = {}
	for _, entry in indexed do
		table.insert(sorted, entry.item)
	end
	return sorted
end

-- Convierte las tablas escritas a mano en un clip listo para muestrear (se hace una vez, no en cada frame).
-- Tira error con un mensaje claro si un keyframe está mal (t fuera de 0..1, NaN), así se ve al equipar el arma
-- y no como un arma que "no se mueve" sin explicación.
function KeyframeTrack.compile(input: ClipInput): Clip
	local pistas: { [string]: { Key } } = {}
	for nombre, keys in input.pistas do
		assert(#keys > 0, `KeyframeTrack: la pista "{nombre}" no tiene keyframes`)
		local sorted = stableSortByTime(keys, function(key: KeyInput): number
			return key.t
		end)
		local compiled: { Key } = {}
		local pos, rot, peso = Vector3.zero, Vector3.zero, 0
		for index, key in sorted do
			assert(
				isFiniteNumber(key.t) and key.t >= 0 and key.t <= 1,
				`KeyframeTrack: pista "{nombre}", keyframe {index}: t = {key.t} (tiene que ir de 0 a 1)`
			)
			pos = key.pos or pos
			rot = key.rot or rot
			peso = key.peso or peso
			table.insert(compiled, {
				t = key.t,
				cframe = CFrame.new(pos) * fromDegrees(rot),
				peso = peso,
				estilo = key.estilo or Enum.EasingStyle.Sine,
				direccion = key.direccion or Enum.EasingDirection.InOut,
				corte = key.corte == true,
			})
		end
		pistas[nombre] = compiled
	end

	local marcas: { Mark } = {}
	for index, mark in input.marcas or {} do
		assert(
			isFiniteNumber(mark.t) and mark.t >= 0 and mark.t <= 1,
			`KeyframeTrack: marca {index} ("{mark.nombre}"): t = {mark.t} (tiene que ir de 0 a 1)`
		)
		table.insert(marcas, { t = mark.t, nombre = mark.nombre })
	end
	marcas = stableSortByTime(marcas, function(mark: Mark): number
		return mark.t
	end)

	return { pistas = pistas, marcas = marcas }
end

-- Valor de una pista en el momento `alpha` (0 a 1).
local function sampleTrack(keys: { Key }, alpha: number): (CFrame, number)
	local first = keys[1]
	if alpha <= first.t then
		return first.cframe, first.peso
	end
	for index = 2, #keys do
		local nextKey = keys[index]
		if alpha < nextKey.t then
			local previous = keys[index - 1]
			if nextKey.corte then
				return previous.cframe, previous.peso
			end
			local span = nextKey.t - previous.t
			local linear = if span > 0 then (alpha - previous.t) / span else 1
			-- Back/Elastic pueden pasarse de 0..1: es a propósito (el arma se pasa un poco y vuelve).
			local eased = TweenService:GetValue(linear, nextKey.estilo, nextKey.direccion)
			return previous.cframe:Lerp(nextKey.cframe, eased), previous.peso + (nextKey.peso - previous.peso) * eased
		end
	end
	local last = keys[#keys]
	return last.cframe, last.peso
end

-- Pose de todas las pistas en `alpha` (0 a 1). Devuelve dos tablas: CFrame por pista y peso por pista.
function KeyframeTrack.sample(clip: Clip, alpha: number): ({ [string]: CFrame }, { [string]: number })
	if not isFiniteNumber(alpha) then
		alpha = 0
	end
	alpha = math.clamp(alpha, 0, 1)
	local poses: { [string]: CFrame } = {}
	local pesos: { [string]: number } = {}
	for nombre, keys in clip.pistas do
		poses[nombre], pesos[nombre] = sampleTrack(keys, alpha)
	end
	return poses, pesos
end

-- Marcas que se cruzaron entre el frame anterior (`from`) y este (`to`): from < t <= to.
-- Para que dispare una marca en t = 0, el primer frame pasar from = -1.
-- Si `to` < `from` (se reinició la animación) no devuelve nada: quien reinicia vuelve a pasar from = -1.
function KeyframeTrack.marksBetween(clip: Clip, from: number, to: number): { string }
	local crossed = {}
	if to < from then
		return crossed
	end
	for _, mark in clip.marcas do
		if mark.t > from and mark.t <= to then
			table.insert(crossed, mark.nombre)
		end
	end
	return crossed
end

return KeyframeTrack
