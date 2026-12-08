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

local GRAVEDAD = 1800      -- px/s²
local VELOCIDAD = 260      -- px/s en horizontal
local IMPULSO = 620        -- px/s al saltar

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
      -- Cada escalón sube 90 px: el salto llega a unos 107 (IMPULSO² / 2·GRAVEDAD),
      -- así que con más de eso la plataforma se ve pero no se alcanza.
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
  m.jugador = { x = nivel.inicio.x, y = nivel.inicio.y, vx = 0, vy = 0, w = 28, h = 36, enSuelo = false }
  -- Se copian: el mundo no toca los datos del nivel, que se reutilizan al volver a él.
  m.plataformas = {}
  for i, b in ipairs(nivel.bloques) do
    m.plataformas[i] = { x = b.x, y = b.y, w = b.w, h = b.h }
  end
  m.inicio = { x = nivel.inicio.x, y = nivel.inicio.y }
  return m
end

local function solapan(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

--- Un paso de simulación. `entrada` es { izquierda, derecha, saltar }.
function motor:actualizar(dt, entrada)
  local j = self.jugador
  entrada = entrada or {}

  j.vx = 0
  if entrada.izquierda then j.vx = -VELOCIDAD end
  if entrada.derecha then j.vx = VELOCIDAD end
  if entrada.saltar and j.enSuelo then
    j.vy = -IMPULSO
    j.enSuelo = false
  end

  j.vy = j.vy + GRAVEDAD * dt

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
end

return motor
