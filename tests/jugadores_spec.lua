--[[
  R-70: dos jugadores a la vez en la misma máquina, pantalla partida.

  J1 solo con W/A/D (A izquierda, D derecha, W salta); J2 solo con las flechas.
  El espacio ya no salta. Cada jugador tiene su propio mundo, y cada mundo se
  pinta en su mitad (J1 arriba, J2 abajo) escalado para que el nivel quepa entero.

  Se prueba lo que se ve desde fuera: dónde acaba cada jugador al pulsar teclas,
  dónde cae cada mitad y hasta dónde llega el jugador con el panel visible.
]]
return function (t)
  local motor = require("src.motor")
  local jugadores = require("src.jugadores")
  local DT = 1 / 60
  local ANCHO_PANEL = 360

  local NIVEL = {
    nombre = "Llano",
    ancho = 960, alto = 540,
    inicio = { x = 400, y = 100 },
    bloques = { { x = 0, y = 500, w = 960, h = 40 } },
  }

  -- Un teclado de mentira con esas teclas pulsadas.
  local function teclado(...)
    local pulsadas = {}
    for _, k in ipairs({ ... }) do pulsadas[k] = true end
    return function (tecla) return pulsadas[tecla] == true end
  end

  -- Dos mundos asentados en el suelo.
  local function dosMundos()
    local mundos = { motor.nuevo(NIVEL), motor.nuevo(NIVEL) }
    for _ = 1, 60 do
      for _, m in ipairs(mundos) do m:actualizar(DT, {}) end
    end
    return mundos
  end

  -- Unos frames con esas teclas, cada mundo con su entrada.
  local function jugar(mundos, frames, ...)
    local estaPulsada = teclado(...)
    for _ = 1, frames do
      local entradas = jugadores.entradas(estaPulsada)
      for i, m in ipairs(mundos) do m:actualizar(DT, entradas[i]) end
    end
  end

  local function foto(m)
    local j = m.jugador
    return { x = j.x, y = j.y }
  end

  t("dos jugadores: con solo A, el 1 va a la izquierda y el 2 no se mueve", function (esperar)
    local ms = dosMundos()
    local a1, a2 = foto(ms[1]), foto(ms[2])
    jugar(ms, 20, "a")
    esperar(ms[1].jugador.x < a1.x, "J1 va a la izquierda (x " .. a1.x .. " -> " .. ms[1].jugador.x .. ")")
    esperar(ms[2].jugador.x == a2.x and ms[2].jugador.y == a2.y, "J2 no se mueve")
    ms = dosMundos()
    jugar(ms, 20, "d")
    esperar(ms[1].jugador.x > a1.x, "con D, J1 va a la derecha")
    esperar(ms[2].jugador.x == a2.x, "con D, J2 no se mueve")
  end)

  t("dos jugadores: con solo la flecha izquierda, se mueve el 2 y no el 1", function (esperar)
    local ms = dosMundos()
    local a1, a2 = foto(ms[1]), foto(ms[2])
    jugar(ms, 20, "left")
    esperar(ms[2].jugador.x < a2.x, "J2 va a la izquierda (x " .. a2.x .. " -> " .. ms[2].jugador.x .. ")")
    esperar(ms[1].jugador.x == a1.x and ms[1].jugador.y == a1.y, "J1 no se mueve")
    ms = dosMundos()
    jugar(ms, 20, "right")
    esperar(ms[2].jugador.x > a2.x, "con la flecha derecha, J2 va a la derecha")
    esperar(ms[1].jugador.x == a1.x, "con la flecha derecha, J1 no se mueve")
  end)

  t("dos jugadores: W hace saltar al 1 y la flecha arriba al 2, cada uno sin el otro", function (esperar)
    local ms = dosMundos()
    local y1, y2 = ms[1].jugador.y, ms[2].jugador.y
    jugar(ms, 10, "w")
    esperar(ms[1].jugador.y < y1, "con W salta J1 (y " .. y1 .. " -> " .. ms[1].jugador.y .. ")")
    esperar(ms[2].jugador.y == y2, "con W, J2 sigue en el suelo")
    ms = dosMundos()
    jugar(ms, 10, "up")
    esperar(ms[2].jugador.y < y2, "con la flecha arriba salta J2")
    esperar(ms[1].jugador.y == y1, "con la flecha arriba, J1 sigue en el suelo")
  end)

  t("dos jugadores: el espacio no hace saltar a nadie", function (esperar)
    local ms = dosMundos()
    local a1, a2 = foto(ms[1]), foto(ms[2])
    jugar(ms, 10, "space")
    esperar(ms[1].jugador.y == a1.y and ms[1].jugador.x == a1.x, "J1 no salta con espacio")
    esperar(ms[2].jugador.y == a2.y and ms[2].jugador.x == a2.x, "J2 no salta con espacio")
  end)

  t("dos jugadores: los dos mundos son independientes", function (esperar)
    local ms = dosMundos()
    local a2 = foto(ms[2])
    jugar(ms, 15, "a", "w")
    jugar(ms, 40, "d")
    ms[1]:reiniciar()
    jugar(ms, 10, "w")
    esperar(ms[2].jugador.x == a2.x and ms[2].jugador.y == a2.y,
      "lo que hace J1 nunca mueve a J2 (J2 en " .. ms[2].jugador.x .. "," .. ms[2].jugador.y .. ")")
    esperar(ms[1].jugador ~= ms[2].jugador, "cada mundo tiene su propio jugador")
    jugar(ms, 90)  -- que J1 aterrice antes de mirar dónde está
    local a1 = foto(ms[1])
    jugar(ms, 30, "left", "up")
    esperar(ms[1].jugador.x == a1.x and ms[1].jugador.y == a1.y, "lo que hace J2 nunca mueve a J1")
  end)

  t("dos jugadores: las dos mitades no se pisan y en cada una cabe el nivel entero", function (esperar)
    for _, tam in ipairs({ { 960, 540 }, { 1460, 1080 }, { 800, 900 } }) do
      local W, H = tam[1], tam[2]
      local v1, v2 = jugadores.vista(1, W, H, NIVEL), jugadores.vista(2, W, H, NIVEL)
      local donde = (" (%dx%d)"):format(W, H)
      esperar(v1.y + v1.h <= v2.y, "J1 arriba, J2 abajo, sin solaparse" .. donde)
      for i, v in ipairs({ v1, v2 }) do
        esperar(v.x >= 0 and v.y >= 0 and v.x + v.w <= W and v.y + v.h <= H,
          "la mitad " .. i .. " está dentro de la ventana" .. donde)
        esperar(v.h <= H / 2, "la mitad " .. i .. " mide como mucho media ventana" .. donde)
        esperar(NIVEL.ancho * v.escala <= v.w and NIVEL.alto * v.escala <= v.h,
          "el nivel cabe entero en la mitad " .. i .. donde)
        esperar(v.escala > 0, "la escala es positiva" .. donde)
      end
    end
    -- Y aprovecha el sitio: en 960x540 cada mitad es de 270 de alto, escala 0.5.
    local v = jugadores.vista(1, 960, 540, NIVEL)
    esperar(math.abs(v.escala - 0.5) < 1e-9, "en 960x540 la escala es 0.5 (es " .. v.escala .. ")")
  end)

  -- Hasta dónde llega el jugador yendo a la derecha con ese límite.
  local function hastaDonde(limite)
    local m = motor.nuevo(NIVEL)
    m.limite = limite
    for _ = 1, 300 do m:actualizar(DT, { derecha = true }) end
    return m.jugador.x + m.jugador.w
  end

  t("dos jugadores: la pared del panel, en coordenadas del mundo", function (esperar)
    local v = jugadores.vista(1, 1460, 1080, NIVEL)
    esperar(v.escala == 1, "en 1460x1080 la escala es 1 (es " .. v.escala .. ")")
    local lim = jugadores.limite(v, 1460, ANCHO_PANEL, true, NIVEL)
    esperar(lim == 1100, "con escala 1 la pared está en 1100 (está en " .. tostring(lim) .. ")")

    -- Más estrecho que el nivel: la pared queda dentro y el jugador se para ahí.
    local v2 = jugadores.vista(1, 1000, 1080, NIVEL)
    local lim2 = jugadores.limite(v2, 1000, ANCHO_PANEL, true, NIVEL)
    local llega = hastaDonde(lim2)
    esperar(math.abs(llega * v2.escala - (1000 - ANCHO_PANEL)) < 1e-6,
      "en pantalla se para justo antes del panel (llega a " .. llega * v2.escala .. ")")

    -- 960x540: escala 0.5, el nivel ocupa 480 px y el panel empieza en 600.
    local v3 = jugadores.vista(2, 960, 540, NIVEL)
    local lim3 = jugadores.limite(v3, 960, ANCHO_PANEL, true, NIVEL)
    esperar(hastaDonde(lim3) == 960, "en 960x540 se juega el nivel entero (llega a " .. hastaDonde(lim3) .. ")")

    -- Sin panel, la pared es el borde del nivel.
    local lim4 = jugadores.limite(v2, 1000, ANCHO_PANEL, false, NIVEL)
    esperar(lim4 == NIVEL.ancho, "sin panel la pared es el ancho del nivel (es " .. tostring(lim4) .. ")")
    esperar(hastaDonde(lim4) == 960, "sin panel se llega al borde del nivel")
  end)
end
