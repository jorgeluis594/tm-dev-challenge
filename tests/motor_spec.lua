--[[
  Los casos de demo. Son de verdad y pasan: sirven para ver cómo se prueba esto
  y para que tengas una red desde el minuto uno.

  Añade los tuyos aquí mismo. Se corren con `love . --test`, sin instalar nada.
]]
return function (t)
  local motor = require("src.motor")

  t("el jugador cae con la gravedad", function (esperar)
    local m = motor.nuevo()
    local y0 = m.jugador.y
    m:actualizar(0.1, {})
    esperar(m.jugador.y > y0, "debería haber bajado")
  end)

  t("el suelo lo para", function (esperar)
    local m = motor.nuevo()
    for _ = 1, 200 do m:actualizar(1 / 60, {}) end
    esperar(m.jugador.enSuelo, "tendría que estar en el suelo")
    esperar(m.jugador.y + m.jugador.h <= m.alto - 40 + 0.5, "no atraviesa el suelo")
  end)

  t("solo salta si está apoyado", function (esperar)
    local m = motor.nuevo()
    for _ = 1, 200 do m:actualizar(1 / 60, {}) end
    m:actualizar(1 / 60, { saltar = true })
    esperar(m.jugador.vy < 0, "el salto le da impulso hacia arriba")
    local vy = m.jugador.vy
    m:actualizar(1 / 60, { saltar = true })
    esperar(m.jugador.vy > vy, "en el aire, saltar otra vez no hace nada")
  end)

  t("no se sale por los lados", function (esperar)
    local m = motor.nuevo()
    for _ = 1, 600 do m:actualizar(1 / 60, { izquierda = true }) end
    esperar(m.jugador.x >= 0, "se quedó dentro por la izquierda")
  end)

  t("no pasa del límite de la derecha", function (esperar)
    local m = motor.nuevo(960, 540)
    m.limite = 600
    for _ = 1, 600 do m:actualizar(1 / 60, { derecha = true }) end
    esperar(m.jugador.x + m.jugador.w <= 600, "se queda antes del límite")
    esperar(m.jugador.x + m.jugador.w >= 599, "llega hasta el límite, no se para antes")
  end)

  t("caerse del mundo devuelve al inicio", function (esperar)
    local m = motor.nuevo()
    m.jugador.y = m.alto + 400
    m:actualizar(1 / 60, {})
    esperar(m.jugador.y == m.inicio.y, "vuelve donde empezó")
  end)

  -- Apoyado encima de la plataforma `p`, no solo a su altura.
  local function sobre(m, p)
    local j = m.jugador
    return j.enSuelo and j.y + j.h == p.y and j.x + j.w > p.x and j.x < p.x + p.w
  end

  t("desde el suelo se sube a la primera plataforma", function (esperar)
    local m = motor.nuevo()
    local p1 = m.plataformas[2]
    for _ = 1, 200 do m:actualizar(1 / 60, {}) end
    local llego = false
    local j = m.jugador
    for _ = 1, 600 do
      -- Corre y salta (y mantiene) al acercarse: mantener ya no repite el salto.
      m:actualizar(1 / 60, { derecha = true, saltar = j.x + j.w > p1.x - 40 })
      if sobre(m, p1) then llego = true; break end
    end
    esperar(llego, "saltando hacia la derecha tendría que acabar encima")
  end)

  t("desde la primera plataforma se sube a la segunda", function (esperar)
    local m = motor.nuevo()
    local p1, p2 = m.plataformas[2], m.plataformas[3]
    local j = m.jugador
    -- Colocado en el borde derecho de la primera, ya apoyado.
    j.x, j.y, j.vy = p1.x + p1.w - j.w, p1.y - j.h, 0
    m:actualizar(1 / 60, {})
    esperar(sobre(m, p1), "empieza apoyado en la primera")
    local llego = false
    m:actualizar(1 / 60, { derecha = true, saltar = true })
    for _ = 1, 120 do
      -- Mantiene el botón: soltarlo subiendo corta el salto.
      m:actualizar(1 / 60, { derecha = true, saltar = true })
      if sobre(m, p2) then llego = true; break end
    end
    esperar(llego, "un salto hacia la derecha tendría que dejarlo encima")
  end)
  -- R-17: el salto con peso. Se mide a 60 fps y a 30 (el tope de dt en main.lua).
  local PASOS = { 1 / 60, 1 / 30 }

  -- Un mundo con el jugador ya apoyado en el suelo del nivel por defecto.
  local function apoyado(dt)
    local m = motor.nuevo()
    for _ = 1, 200 do m:actualizar(dt, {}) end
    return m
  end

  -- Salta desde el suelo manteniendo el botón `frames` pasos (nil = siempre).
  -- Devuelve la altura máxima, el tiempo hasta ella y el tiempo en el aire.
  local function saltar(dt, frames)
    local m = apoyado(dt)
    local j = m.jugador
    local y0, minY, n, tCima = j.y, j.y, 0, 0
    repeat
      n = n + 1
      m:actualizar(dt, { saltar = frames == nil or n <= frames })
      if j.y < minY then minY, tCima = j.y, n * dt end
    until j.enSuelo or n > 600
    return y0 - minY, tCima, n * dt
  end

  t("R-17: manteniendo el salto sube entre 100 y 120 px (60 y 30 fps)", function (esperar)
    for _, dt in ipairs(PASOS) do
      local h = saltar(dt)
      esperar(h >= 100 and h <= 120, ("a dt=%.4f sube %.1f px"):format(dt, h))
    end
  end)

  t("R-17: cae con peso: baja antes de lo que sube y está menos en el aire", function (esperar)
    for _, dt in ipairs(PASOS) do
      local _, tCima, tAire = saltar(dt)
      local tBajada = tAire - tCima
      esperar(tBajada < tCima, ("a dt=%.4f baja en %.3f s y sube en %.3f s"):format(dt, tBajada, tCima))
      -- 0.69 s es lo que duraba en el aire antes de R-17.
      esperar(tAire < 0.69, ("a dt=%.4f está %.3f s en el aire"):format(dt, tAire))
    end
  end)

  t("R-17: un toque corto salta claramente menos que mantener", function (esperar)
    for _, dt in ipairs(PASOS) do
      local largo, corto = saltar(dt), saltar(dt, 1)
      esperar(corto < 0.7 * largo, ("a dt=%.4f el toque sube %.1f y mantener %.1f"):format(dt, corto, largo))
    end
  end)

  t("R-17: cayendo de muy alto no pasa de 900 px/s ni atraviesa una plataforma fina", function (esperar)
    for _, dt in ipairs(PASOS) do
      local m = motor.nuevo({ nombre = "Pozo", ancho = 960, alto = 3000, inicio = { x = 100, y = 0 },
        bloques = { { x = 0, y = 2900, w = 960, h = 18 } } })
      local j, maxVy = m.jugador, 0
      for _ = 1, math.ceil(6 / dt) do
        m:actualizar(dt, {})
        if j.vy > maxVy then maxVy = j.vy end
        if j.enSuelo then break end
      end
      esperar(maxVy <= 900, ("a dt=%.4f llega a %.1f px/s"):format(dt, maxVy))
      esperar(j.enSuelo and j.y + j.h == 2900, ("a dt=%.4f no se queda en la plataforma"):format(dt))
    end
  end)

  -- Camina hacia la derecha hasta salirse de un saliente y pulsa saltar
  -- `espera` segundos después. Devuelve la vy justo tras pulsar.
  local function saltarTrasBorde(dt, espera)
    local m = motor.nuevo({ nombre = "Saliente", ancho = 960, alto = 1000, inicio = { x = 100, y = 364 },
      bloques = { { x = 0, y = 400, w = 200, h = 40 }, { x = 0, y = 960, w = 960, h = 40 } } })
    local j = m.jugador
    for _ = 1, 10 do m:actualizar(dt, {}) end
    repeat m:actualizar(dt, { derecha = true }) until not j.enSuelo
    local pasado = 0
    while pasado + dt / 2 < espera do
      m:actualizar(dt, { derecha = true })
      pasado = pasado + dt
    end
    m:actualizar(dt, { derecha = true, saltar = true })
    return j.vy
  end

  t("R-17: justo después de salirse del borde aún puede saltar (coyote)", function (esperar)
    for _, dt in ipairs(PASOS) do
      esperar(saltarTrasBorde(dt, 0.05) < 0, ("a dt=%.4f, a 0.05 s del borde no saltó"):format(dt))
      esperar(saltarTrasBorde(dt, 0.15) > 0, ("a dt=%.4f, a 0.15 s del borde saltó"):format(dt))
    end
  end)

  -- Deja caer al jugador al suelo y pulsa saltar (y mantiene) `antes` segundos
  -- antes de tocarlo. Devuelve la vy en el paso siguiente al aterrizaje.
  local function saltarAlCaer(dt, antes)
    local function caer()
      local m = motor.nuevo()
      m.jugador.y = 300
      return m
    end
    local m, n = caer(), 0
    repeat n = n + 1; m:actualizar(dt, {}) until m.jugador.enSuelo
    local pulsa = n - math.floor(antes / dt + 0.5)
    m = caer()
    for i = 1, n + 1 do m:actualizar(dt, { saltar = i >= pulsa }) end
    return m.jugador.vy
  end

  t("R-17: pulsar justo antes de aterrizar salta al aterrizar (buffer)", function (esperar)
    for _, dt in ipairs(PASOS) do
      esperar(saltarAlCaer(dt, 0.06) < 0, ("a dt=%.4f, pulsando 0.06 s antes no saltó"):format(dt))
      esperar(saltarAlCaer(dt, 0.2) == 0, ("a dt=%.4f, pulsando 0.2 s antes saltó"):format(dt))
    end
  end)
end
