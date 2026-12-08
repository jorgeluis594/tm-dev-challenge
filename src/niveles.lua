--[[
  Los niveles, a partir del texto de `niveles.json`. **Lua puro**.

  Aquí no se abre ningún fichero: recibe el texto y devuelve los niveles, o
  `nil` y el motivo. Así se prueba sin disco y sin ventana, y quien lo llama
  (main.lua) decide qué hacer si el fichero no está o viene roto.

  Formato:
    { "niveles": [ { "nombre": "…", "ancho": 960, "alto": 540,
                     "inicio": { "x": 80, "y": 100 },
                     "bloques": [ { "x": 0, "y": 500, "w": 960, "h": 40 }, … ] } ] }

  Coordenadas absolutas, en el tamaño fijo del propio nivel. El suelo es un
  bloque más.
]]
local json = require("src.json")

local niveles = {}

-- Uno por tecla, del 1 al 9. Si el fichero trae más, se leen los 9 primeros
-- y el resto se ignora sin error.
niveles.MAX = 9

local function numero(v) return type(v) == "number" and v == v end

--- Comprueba un nivel y devuelve una copia limpia, o `nil` y el motivo.
local function leerNivel(n, i)
  local donde = ("nivel %d"):format(i)
  if type(n) ~= "table" then return nil, donde .. ": no es un objeto" end
  if type(n.nombre) == "string" and n.nombre ~= "" then
    donde = ("nivel %d (%s)"):format(i, n.nombre)
  end
  if not (numero(n.ancho) and n.ancho > 0 and numero(n.alto) and n.alto > 0) then
    return nil, donde .. ": ancho y alto tienen que ser números positivos"
  end
  local ini = n.inicio
  if type(ini) ~= "table" or not (numero(ini.x) and numero(ini.y)) then
    return nil, donde .. ": falta inicio con x e y numéricos"
  end
  if ini.x < 0 or ini.x >= n.ancho or ini.y < 0 or ini.y >= n.alto then
    return nil, donde .. ": el inicio está fuera del nivel"
  end
  if type(n.bloques) ~= "table" or #n.bloques == 0 then
    return nil, donde .. ": no tiene bloques"
  end
  local bloques = {}
  for k, b in ipairs(n.bloques) do
    if type(b) ~= "table" or not (numero(b.x) and numero(b.y) and numero(b.w) and numero(b.h)) then
      return nil, ("%s, bloque %d: necesita x, y, w y h numéricos"):format(donde, k)
    end
    if b.w <= 0 or b.h <= 0 then
      return nil, ("%s, bloque %d: w y h tienen que ser positivos"):format(donde, k)
    end
    bloques[k] = { x = b.x, y = b.y, w = b.w, h = b.h }
  end
  return {
    nombre = type(n.nombre) == "string" and n.nombre ~= "" and n.nombre or ("Nivel " .. i),
    ancho = n.ancho, alto = n.alto,
    inicio = { x = ini.x, y = ini.y },
    bloques = bloques,
  }
end

--- Del texto JSON a la lista de niveles. Devuelve la lista, o `nil` y el motivo.
--- Nunca lanza: un fichero roto es un mensaje, no un juego caído.
function niveles.leer(texto)
  local datos, err = json.decodificar(texto)
  if datos == nil then return nil, "niveles.json no es JSON válido: " .. tostring(err) end
  if type(datos) ~= "table" or type(datos.niveles) ~= "table" or #datos.niveles == 0 then
    return nil, "niveles.json: hace falta una lista \"niveles\" con al menos un nivel"
  end
  local lista = {}
  for i, n in ipairs(datos.niveles) do
    if i > niveles.MAX then break end
    local nivel, motivo = leerNivel(n, i)
    if not nivel then return nil, "niveles.json, " .. motivo end
    lista[i] = nivel
  end
  return lista
end

--- Qué nivel elige una tecla: "1".."9" da ese índice si el nivel existe;
--- cualquier otra tecla, o un número sin nivel, da `nil` (no pasa nada).
function niveles.indiceParaTecla(lista, tecla)
  local n = type(tecla) == "string" and tecla:match("^[1-9]$") and tonumber(tecla)
  if n and lista and lista[n] then return n end
  return nil
end

return niveles
