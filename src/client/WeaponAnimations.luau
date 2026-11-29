--!strict
-- Animaciones del viewmodel hechas por código (solo cliente): la recarga y la inspección.
-- No usa archivos de animación subidos a Roblox:
--   - la recarga es un clip de keyframes (ViewmodelClips.recarga, evaluado con KeyframeTrack);
--   - la inspección se calcula con los valores de ViewmodelConfig (sección "inspeccion").
-- update() devuelve una Pose que WeaponViewmodel aplica, con los eventos del clip que pasaron en este frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KeyframeTrack = require(script.Parent.KeyframeTrack)
local ViewmodelClips = require(ReplicatedStorage.Shared.Weapons.ViewmodelClips)
local ViewmodelConfig = require(ReplicatedStorage.Shared.Weapons.ViewmodelConfig)

-- A qué pieza del arma va una mano, y cuánto (0 = se queda en su agarre de siempre, 1 = en la pieza).
export type HandTarget = {
	side: string, -- "Left" o "Right"
	part: string, -- nombre del Motor6D de la pieza (por ejemplo "Mag")
	weight: number,
	offset: Vector3, -- desde la bisagra de la pieza, en ejes del arma
}

export type Pose = {
	weapon: CFrame, -- desplazamiento extra del arma entera
	parts: { [string]: CFrame }, -- movimiento de cada pieza (por nombre de su Motor6D), en ejes del arma
	hands: { HandTarget },
	visible: { [string]: number }, -- piezas escondidas durante la animación (0 = no se ve); las que faltan se ven
	events: { string }, -- marcas del clip que pasaron en este frame (por ejemplo "SueltaCargador")
}

export type Animator = {
	action: string?, -- animación que se está reproduciendo ("Reload", "Inspect") o nil
	startTime: number,
	duration: number,
	lastT: number, -- momento (0 a 1) del frame anterior, para saber qué marcas del clip se cruzaron
	lastWeapon: CFrame, -- desplazamiento del arma del último frame
	fadeFrom: CFrame, -- desde dónde se hace la transición suave al cortar o cambiar de animación
	fadeStart: number,
}

local FADE_TIME = 0.15 -- segundos de transición al cortar una animación (por ejemplo, disparar inspeccionando)

-- El clip se prepara una sola vez (si una tabla está mal escrita, el error sale acá, al cargar el módulo).
local RELOAD_CLIP = KeyframeTrack.compile(ViewmodelClips.recarga)

local WeaponAnimations = {}

local function smoothstep(x: number): number
	return x * x * (3 - 2 * x)
end

-- 0 antes de `from`, 1 después de `to` y una curva suave en el medio.
local function phase(t: number, from: number, to: number): number
	if to <= from then
		return if t >= to then 1 else 0
	end
	return smoothstep(math.clamp((t - from) / (to - from), 0, 1))
end

local function fromDegrees(angles: Vector3): CFrame
	return CFrame.fromOrientation(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
end

-- Recarga en el momento `t` (0 a 1), sacada del clip de keyframes.
local function reloadPose(t: number): Pose
	local c = ViewmodelConfig.valores.recarga
	local poses, pesos = KeyframeTrack.sample(RELOAD_CLIP, t)
	return {
		weapon = poses.arma or CFrame.new(),
		parts = { Mag = poses.Mag, Bolt = poses.Bolt },
		hands = {
			-- La izquierda saca el cargador viejo, va a buscar el nuevo y lo mete; la derecha tira del cerrojo (que en
			-- el AK está del lado derecho) mientras la izquierda sostiene el guardamanos.
			{ side = "Left", part = "Mag", weight = pesos.manoIzquierda or 0, offset = c.manoCargador },
			{ side = "Right", part = "Bolt", weight = pesos.manoDerecha or 0, offset = c.manoCerrojo },
		},
		visible = { Mag = pesos.Mag or 1 },
		events = {},
	}
end

-- Inspección en el momento `t` (0 a 1): el arma se acerca, muestra un costado, gira al otro y vuelve.
local function inspectPose(t: number): Pose
	local c = ViewmodelConfig.valores.inspeccion
	local inOut = phase(t, 0, c.entrada) * (1 - phase(t, 1 - c.salida, 1))
	local turn = phase(t, c.cambio, c.cambio + c.cambioDuracion)
	local rotation = fromDegrees(c.primerGiro):Lerp(fromDegrees(c.segundoGiro), turn)
	return {
		weapon = CFrame.new():Lerp(CFrame.new(c.desplazamiento) * rotation, inOut),
		parts = {},
		hands = {},
		visible = {},
		events = {},
	}
end

function WeaponAnimations.new(): Animator
	return {
		action = nil,
		startTime = 0,
		duration = 1,
		lastT = -1,
		lastWeapon = CFrame.new(),
		fadeFrom = CFrame.new(),
		fadeStart = -math.huge,
	}
end

-- Arranca la transición suave desde donde está el arma ahora.
local function startFade(animator: Animator)
	animator.fadeFrom = animator.lastWeapon
	animator.fadeStart = os.clock()
end

-- Empieza una animación ("Reload" o "Inspect") que dura `duration` segundos.
function WeaponAnimations.play(animator: Animator, action: string, duration: number): ()
	startFade(animator)
	animator.action = action
	animator.startTime = os.clock()
	animator.duration = math.max(duration, 0.01)
	animator.lastT = -1 -- así una marca en t = 0 también se dispara
end

-- Corta la animación; el arma vuelve a su lugar en FADE_TIME segundos.
function WeaponAnimations.stop(animator: Animator): ()
	if animator.action then
		startFade(animator)
	end
	animator.action = nil
end

-- true si se está reproduciendo `action` (o cualquier animación si `action` es nil).
function WeaponAnimations.isPlaying(animator: Animator, action: string?): boolean
	if animator.action == nil or (action ~= nil and animator.action ~= action) then
		return false
	end
	return os.clock() - animator.startTime < animator.duration
end

-- Cada frame: la pose del momento actual de la animación (o la pose quieta si no hay ninguna).
-- Sin animación no hay piezas escondidas: si la recarga se corta con el cargador escondido, vuelve a verse.
function WeaponAnimations.update(animator: Animator): Pose
	local weapon = CFrame.new()
	local parts: { [string]: CFrame } = {}
	local hands: { HandTarget } = {}
	local visible: { [string]: number } = {}
	local events: { string } = {}
	if WeaponAnimations.isPlaying(animator) then
		local t = (os.clock() - animator.startTime) / animator.duration
		local pose: Pose? = nil
		if animator.action == "Reload" then
			pose = reloadPose(t)
			events = KeyframeTrack.marksBetween(RELOAD_CLIP, animator.lastT, t)
		elseif animator.action == "Inspect" then
			pose = inspectPose(t)
		end
		animator.lastT = t
		if pose then
			weapon, parts, hands, visible = pose.weapon, pose.parts, pose.hands, pose.visible
		end
	else
		animator.action = nil
	end

	-- Transición suave después de cortar o cambiar de animación (si no, el arma saltaría de golpe).
	local fade = (os.clock() - animator.fadeStart) / FADE_TIME
	if fade < 1 then
		weapon = animator.fadeFrom:Lerp(weapon, smoothstep(math.clamp(fade, 0, 1)))
	end
	animator.lastWeapon = weapon
	return { weapon = weapon, parts = parts, hands = hands, visible = visible, events = events }
end

return WeaponAnimations
