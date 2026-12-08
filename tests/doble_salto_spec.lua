--[[
  R-23: el doble salto. Solo se prueba lo que se ve desde fuera (posición,
  velocidad y enSuelo a través de `actualizar`), nunca contadores internos.

  Reglas:
    1. Desde el suelo, dos saltos: el despegue y UNO en el aire. Un tercero no hace nada.
    2. Caerse de una plataforma sin saltar: ningún salto en el aire (pasado el coyote).
    3. Coyote: pulsar justo después de salirse del borde es salto desde el suelo,
       así que después aún queda uno en el aire.
    4. Al aterrizar se recupera todo.

  Un salto se nota en que vy pasa a ser negativa (hacia arriba) justo tras la
  pulsación, cuando antes era >= 0.
]]
return function (t)
  local motor = require("src.motor")
  local DT = 1 / 60

  -- Un mundo alto: una plataforma a media altura (x 100..300, y 500) sobre un
  -- suelo muy abajo (y 960). Así "en el aire" dura de sobra y no aterriza sin querer.
  local SUELO_Y = 960
  local function mundo()
    return motor.nuevo({
      nombre = "Doble salto",
      ancho = 960, alto = 1000,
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
    j.x, j.y, j.vy = 700, SUELO_Y - j.h, 0
    for _ = 1, 30 do m:actualizar(DT, {}) end
    return m
  end

  -- Asentado encima de la plataforma alta.
  local function enLaPlataforma()
    local m = mundo()
    for _ = 1, 120 do m:actualizar(DT, {}) end
    return m
  end

  -- Mantiene saltar hasta que deja de subir (vy >= 0). Devuelve la y más alta (la menor).
  local function subirHastaArriba(m)
    local j = m.jugador
    local cima = j.y
    for _ = 1, 120 do
      m:actualizar(DT, { saltar = true })
      cima = math.min(cima, j.y)
      if j.vy >= 0 then break end
    end
    return cima
  end

  -- Suelta un fotograma y vuelve a pulsar. Devuelve vy justo antes y justo después.
  local function pulsarEnElAire(m)
    local j = m.jugador
    m:actualizar(DT, { saltar = false })
    local antes = j.vy
    m:actualizar(DT, { saltar = true })
    return antes, j.vy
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

  t("doble salto: desde el suelo despega y en el aire un segundo salto vuelve a impulsar", function (esperar)
    local m = enElSuelo()
    local j = m.jugador
    esperar(j.enSuelo, "empieza apoyado en el suelo")
    m:actualizar(DT, { saltar = true })
    esperar(j.vy < 0, "el primer salto despega")
    subirHastaArriba(m)
    esperar(not j.enSuelo, "está en el aire, en lo alto del primer salto")
    local antes, despues = pulsarEnElAire(m)
    esperar(antes >= 0, "antes de pulsar ya bajaba (vy = " .. antes .. ")")
    esperar(despues < 0, "el segundo salto en el aire lo impulsa hacia arriba (vy = " .. despues .. ")")
  end)

  t("doble salto: un tercer salto en el aire no hace nada", function (esperar)
    local m = enElSuelo()
    local j = m.jugador
    m:actualizar(DT, { saltar = true })
    subirHastaArriba(m)
    local _, despues = pulsarEnElAire(m)
    esperar(despues < 0, "el segundo salto sí impulsa (requisito para esta prueba)")
    subirHastaArriba(m)
    esperar(not j.enSuelo, "sigue en el aire, en lo alto del segundo salto")
    local antes, tercero = pulsarEnElAire(m)
    esperar(tercero >= antes, "el tercer salto no lo frena ni lo sube (vy " .. antes .. " -> " .. tercero .. ")")
    esperar(tercero >= 0, "sigue bajando tras el tercer intento")
  end)

  t("doble salto: llega más alto que un salto simple", function (esperar)
    local s = enElSuelo()
    local y0 = s.jugador.y
    s:actualizar(DT, { saltar = true })
    local cimaSimple = subirHastaArriba(s)

    local d = enElSuelo()
    d:actualizar(DT, { saltar = true })
    subirHastaArriba(d)
    pulsarEnElAire(d)
    local cimaDoble = subirHastaArriba(d)

    local simple, doble = y0 - cimaSimple, y0 - cimaDoble
    esperar(doble > simple + 50,
      ("con el doble salto sube bastante más (simple %.0f px, doble %.0f px)"):format(simple, doble))
  end)

  t("doble salto: caerse de una plataforma y saltar en el aire no cuenta", function (esperar)
    local m = enLaPlataforma()
    local j = m.jugador
    esperar(j.enSuelo, "empieza apoyado en la plataforma alta")
    esperar(salirseDelBorde(m), "se sale por el borde derecho")
    -- ~0.15 s cayendo: ya pasó el coyote (0.08 s) y el suelo queda a ~400 px.
    for _ = 1, 9 do m:actualizar(DT, {}) end
    esperar(not j.enSuelo and j.y + j.h < SUELO_Y - 200, "sigue en el aire, lejos del suelo")
    local antes = j.vy
    m:actualizar(DT, { saltar = true })
    esperar(antes > 0, "estaba cayendo")
    esperar(j.vy > antes, "pulsar en el aire tras caerse no salta (vy " .. antes .. " -> " .. j.vy .. ")")
    for _ = 1, 5 do m:actualizar(DT, { saltar = true }) end
    esperar(j.vy > 0, "y sigue cayendo")
  end)

  t("doble salto: con coyote cuenta como salto desde el suelo y queda uno en el aire", function (esperar)
    local m = enLaPlataforma()
    local j = m.jugador
    esperar(salirseDelBorde(m), "se sale por el borde derecho")
    -- ~0.05 s después de salirse: dentro del coyote (0.08 s).
    for _ = 1, 2 do m:actualizar(DT, {}) end
    m:actualizar(DT, { saltar = true })
    esperar(j.vy < 0, "con coyote, pulsar salta (vy = " .. j.vy .. ")")
    subirHastaArriba(m)
    esperar(not j.enSuelo, "en lo alto del salto con coyote")
    local antes, despues = pulsarEnElAire(m)
    esperar(antes >= 0, "antes de pulsar ya bajaba")
    esperar(despues < 0, "tras un salto con coyote se permite el salto en el aire (vy = " .. despues .. ")")
  end)

  t("doble salto: al aterrizar se recupera", function (esperar)
    local m = enElSuelo()
    local j = m.jugador
    -- Primera tanda: doble salto completo.
    m:actualizar(DT, { saltar = true })
    subirHastaArriba(m)
    pulsarEnElAire(m)
    -- Suelta y espera a aterrizar.
    local aterrizo = false
    for _ = 1, 300 do
      m:actualizar(DT, {})
      if j.enSuelo then aterrizo = true; break end
    end
    esperar(aterrizo, "vuelve al suelo")
    for _ = 1, 10 do m:actualizar(DT, {}) end
    -- Segunda tanda: despega y vuelve a tener el salto en el aire.
    m:actualizar(DT, { saltar = true })
    esperar(j.vy < 0, "vuelve a despegar desde el suelo")
    subirHastaArriba(m)
    local antes, despues = pulsarEnElAire(m)
    esperar(antes >= 0, "antes de pulsar ya bajaba")
    esperar(despues < 0, "tras aterrizar, el salto en el aire vuelve a estar disponible (vy = " .. despues .. ")")
  end)
end
