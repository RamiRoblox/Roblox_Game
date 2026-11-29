--!strict
-- Efectos visuales y sonoros de las armas (solo cosmético, vive en el cliente).
-- No decide daño ni impactos: dibuja lo que el servidor ya resolvió.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local WeaponConfig = require(game:GetService("ReplicatedStorage").Shared.Weapons.WeaponConfig)

local FLASH_NAME = "WeaponMuzzleFlash"
local LIGHT_NAME = "WeaponMuzzleLight"
local SOUND_NAME = "WeaponFireSound"

local MIN_TRACER_TIME = 0.03
local TRACER_LENGTH = 3
local CASING_LIFETIME = 0.7
local MAGAZINE_BIND = "WeaponMagazineDrop" -- prefijo del BindToRenderStep de cada cargador que cae

local WeaponEffects = {}

local effectsFolder: Folder? = nil
local dropCount = 0 -- para que cada cargador que cae tenga su propio nombre de bind

local function getEffectsFolder(): Folder
	if effectsFolder and effectsFolder.Parent then
		return effectsFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "WeaponEffects"
	folder.Parent = Workspace
	effectsFolder = folder
	return folder
end

-- Attachment suelto en el mundo (colgado de Terrain) para efectos que no siguen a ningún arma.
local function makeWorldAttachment(position: Vector3, lifetime: number): Attachment
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = Workspace.Terrain
	Debris:AddItem(attachment, lifetime)
	return attachment
end

local function makeFlashEmitter(): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = FLASH_NAME
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.05, 0.1)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.fromRGB(255, 130, 40))
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.EmissionDirection = Enum.NormalId.Front
	return emitter
end

local function flashAt(attachment: Attachment)
	local emitter = attachment:FindFirstChild(FLASH_NAME)
	if not emitter or not emitter:IsA("ParticleEmitter") then
		emitter = makeFlashEmitter()
		emitter.Parent = attachment
	end
	(emitter :: ParticleEmitter):Emit(6)

	local light = attachment:FindFirstChild(LIGHT_NAME)
	if not light or not light:IsA("PointLight") then
		local newLight = Instance.new("PointLight")
		newLight.Name = LIGHT_NAME
		newLight.Color = Color3.fromRGB(255, 190, 110)
		newLight.Brightness = 3
		newLight.Range = 12
		newLight.Enabled = false
		newLight.Parent = attachment
		light = newLight
	end
	local pointLight = light :: PointLight
	pointLight.Enabled = true
	task.delay(0.05, function()
		if pointLight.Parent then
			pointLight.Enabled = false
		end
	end)
end

local function playFireSound(attachment: Attachment, soundId: string)
	if soundId == "" then
		return
	end
	local sound = attachment:FindFirstChild(SOUND_NAME)
	if not sound or not sound:IsA("Sound") then
		local newSound = Instance.new("Sound")
		newSound.Name = SOUND_NAME
		newSound.SoundId = soundId
		newSound.RollOffMaxDistance = 300
		newSound.RollOffMinDistance = 15
		newSound.Volume = 0.8
		newSound.Parent = attachment
		sound = newSound
	end
	local fireSound = sound :: Sound
	fireSound.PlaybackSpeed = 0.95 + math.random() * 0.1
	fireSound.TimePosition = 0
	fireSound:Play()
end

-- Cartucho que sale despedido por la ventana de eyección (dura menos de un segundo).
local function ejectCasing(ejection: Attachment)
	local casing = Instance.new("Part")
	casing.Size = Vector3.new(0.08, 0.08, 0.25)
	casing.Color = Color3.fromRGB(205, 160, 60)
	casing.Material = Enum.Material.Metal
	casing.CanCollide = false
	casing.CanTouch = false
	casing.CanQuery = false
	casing.CastShadow = false
	casing.CFrame = ejection.WorldCFrame
	casing.Parent = getEffectsFolder()
	local side = ejection.WorldCFrame.RightVector
	casing.AssemblyLinearVelocity = side * (9 + math.random() * 3) + Vector3.new(0, 7 + math.random() * 2, 0)
	casing.AssemblyAngularVelocity = Vector3.new(math.random() * 30, math.random() * 30, math.random() * 30)
	Debris:AddItem(casing, CASING_LIFETIME)
end

-- Cargador viejo que cae al recargar (solo lo ve quien recarga): una copia de la pieza del viewmodel que cae en el
-- espacio de la cámara, como el viewmodel. Así se ve caer el tiempo justo aunque el jugador gire o camine, como en
-- la referencia; con la gravedad del mundo (196 studs/s²) saldría de pantalla en menos de 0,1 s.
-- `velocity` (studs/s) va en ejes de la cámara (X derecha, Y arriba, Z atrás); `gravity` (studs/s²) tira hacia
-- abajo de la cámara; `spin` (rad/s) es el giro alrededor de un eje al azar; `lifetime` en segundos.
function WeaponEffects.dropMagazine(
	mag: BasePart,
	camera: Camera,
	velocity: Vector3,
	gravity: number,
	spin: number,
	lifetime: number
): ()
	local cloned = mag:Clone()
	if not cloned or not cloned:IsA("BasePart") then
		return -- la pieza no se puede clonar (Archivable apagado): sin cargador que cae, el resto sigue igual
	end
	local copy = cloned
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("Constraint") or descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanTouch = false
	copy.CanQuery = false
	copy.CastShadow = false
	copy.LocalTransparencyModifier = 0 -- la pieza original está escondida justo en este momento
	copy.CFrame = mag.CFrame
	copy.Parent = camera -- local, como el viewmodel

	local start = camera.CFrame:ToObjectSpace(mag.CFrame) -- dónde estaba respecto de la cámara
	local axis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	axis = if axis.Magnitude > 0.01 then axis.Unit else Vector3.xAxis
	dropCount += 1
	local bindName = `{MAGAZINE_BIND}{dropCount}`
	local startTime = os.clock()
	-- Después del viewmodel (Camera + 2), con la cámara ya en su lugar de este frame: si no, tiembla al girar.
	RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 3, function()
		local t = os.clock() - startTime
		if t >= lifetime or not copy.Parent then
			RunService:UnbindFromRenderStep(bindName)
			copy:Destroy()
			return
		end
		local offset = velocity * t + Vector3.new(0, -0.5 * gravity * t * t, 0)
		copy.CFrame = camera.CFrame * CFrame.new(offset) * start * CFrame.fromAxisAngle(axis, spin * t)
	end)
end

-- Busca el arma (Tool) con ese nombre en el personaje del tirador.
local function findTool(shooter: Model?, toolName: string): Tool?
	if not shooter then
		return nil
	end
	local tool = shooter:FindFirstChild(toolName)
	if tool and tool:IsA("Tool") then
		return tool
	end
	return nil
end

-- Fogonazo + luz + sonido en `muzzle` y cartucho saliendo de `ejection`. El tirador local lo usa con los
-- attachments de su viewmodel. `origin` es el respaldo si no hay attachment de cañón.
function WeaponEffects.playMuzzleFrom(muzzle: Attachment?, ejection: Attachment?, toolName: string, origin: Vector3): ()
	local stats = WeaponConfig.get(toolName)
	if not stats then
		return
	end
	if muzzle then
		flashAt(muzzle)
		playFireSound(muzzle, stats.fireSoundId)
	else
		local fallback = makeWorldAttachment(origin, 1)
		flashAt(fallback)
		playFireSound(fallback, stats.fireSoundId)
	end
	if ejection then
		ejectCasing(ejection)
	end
end

-- Lo mismo, buscando el cañón en la Tool que tiene en la mano `shooter`. Se usa cuando dispara otro jugador
-- (o si el tirador local no tiene viewmodel). `origin` es el respaldo si no se encuentra el arma.
function WeaponEffects.playMuzzle(shooter: Model?, toolName: string, origin: Vector3): ()
	local tool = findTool(shooter, toolName)
	local handle = if tool then tool:FindFirstChild("Handle") else nil
	local muzzle = if handle then handle:FindFirstChild("Muzzle_Att") else nil
	local ejection = if handle then handle:FindFirstChild("Ejection_Att") else nil
	WeaponEffects.playMuzzleFrom(
		if muzzle and muzzle:IsA("Attachment") then muzzle else nil,
		if ejection and ejection:IsA("Attachment") then ejection else nil,
		toolName,
		origin
	)
end

local function impactAt(position: Vector3, normal: Vector3, hitHumanoid: boolean)
	local attachment = makeWorldAttachment(position, 1)
	attachment.WorldCFrame = CFrame.lookAt(position, position + normal)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.15, 0.35)
	sparks.Speed = NumberRange.new(8, 18)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.EmissionDirection = Enum.NormalId.Front
	if hitHumanoid then
		sparks.Color = ColorSequence.new(Color3.fromRGB(210, 40, 40))
		sparks.LightEmission = 0.2
	else
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 130), Color3.fromRGB(255, 120, 40))
	end
	sparks.Parent = attachment
	sparks:Emit(if hitHumanoid then 12 else 8)
end

-- Bala trazadora: un destello que viaja del cañón al punto de impacto y, al llegar, el impacto.
function WeaponEffects.playBullet(
	origin: Vector3,
	endPosition: Vector3,
	normal: Vector3,
	hitHumanoid: boolean,
	speed: number
): ()
	local offset = endPosition - origin
	local distance = offset.Magnitude
	if distance < 0.1 then
		impactAt(endPosition, normal, hitHumanoid)
		return
	end
	local direction = offset.Unit
	local length = math.min(TRACER_LENGTH, distance)

	local tracer = Instance.new("Part")
	tracer.Size = Vector3.new(0.06, 0.06, length)
	tracer.Color = Color3.fromRGB(255, 215, 120)
	tracer.Material = Enum.Material.Neon
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanTouch = false
	tracer.CanQuery = false
	tracer.CastShadow = false
	tracer.CFrame = CFrame.lookAt(origin, endPosition) * CFrame.new(0, 0, -length / 2)
	tracer.Parent = getEffectsFolder()

	-- El centro viaja hasta quedar justo antes del impacto.
	local finalCenter = endPosition - direction * (length / 2)
	local travelTime = math.max(distance / math.max(speed, 1), MIN_TRACER_TIME)
	local tween = TweenService:Create(
		tracer,
		TweenInfo.new(travelTime, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.lookAt(finalCenter, finalCenter + direction) }
	)
	tween.Completed:Once(function()
		tracer:Destroy()
		impactAt(endPosition, normal, hitHumanoid)
	end)
	tween:Play()
end

return WeaponEffects
