--[[
  R-70: dos jugadores a la vez en la misma máquina, pantalla partida. **Lua puro**.

  Hardcodeado a dos a propósito: J1 arriba con W/A/D, J2 abajo con las flechas.
  Cada uno tiene su propio mundo (`motor.nuevo`), así que el motor no sabe que
  hay dos. Aquí vive lo que decide quién obedece a qué tecla y dónde se pinta
  cada mitad; main.lua solo lo conecta con love.*.
]]
local jugadores = {}

jugadores.N = 2
jugadores.ETIQUETAS = { "J1 · WASD", "J2 · flechas" }

-- Las teclas de cada uno. Ninguna compartida: el espacio ya no salta.
local TECLAS = {
  { izquierda = "a",    derecha = "d",     saltar = "w" },
  { izquierda = "left", derecha = "right", saltar = "up" },
}

--- La entrada de cada jugador. `estaPulsada(tecla)` dice si esa tecla está
--- apretada (en el juego, love.keyboard.isDown).
function jugadores.entradas(estaPulsada)
  local res = {}
  for i, t in ipairs(TECLAS) do
    res[i] = {
      izquierda = estaPulsada(t.izquierda) and true or false,
      derecha = estaPulsada(t.derecha) and true or false,
      saltar = estaPulsada(t.saltar) and true or false,
    }
  end
  return res
end

--- Dónde se pinta el mundo del jugador i (1 arriba, 2 abajo) en una ventana W×H:
--- { x, y, w, h } es su mitad, y `escala` la que hace que el nivel quepa entero.
--- El nivel va pegado a la izquierda de su mitad, como antes en la ventana:
--- así la pared del panel sigue saliendo del ancho de la ventana.
function jugadores.vista(i, W, H, nivel)
  local h = H / 2
  return {
    x = 0, y = (i - 1) * h, w = W, h = h,
    escala = math.min(W / nivel.ancho, h / nivel.alto),
  }
end

--- La pared del panel (R-01) en coordenadas del mundo. Con el panel visible,
--- justo antes de él en pantalla; sin panel, el borde del nivel. El motor ya
--- la recorta al ancho del nivel.
function jugadores.limite(vista, W, anchoPanel, panelVisible, nivel)
  if not panelVisible then return nivel.ancho end
  return (W - anchoPanel) / vista.escala
end

return jugadores
