--[[
  R-50: con P se pausa y se despausa. Mientras está en pausa no se mueve nada.

  Se prueba lo que se ve desde fuera: x, y, vx, vy, enSuelo y si salta o no,
  a través de `alternarPausa` y `actualizar`. Nunca los contadores internos.

  Reglas:
    1. En pausa, `actualizar` no cambia nada, pulse lo que pulse.
    2. Al despausar sigue exactamente como si la pausa no hubiera existido.
    3. Los tiempos (coyote, buffer) tampoco corren en pausa.
    4. Pulsar salto en pausa no hace nada, y mantenerlo hasta despausar no cuenta
       como pulsación nueva: hay que soltar y volver a pulsar.
    5. P dos veces lo deja como estaba.
]]
return function (t)
  local motor = require("src.motor")
  local DT = 1 / 60

  -- Un mundo muy alto: una plataforma (x 100..300, y 500) sobre un suelo muy
  -- abajo (y 1960). Cayendo medio segundo desde la plataforma (~370 px) no llega
  -- al suelo, así que "en el aire" dura de sobra.
  local SUELO_Y = 1960
  local function mundo()
    return motor.nuevo({
      nombre = "Pausa",
      ancho = 960, alto = 2000,
      inicio = { x = 150, y = 400 },
      bloques = {
        { x = 0,   y = SUELO_Y, w = 960, h = 40 },  -- el suelo
        { x = 100, y = 500,     w = 200, h = 18 },  -- la plataforma alta
      },
    })
  end

  -- Asentado en el suelo, lejos de la plataforma alta.
  local function enElSuelo()
    local m = mundo()
    local j = m.jugador
    j.x, j.y, j.vy = 500, SUELO_Y - j.h, 0
    for _ = 1, 30 do m:actualizar(DT, {}) end
    return m
  end

  -- Asentado encima de la plataforma alta.
  local function enLaPlataforma()
    local m = mundo()
    for _ = 1, 120 do m:actualizar(DT, {}) end
    return m
  end

  -- Camina a la derecha hasta salirse del borde de la plataforma, sin saltar.
  local function salirseDelBorde(m)
    local j = m.jugador
    for _ = 1, 240 do
      m:actualizar(DT, { derecha = true })
      if not j.enSuelo then return true end
    end
    return false
  end

  local function foto(m)
    local j = m.jugador
    return { x = j.x, y = j.y, vx = j.vx, vy = j.vy, enSuelo = j.enSuelo }
  end

  local function igual(a, b)
    return a.x == b.x and a.y == b.y and a.vx == b.vx and a.vy == b.vy and a.enSuelo == b.enSuelo
  end

  local function describir(f)
    return ("x=%.3f y=%.3f vx=%.3f vy=%.3f enSuelo=%s"):format(f.x, f.y, f.vx, f.vy, tostring(f.enSuelo))
  end

  t("pausa: en pausa no se mueve nada", function (esperar)
    local m = enElSuelo()
    local j = m.jugador
    -- Salta hacia la derecha y se para a media subida.
    for _ = 1, 6 do m:actualizar(DT, { derecha = true, saltar = true }) end
    esperar(not j.enSuelo and j.vy < 0 and j.vx > 0, "está a media subida y yendo a la derecha (requisito)")
    m:alternarPausa()
    local antes = foto(m)
    for i = 1, 60 do
      m:actualizar(DT, { izquierda = i % 2 == 0, derecha = i % 3 ~= 0, saltar = i % 2 == 1 })
    end
    local despues = foto(m)
    esperar(igual(antes, despues),
      "nada cambia en pausa (antes " .. describir(antes) .. ", después " .. describir(despues) .. ")")
  end)

  t("pausa: al despausar sigue igual que sin pausa", function (esperar)
    local entrada = { derecha = true, saltar = true }
    local a, b = enElSuelo(), enElSuelo()
    for _ = 1, 5 do
      a:actualizar(DT, entrada)
      b:actualizar(DT, entrada)
    end
    esperar(not a.jugador.enSuelo, "la pausa llega a media subida (requisito)")
    a:alternarPausa()
    for _ = 1, 20 do a:actualizar(DT, entrada) end
    a:alternarPausa()
    for _ = 1, 25 do
      a:actualizar(DT, entrada)
      b:actualizar(DT, entrada)
    end
    local fa, fb = foto(a), foto(b)
    esperar(fa.x == fb.x and fa.y == fb.y and fa.vy == fb.vy,
      "con pausa acaba igual que sin ella (con " .. describir(fa) .. ", sin " .. describir(fb) .. ")")
  end)

  t("pausa: los temporizadores no corren en pausa (el coyote sigue ahí al despausar)", function (esperar)
    -- Sin pausa: medio segundo después de salirse del borde ya no puede saltar.
    local c = enLaPlataforma()
    esperar(salirseDelBorde(c), "se sale por el borde derecho (control)")
    for _ = 1, 30 do c:actualizar(DT, {}) end
    esperar(not c.jugador.enSuelo, "sigue en el aire medio segundo después (control)")
    local antes = c.jugador.vy
    c:actualizar(DT, { saltar = true })
    esperar(c.jugador.vy >= antes, "sin pausa, medio segundo después ya no salta (control; vy " .. antes .. " -> " .. c.jugador.vy .. ")")

    -- Con pausa: el mismo medio segundo, pero en pausa, no gasta el coyote.
    local m = enLaPlataforma()
    local j = m.jugador
    esperar(salirseDelBorde(m), "se sale por el borde derecho")
    m:alternarPausa()
    for _ = 1, 30 do m:actualizar(DT, {}) end
    m:alternarPausa()
    m:actualizar(DT, { saltar = true })
    esperar(j.vy < 0, "tras la pausa aún quedaba coyote y salta (vy = " .. j.vy .. ")")
  end)

  t("pausa: pulsar salto en pausa no hace nada, ni al despausar si se mantiene", function (esperar)
    local m = enElSuelo()
    local j = m.jugador
    esperar(j.enSuelo, "empieza apoyado en el suelo")
    local y0 = j.y
    m:alternarPausa()
    for _ = 1, 30 do m:actualizar(DT, { saltar = true }) end
    esperar(j.vy == 0 and j.enSuelo and j.y == y0, "en pausa no salta")
    m:alternarPausa()
    local salto = false
    for _ = 1, 20 do
      m:actualizar(DT, { saltar = true })
      if j.vy ~= 0 or not j.enSuelo then salto = true end
    end
    esperar(not salto, "mantener el salto desde la pausa no cuenta como pulsación nueva (vy = " .. j.vy .. ")")
    esperar(j.y == y0, "sigue a la misma altura")
    m:actualizar(DT, { saltar = false })
    m:actualizar(DT, { saltar = true })
    esperar(j.vy < 0, "al soltar y volver a pulsar, salta (vy = " .. j.vy .. ")")
  end)

  t("pausa: P dos veces vuelve a dejarlo como estaba", function (esperar)
    local m = enElSuelo()
    local j = m.jugador
    esperar(m.pausado == false, "empieza sin pausa")
    m:alternarPausa()
    esperar(m.pausado == true, "con una P queda en pausa")
    m:alternarPausa()
    esperar(m.pausado == false, "con otra P se quita la pausa")
    local x0 = j.x
    for _ = 1, 10 do m:actualizar(DT, { derecha = true }) end
    esperar(j.x > x0, "vuelve a moverse (x " .. x0 .. " -> " .. j.x .. ")")
    m:actualizar(DT, { saltar = true })
    esperar(j.vy < 0, "y vuelve a saltar (vy = " .. j.vy .. ")")
  end)
end
