--[[
  El motor del juego: física, colisiones y estado. **Lua puro**.

  Aquí no se llama a `love.*` a propósito. Todo lo que decide qué pasa vive en
  este fichero, y por eso se puede probar sin abrir una ventana: `love . --test`
  corre los tests contra este módulo en medio segundo.

  Lo que pinta está en `pintar.lua`. Si te ves llamando a love.graphics desde
  aquí, casi seguro que la lógica se está mezclando con el dibujo.
]]

local motor = {}
motor.__index = motor

local VELOCIDAD = 260      -- px/s en horizontal

-- El salto se define por cómo se siente, no por la gravedad: una altura y lo
-- que tarda en llegar arriba. De ahí salen la gravedad y el impulso:
--   G_SUBIDA = 2·h / t²   (≈ 2550 px/s²)
--   IMPULSO  = 2·h / t    (≈ 770 px/s)
-- Bajando, el doble de gravedad: cae con peso en vez de flotar.
-- Ojo: integrar por pasos pierde ≈ IMPULSO·dt/2 de altura, así que el salto
-- real llega a ~109 px a 60 fps y ~102 a 30. Los niveles tienen escalones de
-- hasta 90 px: no bajes ALTURA_SALTO sin mirarlos.
local ALTURA_SALTO = 115   -- px
local TIEMPO_SUBIDA = 0.30 -- s hasta lo más alto
local G_SUBIDA = 2 * ALTURA_SALTO / TIEMPO_SUBIDA ^ 2
local IMPULSO = 2 * ALTURA_SALTO / TIEMPO_SUBIDA
local G_CAIDA = 2 * G_SUBIDA
-- Tope de velocidad cayendo. Además, a dt = 1/30 baja 30 px por paso como mucho,
-- y con eso no atraviesa una plataforma de 18 px más el alto del jugador.
local V_MAX_CAIDA = 900    -- px/s
local COYOTE = 0.08        -- s: aún puede saltar justo después de salirse del borde
local BUFFER = 0.10        -- s: una pulsación justo antes de aterrizar salta al aterrizar

--- El nivel de siempre, en datos: lo que se usa si no llega otro.
--- Mismo formato que cada entrada de `niveles.json` (ver src/niveles.lua).
function motor.nivelPorDefecto(ancho, alto)
  ancho, alto = ancho or 960, alto or 540
  return {
    nombre = "Escalones",
    ancho = ancho, alto = alto,
    inicio = { x = 80, y = 100 },
    bloques = {
      { x = 0,   y = alto - 40,  w = ancho, h = 40 },   -- el suelo
      -- Cada escalón sube 90 px: el salto llega a unos 109 (102 a 30 fps; ver
      -- ALTURA_SALTO), así que con más de eso la plataforma se ve pero no se alcanza.
      { x = 220, y = alto - 130, w = 180, h = 18 },
      { x = 480, y = alto - 220, w = 200, h = 18 },
    },
  }
end

--- Un mundo nuevo, con su suelo y sus plataformas.
---   motor.nuevo(nivel)         un nivel ya validado (src/niveles.lua)
---   motor.nuevo(ancho, alto)   el nivel por defecto a ese tamaño
---   motor.nuevo()              el nivel por defecto a 960×540
function motor.nuevo(ancho, alto)
  local nivel
  if type(ancho) == "table" then nivel = ancho
  else nivel = motor.nivelPorDefecto(ancho, alto) end

  local m = setmetatable({}, motor)
  m.nombre = nivel.nombre
  m.ancho, m.alto = nivel.ancho, nivel.alto
  -- Hasta dónde puede llegar por la derecha. Por defecto, el borde del nivel;
  -- quien lo crea puede acercarlo (p. ej. hasta antes del panel).
  m.limite = m.ancho
  m.jugador = { x = nivel.inicio.x, y = nivel.inicio.y, vx = 0, vy = 0, w = 28, h = 36, enSuelo = false,
    saltarAntes = false, coyote = 0, buffer = 0, saltoAereo = false }
  -- Se copian: el mundo no toca los datos del nivel, que se reutilizan al volver a él.
  m.plataformas = {}
  for i, b in ipairs(nivel.bloques) do
    m.plataformas[i] = { x = b.x, y = b.y, w = b.w, h = b.h }
  end
  m.inicio = { x = nivel.inicio.x, y = nivel.inicio.y }
  m.pausado = false
  return m
end

local function solapan(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

--- Con P: pausa o quita la pausa (R-50).
function motor:alternarPausa()
  self.pausado = not self.pausado
end

--- Un paso de simulación. `entrada` es { izquierda, derecha, saltar }.
function motor:actualizar(dt, entrada)
  local j = self.jugador
  entrada = entrada or {}

  -- R-50: en pausa no se mueve nada; es la única comprobación de pausa del motor.
  -- Solo se apunta si el salto está apretado, para que mantenerlo durante la
  -- pausa no cuente como pulsación nueva al despausar.
  if self.pausado then
    j.saltarAntes = entrada.saltar and true or false
    return self
  end

  j.vx = 0
  if entrada.izquierda then j.vx = -VELOCIDAD end
  if entrada.derecha then j.vx = VELOCIDAD end

  -- Salta al pulsar, no al mantener: mantener apretado no vuelve a saltar al caer.
  local pulsa = entrada.saltar and not j.saltarAntes
  j.saltarAntes = entrada.saltar and true or false
  if pulsa then j.buffer = BUFFER end
  -- En el suelo no queda salto en el aire guardado: solo lo da despegar saltando
  -- (también con coyote). Caerse de un borde sin saltar no da ninguno (R-23).
  if j.enSuelo then j.coyote, j.saltoAereo = COYOTE, false end
  if j.buffer > 0 and j.coyote > 0 then
    j.vy = -IMPULSO
    j.enSuelo = false
    j.buffer, j.coyote = 0, 0
    j.saltoAereo = true
  elseif pulsa and j.saltoAereo then
    -- El salto en el aire: mismo impulso que uno normal, y se gasta la pulsación
    -- para que no salte otra vez al aterrizar.
    j.vy = -IMPULSO
    j.buffer, j.saltoAereo = 0, false
  end
  j.buffer = math.max(0, j.buffer - dt)
  j.coyote = math.max(0, j.coyote - dt)

  -- Subiendo con el botón apretado, gravedad suave; si lo suelta (o ya baja),
  -- la fuerte: así un toque da un salto corto.
  local g = (j.vy < 0 and entrada.saltar) and G_SUBIDA or G_CAIDA
  j.vy = math.min(j.vy + g * dt, V_MAX_CAIDA)

  -- Se mueve un eje cada vez: así una colisión en X no se come la de Y, que es
  -- de donde salen los bugs de atravesar esquinas.
  j.x = j.x + j.vx * dt
  for _, p in ipairs(self.plataformas) do
    if solapan(j, p) then
      if j.vx > 0 then j.x = p.x - j.w elseif j.vx < 0 then j.x = p.x + p.w end
    end
  end

  j.y = j.y + j.vy * dt
  j.enSuelo = false
  for _, p in ipairs(self.plataformas) do
    if solapan(j, p) then
      if j.vy > 0 then
        j.y = p.y - j.h
        j.vy = 0
        j.enSuelo = true
      elseif j.vy < 0 then
        j.y = p.y + p.h
        j.vy = 0
      end
    end
  end

  -- No se sale por los lados.
  if j.x < 0 then j.x = 0 end
  local limite = math.min(self.limite or self.ancho, self.ancho)
  if j.x + j.w > limite then j.x = limite - j.w end

  -- Si se cae del mundo, vuelve a empezar.
  if j.y > self.alto + 200 then self:reiniciar() end

  return self
end

function motor:reiniciar()
  local j = self.jugador
  j.x, j.y, j.vx, j.vy, j.enSuelo = self.inicio.x, self.inicio.y, 0, 0, false
  j.coyote, j.buffer, j.saltoAereo = 0, 0, false
end

return motor
