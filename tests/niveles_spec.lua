--[[
  Los niveles salen de niveles.json. Aquí se prueba lo que pasa con el texto
  (bien formado, roto, a medias) y que un mundo hecho con un nivel se juega en
  ese nivel y no en otro.
]]
return function (t)
  local niveles = require("src.niveles")
  local motor = require("src.motor")

  local DOS_NIVELES = [[
  { "niveles": [
    { "nombre": "Uno", "ancho": 960, "alto": 540, "inicio": { "x": 80, "y": 100 },
      "bloques": [ { "x": 0, "y": 500, "w": 960, "h": 40 } ] },
    { "nombre": "Dos", "ancho": 1200, "alto": 700, "inicio": { "x": 600, "y": 50 },
      "bloques": [ { "x": 500, "y": 300, "w": 300, "h": 20 },
                   { "x": 0, "y": 660, "w": 1200, "h": 40 } ] }
  ] }]]

  t("un JSON bien formado da todos sus niveles, en orden", function (esperar)
    local lista, err = niveles.leer(DOS_NIVELES)
    esperar(lista ~= nil, "devolvió nil: " .. tostring(err))
    if not lista then return end
    esperar(#lista == 2, "dos niveles, no " .. #lista)
    esperar(lista[1].nombre == "Uno" and lista[2].nombre == "Dos", "en el orden del fichero")
    esperar(#lista[2].bloques == 2, "con sus bloques")
  end)

  -- Un nivel válido distinto por índice: el nombre y el inicio dicen cuál es.
  local function jsonConNiveles(cuantos)
    local partes = {}
    for i = 1, cuantos do
      partes[i] = ([[{ "nombre": "N%d", "ancho": 960, "alto": 540, "inicio": { "x": %d, "y": 100 },
        "bloques": [ { "x": 0, "y": 500, "w": 960, "h": 40 } ] }]]):format(i, 10 * i)
    end
    return '{ "niveles": [' .. table.concat(partes, ",") .. '] }'
  end

  t("con más de 9 niveles se leen sin error los 9 primeros, en orden", function (esperar)
    local ok, lista, err = pcall(niveles.leer, jsonConNiveles(12))
    esperar(ok, "lanzó: " .. tostring(lista))
    esperar(lista ~= nil, "devolvió nil: " .. tostring(err))
    if not lista then return end
    esperar(#lista == 9, "nueve niveles, no " .. #lista)
    for i = 1, 9 do
      esperar(lista[i] and lista[i].nombre == "N" .. i, "el " .. i .. " es N" .. i)
    end
  end)

  t("la tecla de un número elige ese nivel si existe; si no, ninguno", function (esperar)
    local lista = niveles.leer(jsonConNiveles(3))
    esperar(niveles.indiceParaTecla(lista, "2") == 2, "2 con tres niveles: el 2")
    esperar(niveles.indiceParaTecla(lista, "1") == 1 and niveles.indiceParaTecla(lista, "3") == 3,
      "1 y 3 también")
    esperar(niveles.indiceParaTecla(lista, "5") == nil, "5 con tres niveles: ninguno")
    esperar(niveles.indiceParaTecla(lista, "0") == nil, "0 no es un nivel")
    esperar(niveles.indiceParaTecla(lista, "a") == nil, "una letra: ninguno")
    esperar(niveles.indiceParaTecla(lista, "space") == nil, "otra tecla: ninguno")
    esperar(niveles.indiceParaTecla(lista, "kp2") == nil, "solo la fila de números")
  end)

  t("ir a un nivel con su tecla lo empieza de cero", function (esperar)
    local lista = niveles.leer(DOS_NIVELES)
    local i = niveles.indiceParaTecla(lista, "2")
    esperar(i == 2, "la tecla 2 elige el nivel 2")
    local m = motor.nuevo(lista[i])
    -- Se juega un rato: corre, salta y queda en el aire, lejos del inicio.
    for _ = 1, 120 do m:actualizar(1 / 60, { derecha = true }) end
    for _ = 1, 5 do m:actualizar(1 / 60, { derecha = true, saltar = true }) end
    esperar(m.jugador.x ~= 600 or m.jugador.y ~= 50, "se ha movido")
    -- Lo mismo que hace main.lua al pulsar la tecla (aunque sea el nivel actual).
    m = motor.nuevo(lista[niveles.indiceParaTecla(lista, "2")])
    local j = m.jugador
    esperar(j.x == 600 and j.y == 50, ("en el inicio del nivel, no en %s,%s"):format(j.x, j.y))
    esperar(j.vx == 0 and j.vy == 0, ("sin velocidad: %s,%s"):format(j.vx, j.vy))
    esperar(lista[2].inicio.x == 600 and lista[2].inicio.y == 50, "el nivel no se tocó al jugarlo")
  end)

  t("un JSON roto da un error, no revienta", function (esperar)
    local ok, lista, err = pcall(niveles.leer, '{ "niveles": [ { "nombre": ')
    esperar(ok, "lanzó: " .. tostring(lista))
    esperar(lista == nil and type(err) == "string", "tendría que devolver nil y el motivo")
  end)

  t("un bloque sin alguno de x/y/w/h da un error que dice cuál", function (esperar)
    local lista, err = niveles.leer([[{ "niveles": [ { "ancho": 960, "alto": 540,
      "inicio": { "x": 80, "y": 100 },
      "bloques": [ { "x": 0, "y": 500, "w": 960, "h": 40 }, { "x": 1, "y": 2, "w": 3 } ] } ] }]])
    esperar(lista == nil, "no debería aceptarlo")
    esperar(err and err:find("bloque 2") ~= nil, "el motivo señala el bloque: " .. tostring(err))
  end)

  t("sin niveles, o con el inicio fuera del nivel, no vale", function (esperar)
    esperar(niveles.leer('{ "niveles": [] }') == nil, "lista vacía")
    esperar(niveles.leer('{ "otra": 1 }') == nil, "sin lista")
    esperar(niveles.leer([[{ "niveles": [ { "ancho": 960, "alto": 540,
      "inicio": { "x": 2000, "y": 100 },
      "bloques": [ { "x": 0, "y": 500, "w": 960, "h": 40 } ] } ] }]]) == nil, "inicio fuera")
  end)

  t("el niveles.json del repo se lee sin errores", function (esperar)
    local texto = love.filesystem.read("niveles.json")
    esperar(texto ~= nil, "no está niveles.json")
    local lista, err = niveles.leer(texto or "")
    esperar(lista ~= nil and #lista >= 1, "no se pudo leer: " .. tostring(err))
  end)

  t("un mundo hecho con un nivel empieza en su inicio y cae en su suelo", function (esperar)
    local lista = niveles.leer(DOS_NIVELES)
    local m = motor.nuevo(lista[2])
    esperar(m.ancho == 1200 and m.alto == 700, "el tamaño es el del nivel")
    esperar(m.jugador.x == 600 and m.jugador.y == 50, "empieza en el inicio del nivel")
    for _ = 1, 200 do m:actualizar(1 / 60, {}) end
    esperar(m.jugador.enSuelo, "tendría que estar apoyado")
    esperar(m.jugador.y + m.jugador.h == 300, "sobre el bloque de y=300, no en otro sitio: " ..
      tostring(m.jugador.y + m.jugador.h))
  end)

  t("caerse de un nivel grande vuelve a su inicio, no antes", function (esperar)
    local lista = niveles.leer(DOS_NIVELES)
    local m = motor.nuevo(lista[2])
    m.jugador.y = 650   -- más abajo que el 540 de la ventana, pero dentro del nivel
    m:actualizar(1 / 60, {})
    esperar(m.jugador.y ~= m.inicio.y, "dentro del nivel no se reinicia")
    m.jugador.x, m.jugador.y = 900, 700 + 300
    m:actualizar(1 / 60, {})
    esperar(m.jugador.x == 600 and m.jugador.y == 50, "por debajo del nivel, vuelve al inicio")
  end)

  --[[
    Que cada nivel del fichero se puede acabar. No hay meta en el juego, así
    que "acabar" es llegar a pisar el último bloque del nivel, y los bloques
    van en el orden en que se recorren. Lo juega un jugador de mentira que solo
    usa izquierda, derecha y saltar, con la pared del panel puesta (x = 600):
    si un nivel necesita algo de detrás del panel, aquí falla.
  ]]
  local LIMITE_CON_PANEL = 960 - 360

  local function sobre(m, p)
    local j = m.jugador
    return j.enSuelo and j.y + j.h == p.y and j.x + j.w > p.x and j.x < p.x + p.w
  end

  -- Juega el nivel yendo de cada bloque al siguiente. Devuelve si llegó al
  -- último, el índice del bloque más lejano que pisó y el primero que pisó.
  local function jugar(nivel, pasos)
    local m = motor.nuevo(nivel)
    m.limite = LIMITE_CON_PANEL
    local j, ps = m.jugador, m.plataformas
    local destino, lejos, apartarse, primero = nil, 0, false, nil
    for _ = 1, pasos do
      local apoyo
      for i, p in ipairs(ps) do
        if sobre(m, p) then apoyo = i end
      end
      if apoyo then
        primero = primero or apoyo
        if apoyo > lejos then lejos = apoyo end
        if apoyo == #ps then return true, lejos, primero end
        destino = apoyo + 1
      end
      -- Tras empezar (o tras caerse y volver al inicio) espera a aterrizar.
      if j.x == m.inicio.x and j.y == m.inicio.y then destino = nil end
      local d = destino and ps[destino]
      if not d then m:actualizar(1 / 60, {}) goto siguiente end
      local centro, centroD = j.x + j.w / 2, d.x + d.w / 2
      -- Hueco horizontal entre el jugador y el destino (0 si ya se pisan en x).
      local hueco = math.max(d.x - (j.x + j.w), j.x - (d.x + d.w), 0)
      local debajo = j.y + j.h > d.y
      local entrada = {}
      local haciaDerecha = centroD > centro
      if apoyo and debajo and hueco == 0 then apartarse = true end
      if apartarse and (hueco >= 20 or not apoyo) then apartarse = false end
      if apartarse then
        -- Debajo del destino solo se daría con la cabeza: sale de ahí primero.
        entrada.derecha, entrada.izquierda = not haciaDerecha, haciaDerecha
      else
        if math.abs(centroD - centro) > 4 then
          entrada.derecha, entrada.izquierda = haciaDerecha, not haciaDerecha
        end
        if apoyo then
          local s = ps[apoyo]
          local seAcaba = (haciaDerecha and centro > s.x + s.w) or (not haciaDerecha and centro < s.x)
          entrada.saltar = seAcaba or hueco <= 30
        else
          -- En el aire mantiene el botón mientras sube (soltarlo corta el
          -- salto) y lo suelta al bajar, para poder volver a pulsarlo al caer.
          entrada.saltar = j.vy < 0
        end
      end
      m:actualizar(1 / 60, entrada)
      ::siguiente::
    end
    return false, lejos, primero
  end

  local textoRepo = love.filesystem.read("niveles.json")
  local delRepo = textoRepo and niveles.leer(textoRepo) or {}

  -- R-13 pedía tres; R-82, que llegó después, pide dejar uno solo.
  t("niveles.json trae al menos un nivel, y ninguno repetido", function (esperar)
    esperar(#delRepo >= 1, "hay " .. #delRepo)
    local vistos = {}
    for _, n in ipairs(delRepo) do
      local huella = {}
      for _, b in ipairs(n.bloques) do
        huella[#huella + 1] = ("%s,%s,%s,%s"):format(b.x, b.y, b.w, b.h)
      end
      huella = table.concat(huella, ";")
      esperar(not vistos[huella], n.nombre .. " tiene los mismos bloques que " .. tostring(vistos[huella]))
      vistos[huella] = n.nombre
    end
  end)

  for i, nivel in ipairs(delRepo) do
    t(("el nivel %d (%s) se puede acabar: se llega a pisar su último bloque"):format(i, nivel.nombre), function (esperar)
      local llego, lejos, primero = jugar(nivel, 3600)
      esperar(primero ~= #nivel.bloques, "empieza ya encima del último bloque: no hay nada que jugar")
      esperar(llego, ("se quedó en el bloque %d de %d"):format(lejos, #nivel.bloques))
    end)
  end
end
