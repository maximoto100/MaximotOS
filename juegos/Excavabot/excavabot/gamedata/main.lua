-- =====================================================================
-- EXCAVABOT  -  juego original para MaximotOS (LOVE 11.x)
-- =====================================================================
-- EXCAVABOT es un robot minero. Cava hacia abajo, junta minerales,
-- vendelos en la TIENDA, carga gasolina en la GASOLINERA y mejora tu
-- robot para llegar cada vez mas hondo... hasta el CORAZON DE LA TIERRA.
--   * 5 zonas: TIERRA, ROCA, CUEVA DE CRISTAL, MAGMA y NUCLEO
--   * 8 minerales, 10 reliquias escondidas, bichos en las cuevas
--   * 6 mejoras (taladro, tanque, mochila, blindaje, helice, linterna)
--   * dinamita y teletransporte
--
-- Consola: cruceta/stick mover y cavar (abajo cava), ARRIBA o A vuela,
--          B dinamita, X/Y teletransporte, Start pausa, Select+Start salir
-- PC:      flechas/WASD, Z vuela, X dinamita, C teletransporte, Enter pausa
-- =====================================================================
local W, H = 200, 200
local T = 8                 -- tamano de un cuadro del mapa
local COLS = 25             -- 25 x 8 = 200: la mina cabe justo en la pantalla
local SUP = 10              -- fila de la superficie (arriba es cielo)
local FONDO_MINA = 400      -- metros hasta el corazon de la tierra
local PROF = SUP + FONDO_MINA + 6
local canvas
local escala, offX, offY = 4, 0, 0
local rnd = love.math.random
local tiempo = 0

-- ------------------------------------------------------------------ colores
local C = {
    fondo    = {0.07, 0.07, 0.12},
    panel    = {0.12, 0.12, 0.2},
    negro    = {0, 0, 0},
    blanco   = {1, 1, 1},
    gris     = {0.55, 0.55, 0.65},
    oscuro   = {0.3, 0.3, 0.4},
    rojo     = {1, 0.23, 0.23},
    naranja  = {1, 0.62, 0.11},
    amarillo = {1, 0.91, 0.23},
    verde    = {0.23, 0.82, 0.44},
    azul     = {0.23, 0.55, 1},
    morado   = {0.61, 0.36, 1},
    rosa     = {1, 0.4, 0.8},
    cian     = {0.3, 0.95, 1},
}
local ARCOIRIS = {C.rojo, C.naranja, C.amarillo, C.verde, C.azul, C.morado}

local function color(c, a) love.graphics.setColor(c[1], c[2], c[3], a or 1) end

-- ------------------------------------------------------------------ fuente pixel 3x5 (la misma de los otros juegos)
local GLIFOS = {
    A={"010","101","111","101","101"}, B={"110","101","110","101","110"}, C={"011","100","100","100","011"},
    D={"110","101","101","101","110"}, E={"111","100","110","100","111"}, F={"111","100","110","100","100"},
    G={"011","100","101","101","011"}, H={"101","101","111","101","101"}, I={"111","010","010","010","111"},
    J={"001","001","001","101","010"}, K={"101","101","110","101","101"}, L={"100","100","100","100","111"},
    M={"10001","11011","10101","10001","10001"}, N={"1001","1101","1011","1001","1001"}, O={"010","101","101","101","010"},
    P={"110","101","110","100","100"}, Q={"010","101","101","110","011"}, R={"110","101","110","101","101"},
    S={"011","100","010","001","110"}, T={"111","010","010","010","010"}, U={"101","101","101","101","111"},
    V={"101","101","101","101","010"}, W={"10001","10001","10101","11011","10001"}, X={"101","101","010","101","101"},
    Y={"101","101","010","010","010"}, Z={"111","001","010","100","111"},
    ["0"]={"111","101","101","101","111"}, ["1"]={"010","110","010","010","111"}, ["2"]={"110","001","010","100","111"},
    ["3"]={"110","001","010","001","110"}, ["4"]={"101","101","111","001","001"}, ["5"]={"111","100","110","001","110"},
    ["6"]={"011","100","111","101","111"}, ["7"]={"111","001","010","010","010"}, ["8"]={"111","101","111","101","111"},
    ["9"]={"111","101","111","001","110"}, ["."]={"000","000","000","000","010"}, ["!"]={"010","010","010","000","010"},
    ["-"]={"000","000","111","000","000"}, [":"]={"000","010","000","010","000"}, ["x"]={"000","101","010","101","000"},
    ["+"]={"000","010","111","010","000"}, ["/"]={"001","001","010","100","100"}, ["%"]={"101","001","010","100","101"},
    [","]={"000","000","000","010","100"}, ["?"]={"110","001","010","000","010"}, [">"]={"100","010","001","010","100"},
    ["<"]={"001","010","100","010","001"}, [" "]={"000","000","000","000","000"},
    ["$"]={"011","110","010","011","110"},
}

local function glifo(ch) return GLIFOS[ch] or GLIFOS[ch:upper()] or GLIFOS[" "] end

local function textoAncho(s, t)
    s = tostring(s)
    local w = 0
    for i = 1, #s do w = w + #glifo(s:sub(i, i))[1] + 1 end
    return math.max(0, w - 1) * (t or 1)
end

local function texto(s, x, y, t, col, a)
    t = t or 1
    if col then color(col, a) end
    s = tostring(s)
    x = math.floor(x); y = math.floor(y)
    for i = 1, #s do
        local g = glifo(s:sub(i, i))
        local ancho = #g[1]
        for f = 1, 5 do
            local fila = g[f]
            for c = 1, ancho do
                if fila:sub(c, c) == "1" then
                    love.graphics.rectangle("fill", x + (c - 1) * t, y + (f - 1) * t, t, t)
                end
            end
        end
        x = x + (ancho + 1) * t
    end
end

local function textoCentro(s, y, t, col, a) texto(s, (W - textoAncho(s, t)) / 2, y, t, col, a) end
local function textoSombra(s, x, y, col) texto(s, x + 1, y + 1, 1, C.negro, 0.8); texto(s, x, y, 1, col) end
local function textoCentroSombra(s, y, col) textoSombra(s, (W - textoAncho(s, 1)) / 2, y, col) end

local function textoArcoiris(s, y, t, ondula)
    local x = math.floor((W - textoAncho(s, t)) / 2)
    for i = 1, #s do
        local dy = ondula and math.floor(math.sin(tiempo * 3 + i) * 2) or 0
        local ch = s:sub(i, i)
        texto(ch, x + t, y + dy + t, t, C.negro, 0.6)
        texto(ch, x, y + dy, t, ARCOIRIS[(i - 1) % 6 + 1])
        x = x + (#glifo(ch)[1] + 1) * t
    end
end

-- ------------------------------------------------------------------ sonidos generados
local SFX = {}

local function generar(dur, fn, vol)
    local sr = 22050
    local n = math.floor(dur * sr)
    local sd = love.sound.newSoundData(n, sr, 16, 1)
    for i = 0, n - 1 do
        local t = i / sr
        local env = 1 - i / n
        sd:setSample(i, math.max(-1, math.min(1, fn(t, i / n) * env * (vol or 0.3))))
    end
    return love.audio.newSource(sd, "static")
end

local function cuadrada(f, t) return (math.sin(2 * math.pi * f * t) >= 0) and 1 or -1 end
local function ruido() return love.math.random() * 2 - 1 end

local function cargarSonidos()
    SFX.cavar   = generar(0.07, function(t, p) return ruido() * 0.6 + cuadrada(90 + 40 * p, t) * 0.4 end, 0.09)
    SFX.mineral = generar(0.18, function(t, p) return cuadrada((p < 0.4) and 1046 or 1568, t) end, 0.08)
    SFX.raro    = generar(0.5, function(t, p)
        local notas = {784, 988, 1175, 1568, 1976}
        return cuadrada(notas[math.min(5, math.floor(p * 5) + 1)], t)
    end, 0.11)
    SFX.golpe   = generar(0.08, function(t, p) return cuadrada(150 - 50 * p, t) end, 0.14)
    SFX.danio   = generar(0.25, function(t, p) return cuadrada(300 - 150 * p, t) * ((math.floor(p * 10) % 2 == 0) and 1 or 0.3) end, 0.14)
    SFX.boom    = generar(0.55, function(t, p) return ruido() * (1 - p) + cuadrada(55, t) * 0.5 end, 0.32)
    SFX.menu    = generar(0.04, function(t) return cuadrada(660, t) end, 0.08)
    SFX.compra  = generar(0.4, function(t, p) return cuadrada((p < 0.3) and 988 or 1318, t) end, 0.12)
    SFX.no      = generar(0.18, function(t, p) return cuadrada((p < 0.5) and 220 or 165, t) end, 0.12)
    SFX.gas     = generar(0.5, function(t, p) return ruido() * 0.3 + cuadrada(300 + 500 * p, t) * 0.4 end, 0.09)
    SFX.tele    = generar(0.6, function(t, p) return cuadrada(300 + 1500 * p, t) * ((math.floor(p * 24) % 2 == 0) and 1 or 0.4) end, 0.1)
    SFX.alarma  = generar(0.3, function(t, p) return cuadrada((math.floor(p * 4) % 2 == 0) and 880 or 660, t) end, 0.07)
    SFX.reliquia = generar(0.9, function(t, p)
        local notas = {523, 659, 784, 1046, 1318, 1568, 2093, 2093}
        return cuadrada(notas[math.min(8, math.floor(p * 8) + 1)], t)
    end, 0.12)
    SFX.mecha   = generar(0.1, function(t, p) return ruido() * 0.5 end, 0.06)
    -- motor de la helice: sonido corto que se repite mientras vuelas
    SFX.motor   = generar(0.12, function(t, p) return cuadrada(110 + 20 * math.sin(p * 20), t) * 0.5 + ruido() * 0.2 end, 0.05)
end

-- 4 voces fijas por sonido: se reusan en vez de crear copias nuevas cada vez
local voces = {}
local function sonar(s)
    if not s then return end
    local p = voces[s]
    if not p then p = {i = 0}; voces[s] = p end
    p.i = p.i % 4 + 1
    local v = p[p.i]
    if not v then v = s:clone(); p[p.i] = v end
    v:stop(); v:play()
end

-- ------------------------------------------------------------------ musica generada (chiptune original)
local MUS = {}
local musicaActual = nil

local function componer(bpm, mel, baseMel, bajo, baseBajo, bateria)
    local sr = 22050
    local paso = 60 / bpm / 4
    local porPaso = math.floor(paso * sr)
    local sd = love.sound.newSoundData(porPaso * #mel, sr, 16, 1)
    local fase1, fase2, semilla = 0, 0, 1
    for s = 1, #mel do
        local fm = mel[s] and baseMel * 2 ^ (mel[s] / 12)
        local nb = bajo[(s - 1) % #bajo + 1]
        local fb = nb and baseBajo * 2 ^ (nb / 12)
        for i = 0, porPaso - 1 do
            local p = i / porPaso
            local v = 0
            if fm then
                fase1 = fase1 + fm / sr
                v = v + ((fase1 % 1 < 0.5) and 0.08 or -0.08) * (1 - p * 0.6)
            end
            if fb then
                fase2 = fase2 + fb / sr
                v = v + (4 * math.abs(fase2 % 1 - 0.5) - 1) * 0.16 * (1 - p * 0.3)
            end
            if bateria and s % 2 == 1 and p < 0.25 then
                semilla = (semilla * 1103515245 + 12345) % 2147483648
                v = v + (semilla / 2147483648 - 0.5) * 0.07 * (1 - p * 4)
            end
            sd:setSample((s - 1) * porPaso + i, math.max(-1, math.min(1, v)))
        end
    end
    local src = love.audio.newSource(sd, "static")
    src:setLooping(true)
    return src
end

local function patronBajo(raices)
    local t = {}
    for _, r in ipairs(raices) do
        for k = 0, 15 do
            if k % 4 == 0 then t[#t + 1] = r
            elseif k % 4 == 2 then t[#t + 1] = r + 12
            else t[#t + 1] = false end
        end
    end
    return t
end

local function cargarMusica()
    local _ = false
    MUS.titulo = componer(104,
        {0,_,_,7,_,_,5,_, 4,_,2,_,0,_,_,_, 2,_,_,9,_,_,7,_, 5,_,4,_,2,_,_,_,
         4,_,_,11,_,_,9,_, 7,_,5,_,4,_,2,_, 0,_,2,_,4,_,7,_, 12,_,_,_,_,_,_,_},
        392, patronBajo({0, 2, 4, 0}), 98, false)
    MUS.mina = componer(118,
        {0,_,3,_,5,_,7,_, 5,_,3,_,0,_,_,_, 3,_,5,_,7,_,10,_, 7,_,5,_,3,_,_,_,
         0,_,3,_,5,_,7,_, 10,_,12,_,10,_,7,_, 5,_,3,_,5,_,3,_, 0,_,_,_,_,_,_,_},
        330, patronBajo({0, 3, 5, 0}), 82, true)
    MUS.hondo = componer(92,
        {0,_,_,_,3,_,_,_, 2,_,_,_,_,_,_,_, -2,_,_,_,0,_,_,_, -5,_,_,_,_,_,_,_,
         0,_,_,_,3,_,_,_, 7,_,_,_,6,_,_,_, 3,_,_,_,2,_,_,_, 0,_,_,_,_,_,_,_},
        294, patronBajo({0, -2, -4, -5}), 73, true)
    MUS.tienda = componer(132,
        {0,_,4,_,7,_,4,_, 9,_,7,_,4,_,_,_, 2,_,5,_,9,_,5,_, 11,_,9,_,7,_,_,_,
         0,_,4,_,7,_,12,_, 11,_,9,_,7,_,4,_, 5,_,7,_,4,_,2,_, 0,_,_,_,_,_,_,_},
        440, patronBajo({0, 5, 7, 0}), 110, true)
end

local function tocarMusica(nombre)
    local m = MUS[nombre]
    if m == musicaActual then return end
    if musicaActual then musicaActual:stop() end
    musicaActual = m
    if m then m:setVolume(0.6); m:play() end
end

-- ------------------------------------------------------------------ datos del juego
local ZONAS = {
    {nombre = "TIERRA",           hasta = 70,  tierra = {0.56, 0.36, 0.2},  roca = {0.5, 0.45, 0.42}, hueco = {0.2, 0.12, 0.07}},
    {nombre = "ROCA",             hasta = 150, tierra = {0.47, 0.32, 0.24}, roca = {0.45, 0.42, 0.45}, hueco = {0.15, 0.1, 0.09}},
    {nombre = "CUEVA DE CRISTAL", hasta = 240, tierra = {0.36, 0.27, 0.45}, roca = {0.38, 0.35, 0.55}, hueco = {0.1, 0.07, 0.16}},
    {nombre = "MAGMA",            hasta = 340, tierra = {0.45, 0.2, 0.15},  roca = {0.35, 0.22, 0.2},  hueco = {0.16, 0.05, 0.03}},
    {nombre = "NUCLEO",           hasta = 9999, tierra = {0.2, 0.22, 0.3},  roca = {0.25, 0.25, 0.32}, hueco = {0.04, 0.04, 0.08}},
}
local function zonaDe(m)   -- m = metros bajo la superficie
    for i, z in ipairs(ZONAS) do if m < z.hasta then return i end end
    return #ZONAS
end

-- minerales: la letra del mapa es el numero
local MIN = {
    {nombre = "COBRE",     val = 10,   desde = 2,   hasta = 150, peso = 10,  nec = 1, col = {0.9, 0.5, 0.25}},
    {nombre = "HIERRO",    val = 25,   desde = 15,  hasta = 210, peso = 8,   nec = 1, col = {0.78, 0.78, 0.85}},
    {nombre = "PLATA",     val = 50,   desde = 45,  hasta = 270, peso = 6,   nec = 2, col = {0.92, 0.97, 1}},
    {nombre = "ORO",       val = 100,  desde = 90,  hasta = 340, peso = 5,   nec = 2, col = {1, 0.85, 0.15}},
    {nombre = "ESMERALDA", val = 220,  desde = 140, hasta = 400, peso = 4,   nec = 3, col = {0.2, 0.95, 0.4}},
    {nombre = "RUBI",      val = 450,  desde = 200, hasta = 400, peso = 3,   nec = 3, col = {1, 0.15, 0.3}},
    {nombre = "DIAMANTE",  val = 900,  desde = 260, hasta = 400, peso = 2.5, nec = 4, col = {0.6, 0.97, 1}},
    {nombre = "MAXIMITA",  val = 2000, desde = 320, hasta = 400, peso = 2,   nec = 5, col = {0.85, 0.4, 1}},
}

-- lo que hace cada cuadro: dureza (que tan lento se cava) y nec (nivel de taladro que se necesita)
local CUADRO = {
    t = {dureza = 1, nec = 1},            -- tierra
    r = {dureza = 2, nec = 1},            -- roca
    p = {dureza = 4, nec = 3},            -- granito (necesita taladro 3)
    ["~"] = {dureza = 1, nec = 1},        -- lava: quema
    g = {dureza = 2, nec = 1},            -- roca con gas: explota
    c = {dureza = 1, nec = 1},            -- cofre con reliquia
    n = {dureza = 6, nec = 6},            -- el CORAZON DE LA TIERRA
    b = {dureza = 99, nec = 99},          -- roca del fondo: no se rompe
}
for i, m in ipairs(MIN) do CUADRO[tostring(i)] = {dureza = math.min(4, 1 + math.floor((i - 1) / 2)), nec = m.nec, mineral = i} end

local RELIQUIAS = {
    {m = 22,  nombre = "FOSIL DE PEZ"},
    {m = 50,  nombre = "MONEDA ANTIGUA"},
    {m = 85,  nombre = "DIENTE DE DINO"},
    {m = 120, nombre = "ROBOT ANTIGUO"},
    {m = 160, nombre = "HUEVO DE PIEDRA"},
    {m = 200, nombre = "CORONA PERDIDA"},
    {m = 240, nombre = "MAPA ESTELAR"},
    {m = 285, nombre = "METEORITO"},
    {m = 325, nombre = "CRANEO DE T-REX"},
    {m = 370, nombre = "LLAVE DEL NUCLEO"},
}

local MEJORAS = {
    {id = "taladro",  nombre = "TALADRO",  precios = {0, 200, 750, 2500, 7000, 18000},
     val = {1, 2, 3, 4, 5, 6}, txt = "CAVA MAS RAPIDO Y ROMPE ROCAS DURAS", fmt = "NIVEL %d"},
    {id = "tanque",   nombre = "TANQUE",   precios = {0, 150, 500, 1500, 4500, 12000},
     val = {12, 18, 26, 36, 50, 70}, txt = "MAS GASOLINA PARA BAJAR MAS", fmt = "%d LITROS"},
    {id = "mochila",  nombre = "MOCHILA",  precios = {0, 120, 450, 1400, 4000, 10000},
     val = {8, 12, 18, 26, 36, 50}, txt = "CARGA MAS MINERALES", fmt = "%d COSAS"},
    {id = "blindaje", nombre = "BLINDAJE", precios = {0, 180, 600, 2000, 6000, 15000},
     val = {30, 45, 65, 90, 120, 160}, txt = "AGUANTA MAS GOLPES Y LAVA", fmt = "%d DE VIDA"},
    {id = "helice",   nombre = "HELICE",   precios = {0, 150, 550, 1800, 5000, 13000},
     val = {60, 70, 82, 95, 110, 125}, txt = "VUELA MAS RAPIDO HACIA ARRIBA", fmt = "VELOCIDAD %d"},
    {id = "linterna", nombre = "LINTERNA", precios = {0, 100, 400, 1300, 3800, 9000},
     val = {36, 48, 62, 80, 104, 130}, txt = "VES MAS LEJOS EN LO OSCURO", fmt = "LUZ %d"},
}
local OBJETOS = {
    {id = "dinamita",  nombre = "DINAMITA",  precio = 60,  max = 9, txt = "B: EXPLOTA LO QUE ESTA ALREDEDOR"},
    {id = "teleporte", nombre = "TELEPORTE", precio = 120, max = 5, txt = "X: REGRESAS A LA SUPERFICIE"},
}

-- ------------------------------------------------------------------ guardado
local save
local mapa = {}          -- mapa[fila][columna] = letra
local reliquiaEn = {}    -- "fila,col" -> numero de reliquia

local function porDefecto()
    local s = {dinero = 0, sonido = true, record = 0, corazones = 0, semilla = os.time() % 100000,
        dinamita = 1, teleporte = 0, reliquias = {}, total = 0, carga = {}}
    for _, m in ipairs(MEJORAS) do s[m.id] = 1 end
    return s
end

local function valorDe(id) for _, m in ipairs(MEJORAS) do if m.id == id then return m.val[save[id]] end end end

local function entero(v, min, max, def)
    if type(v) ~= "number" or v ~= v then return def end
    return math.max(min, math.min(max, math.floor(v)))
end

local function mapaTexto()
    local t = {}
    for r = 1, PROF do t[r] = table.concat(mapa[r]) end
    return table.concat(t)
end

local function guardar()
    local partes = {"return {"}
    local function poner(k, v)
        if type(v) == "string" then partes[#partes + 1] = k .. "=\"" .. v .. "\","
        else partes[#partes + 1] = k .. "=" .. tostring(v) .. "," end
    end
    for _, k in ipairs({"dinero", "sonido", "record", "corazones", "semilla", "dinamita", "teleporte", "total"}) do poner(k, save[k]) end
    for _, m in ipairs(MEJORAS) do poner(m.id, save[m.id]) end
    local rel = {}
    for i = 1, #RELIQUIAS do rel[i] = save.reliquias[i] and "1" or "0" end
    poner("reliquias", table.concat(rel))
    local cg = {}
    for i = 1, #MIN do cg[i] = tostring(save.carga[i] or 0) end
    poner("carga", table.concat(cg, ","))
    poner("mapa", mapaTexto())
    partes[#partes + 1] = "}"
    love.filesystem.write("partida.lua", table.concat(partes))
end


-- ------------------------------------------------------------------ la mina
local bichos = {}

local function generarMina(semilla)
    local g = love.math.newRandomGenerator(semilla)
    local function al(a, b) if a then return g:random(a, b) end return g:random() end
    for r = 1, PROF do
        mapa[r] = {}
        for c = 1, COLS do
            local ch = "."
            if r >= SUP then
                local m = r - SUP
                local z = zonaDe(m)
                local x = al()
                if z == 1 then ch = (x < 0.12 and m > 4) and "r" or "t"
                elseif z == 2 then ch = (x < 0.42) and "r" or ((x < 0.47) and "p" or ((x < 0.49) and "g" or "t"))
                elseif z == 3 then ch = (x < 0.5) and "r" or ((x < 0.64) and "p" or ((x < 0.67) and "g" or "t"))
                elseif z == 4 then ch = (x < 0.45) and "r" or ((x < 0.8) and "p" or ((x < 0.83) and "g" or "t"))
                else ch = (x < 0.35) and "r" or ((x < 0.9) and "p" or "t") end
                -- minerales
                if m >= 2 and al() < 0.095 then
                    local total, cand = 0, {}
                    for i, mi in ipairs(MIN) do
                        if m >= mi.desde and m <= mi.hasta then cand[#cand + 1] = i; total = total + mi.peso end
                    end
                    local tiro = al() * total
                    for _, i in ipairs(cand) do
                        tiro = tiro - MIN[i].peso
                        if tiro <= 0 then ch = tostring(i); break end
                    end
                end
                if m < 3 then ch = "t" end   -- arriba siempre tierra facil
            end
            mapa[r][c] = ch
        end
    end
    local function mancha(r0, c0, rad, ch, respeta)
        for r = r0 - rad, r0 + rad do
            for c = c0 - rad, c0 + rad do
                if r > SUP + 3 and r < PROF - 7 and c >= 1 and c <= COLS and (r - r0) ^ 2 + (c - c0) ^ 2 <= rad * rad + 1 then
                    if not (respeta and tonumber(mapa[r][c])) then mapa[r][c] = ch end
                end
            end
        end
    end
    -- cuevas (desde la zona de roca) y lava (magma y nucleo)
    for k = 1, 70 do
        local m = al(80, FONDO_MINA - 12)
        mancha(SUP + m, al(2, COLS - 1), al(1, (m > 150) and 3 or 2), ".", true)
    end
    for k = 1, 45 do
        local m = al(245, FONDO_MINA - 10)
        mancha(SUP + m, al(1, COLS), al(0, 1), "~", false)
    end
    -- reliquias
    reliquiaEn = {}
    for i, rl in ipairs(RELIQUIAS) do
        local r, c = SUP + rl.m + al(0, 6), al(2, COLS - 1)
        mapa[r][c] = "c"
        reliquiaEn[r .. "," .. c] = i
    end
    -- el fondo: roca que no se rompe y la sala del CORAZON
    for r = PROF - 6, PROF do for c = 1, COLS do mapa[r][c] = "b" end end
    local cc = math.ceil(COLS / 2)
    for r = PROF - 9, PROF - 4 do for c = cc - 4, cc + 4 do mapa[r][c] = "." end end
    for c = cc - 4, cc + 4 do mapa[PROF - 10][c] = "p" end
    mapa[PROF - 4][cc] = "n"
    for c = cc - 1, cc + 1, 2 do mapa[PROF - 4][c] = "p" end
end

-- en las partidas guardadas la reliquia se reconoce por su profundidad
local function buscarReliquias()
    reliquiaEn = {}
    for r = SUP, PROF do
        for c = 1, COLS do
            if mapa[r][c] == "c" then
                local m = r - SUP
                local mejor, dist = 1, 9999
                for i, rl in ipairs(RELIQUIAS) do
                    local d = math.abs(rl.m + 3 - m)
                    if d < dist then mejor, dist = i, d end
                end
                reliquiaEn[r .. "," .. c] = mejor
            end
        end
    end
end

local function soltarBichos()
    bichos = {}
    for r = SUP + 80, PROF - 12 do
        for c = 2, COLS - 1 do
            if mapa[r][c] == "." and mapa[r][c - 1] == "." and rnd() < 0.05 and #bichos < 60 then
                bichos[#bichos + 1] = {x = (c - 1) * T + 1, y = (r - 1) * T + 2, vx = (rnd() < 0.5 and -1 or 1) * (14 + rnd() * 14),
                    w = 6, h = 5, fase = rnd() * 6, zona = zonaDe(r - SUP)}
            end
        end
    end
end

local function cargarGuardado()
    save = porDefecto()
    local ok, d = false, nil
    if love.filesystem.getInfo("partida.lua") then
        ok, d = pcall(function() return love.filesystem.load("partida.lua")() end)
    end
    if ok and type(d) == "table" then
        save.dinero = entero(d.dinero, 0, 99999999, 0)
        save.record = entero(d.record, 0, FONDO_MINA, 0)
        save.corazones = entero(d.corazones, 0, 999, 0)
        save.semilla = entero(d.semilla, 0, 99999999, save.semilla)
        save.dinamita = entero(d.dinamita, 0, 9, 1)
        save.teleporte = entero(d.teleporte, 0, 5, 0)
        save.total = entero(d.total, 0, 999999999, 0)
        if type(d.sonido) == "boolean" then save.sonido = d.sonido end
        for _, m in ipairs(MEJORAS) do save[m.id] = entero(d[m.id], 1, 6, 1) end
        if type(d.carga) == "string" then
            local i = 0
            for v in d.carga:gmatch("%d+") do i = i + 1; if i <= #MIN then save.carga[i] = entero(tonumber(v), 0, 99, 0) end end
        end
        if type(d.reliquias) == "string" then
            for i = 1, #RELIQUIAS do save.reliquias[i] = d.reliquias:sub(i, i) == "1" end
        end
        -- el mapa se revisa letra por letra: si esta danado se hace una mina nueva
        if type(d.mapa) == "string" and #d.mapa == COLS * PROF and not d.mapa:find("[^%.trp~gcnb12345678]") then
            for r = 1, PROF do
                mapa[r] = {}
                local fila = d.mapa:sub((r - 1) * COLS + 1, r * COLS)
                for c = 1, COLS do mapa[r][c] = fila:sub(c, c) end
            end
            buscarReliquias()
            soltarBichos()
            return
        end
    end
    generarMina(save.semilla)
    soltarBichos()
end

-- ------------------------------------------------------------------ dibujos de los cuadros (se hacen una vez al empezar)
local ATLAS, QUAD, lote
local TIPOS = {"t", "r", "p", "~", "g", "c", "n", "b", "1", "2", "3", "4", "5", "6", "7", "8", "hueco"}

local function crearAtlas()
    local id = love.image.newImageData(#TIPOS * T, #ZONAS * 3 * T)
    local g = love.math.newRandomGenerator(7)
    local function px(x, y, c, k)
        k = k or 1
        id:setPixel(x, y, math.min(1, c[1] * k), math.min(1, c[2] * k), math.min(1, c[3] * k), 1)
    end
    QUAD = {}
    for ti, tipo in ipairs(TIPOS) do
        QUAD[tipo] = {}
        for z = 1, #ZONAS do
            QUAD[tipo][z] = {}
            local ZZ = ZONAS[z]
            for v = 1, 3 do
                local ox, oy = (ti - 1) * T, ((z - 1) * 3 + v - 1) * T
                local function base(c, varia)
                    for y = 0, T - 1 do for x = 0, T - 1 do px(ox + x, oy + y, c, 1 - varia / 2 + g:random() * varia) end end
                end
                if tipo == "t" or tonumber(tipo) or tipo == "c" then
                    base(ZZ.tierra, 0.18)
                    for k = 1, 3 do px(ox + g:random(0, 7), oy + g:random(0, 7), ZZ.tierra, 0.65) end
                    px(ox + g:random(0, 7), oy + g:random(0, 7), ZZ.tierra, 1.3)
                elseif tipo == "r" or tipo == "g" then
                    base(ZZ.roca, 0.12)
                    for x = 0, 7 do px(ox + x, oy + 7, ZZ.roca, 0.7); px(ox + 7, oy + x, ZZ.roca, 0.75) end
                    for x = 0, 6 do px(ox + x, oy, ZZ.roca, 1.25); px(ox, oy + x, ZZ.roca, 1.2) end
                    local cx = g:random(2, 5)
                    px(ox + cx, oy + 3, ZZ.roca, 0.6); px(ox + cx + 1, oy + 4, ZZ.roca, 0.6)
                elseif tipo == "p" then
                    base({0.32, 0.31, 0.36}, 0.1)
                    for k = 1, 6 do px(ox + g:random(1, 6), oy + g:random(1, 6), {0.62, 0.6, 0.68}) end
                    for x = 0, 7 do px(ox + x, oy + 7, {0.16, 0.15, 0.2}); px(ox + 7, oy + x, {0.16, 0.15, 0.2}) end
                    for x = 0, 6 do px(ox + x, oy, {0.45, 0.44, 0.5}) end
                elseif tipo == "~" then
                    for y = 0, 7 do for x = 0, 7 do
                        local o = math.sin((x + v * 3) * 0.9 + y * 0.5)
                        px(ox + x, oy + y, (o > 0.3) and {1, 0.75, 0.15} or {0.95, 0.35, 0.05}, 0.9 + g:random() * 0.15)
                    end end
                elseif tipo == "b" then
                    base({0.1, 0.08, 0.14}, 0.2)
                    for k = 1, 4 do px(ox + g:random(0, 7), oy + g:random(0, 7), {0.25, 0.15, 0.35}) end
                elseif tipo == "n" then
                    for y = 0, 7 do for x = 0, 7 do
                        local d = math.abs(x - 3.5) + math.abs(y - 3.5)
                        local cc = ARCOIRIS[(math.floor(x + y + v) % 6) + 1]
                        px(ox + x, oy + y, (d < 4.5) and cc or {0.25, 0.25, 0.32}, (d < 2) and 1.4 or 1)
                    end end
                elseif tipo == "hueco" then
                    base(ZZ.hueco, 0.25)
                end
                if tipo == "g" then   -- burbujas de gas verdes
                    for k = 1, 3 do
                        local x, y = g:random(1, 5), g:random(1, 5)
                        px(ox + x, oy + y, {0.45, 0.95, 0.3}); px(ox + x + 1, oy + y, {0.3, 0.7, 0.2})
                    end
                elseif tonumber(tipo) then   -- piedritas brillantes del mineral
                    local mc = MIN[tonumber(tipo)].col
                    local pos = {{1, 1}, {4, 2}, {2, 4}, {5, 5}}
                    for k = 1, 4 do
                        local x, y = pos[k][1] + ((v + k) % 2), pos[k][2]
                        px(ox + x, oy + y, mc, 0.75); px(ox + x + 1, oy + y, mc); px(ox + x, oy + y + 1, mc, 0.6)
                        px(ox + x + 1, oy + y + 1, mc, 0.85)
                    end
                    px(ox + pos[v][1] + 1, oy + pos[v][2], {1, 1, 1})
                elseif tipo == "c" then   -- cofre
                    for y = 2, 6 do for x = 1, 6 do px(ox + x, oy + y, {0.55, 0.32, 0.12}, (y == 2) and 1.3 or 1) end end
                    for x = 1, 6 do px(ox + x, oy + 4, {0.35, 0.2, 0.08}) end
                    px(ox + 3, oy + 4, {1, 0.85, 0.2}); px(ox + 4, oy + 4, {1, 0.85, 0.2}); px(ox + 3, oy + 5, {1, 0.85, 0.2})
                end
                QUAD[tipo][z][v] = love.graphics.newQuad(ox, oy, T, T, #TIPOS * T, #ZONAS * 3 * T)
            end
        end
    end
    ATLAS = love.graphics.newImage(id)
    ATLAS:setFilter("nearest", "nearest")
    lote = love.graphics.newSpriteBatch(ATLAS, 30 * COLS, "stream")
end

-- luz de la linterna: un circulo transparente en medio de lo negro
local LUZ
local function crearLuz()
    local n = 64
    local id = love.image.newImageData(n, n)
    for y = 0, n - 1 do for x = 0, n - 1 do
        local d = math.sqrt((x - n / 2 + 0.5) ^ 2 + (y - n / 2 + 0.5) ^ 2) / (n / 2)
        local a = math.max(0, math.min(1, (d - 0.45) / 0.55))
        id:setPixel(x, y, 0, 0, 0, a * a * (3 - 2 * a))
    end end
    LUZ = love.graphics.newImage(id)
end

-- ------------------------------------------------------------------ estado
local estado = "titulo"
local menu = {titulo = 1, tienda = 1, pausa = 1, confirmar = false}
local TITULO_OPS = {"JUGAR", "NUEVA MINA", "SONIDO", "SALIR"}
local PAUSA_OPS = {"SEGUIR", "SONIDO", "GUARDAR Y SALIR"}
local j = {}
local camY = 0
local parts, flot = {}, {}
local dinamitas = {}
local aviso = {txt = nil, t = 0, col = C.blanco}
local temblor = 0
local entrada = {}
local ultimo = {}
local venta = nil
local rescate = nil
local final = nil
local zonaVista = 0
local tGas = 0

local function avisar(txt, col, dur) aviso.txt, aviso.col, aviso.t = txt, col or C.blanco, dur or 2.5 end
local function flotar(txt, x, y, col) flot[#flot + 1] = {txt = txt, x = x, y = y, vida = 1.2, col = col or C.blanco} end
local function chispazo(x, y, n, cols)
    for k = 1, n do
        if #parts > 160 then table.remove(parts, 1) end
        parts[#parts + 1] = {x = x, y = y, vx = rnd(-50, 50), vy = rnd(-80, 10), vida = 0.4 + rnd() * 0.4, col = cols[rnd(#cols)]}
    end
end

local function cargaTotal()
    local n = 0
    for _, v in pairs(save.carga) do n = n + v end
    return n
end

local function nuevoRobot()
    j = {x = 97, y = (SUP - 1) * T - 7, w = 6, h = 7, vx = 0, vy = 0, suelo = false, mira = 1,
        dig = nil, inv = 0, vida = valorDe("blindaje"), gas = valorDe("tanque"), enZona = nil, avisoNec = 0,
        helice = 0, alarma = 0}
end

local function empezar()
    if not j.enPartida then nuevoRobot(); camY = 0 end   -- si vuelves del menu sigues donde estabas
    j.enPartida = true
    parts, flot, dinamitas = {}, {}, {}
    estado = "jugando"
    zonaVista = 0
    tocarMusica("mina")
end

-- ------------------------------------------------------------------ mapa: ayudas
local function letra(c, r)
    if c < 1 or c > COLS or r > PROF then return "b" end
    if r < 1 then return "." end
    return mapa[r][c]
end
local function solido(c, r) return letra(c, r) ~= "." end
local function hayColision(x, y, w, h)
    local c1, c2 = math.floor(x / T) + 1, math.floor((x + w - 0.001) / T) + 1
    local r1, r2 = math.floor(y / T) + 1, math.floor((y + h - 0.001) / T) + 1
    for r = r1, r2 do for c = c1, c2 do if solido(c, r) then return true end end end
    return false
end

local function moverCuerpo(p, dt)
    p.x = p.x + p.vx * dt
    if hayColision(p.x, p.y, p.w, p.h) then
        if p.vx > 0 then p.x = math.floor((p.x + p.w) / T) * T - p.w - 0.001
        elseif p.vx < 0 then p.x = math.floor(p.x / T + 1) * T end
        p.vx = 0
        p.choco = true
    end
    local antes = p.vy
    p.y = p.y + p.vy * dt
    p.suelo = false
    if hayColision(p.x, p.y, p.w, p.h) then
        if p.vy > 0 then p.y = math.floor((p.y + p.h) / T) * T - p.h - 0.001; p.suelo = true
        elseif p.vy < 0 then p.y = math.floor(p.y / T + 1) * T end
        p.vy = 0
    end
    return antes
end

local function metros() return math.max(0, math.floor((j.y + j.h) / T) + 1 - SUP) end

-- ------------------------------------------------------------------ robot: danio, rescate, venta
local function danar(n, txt)
    if j.inv > 0 or rescate or final then return end
    j.vida = j.vida - n
    j.inv = 1
    temblor = 0.25
    sonar(SFX.danio)
    flotar("-" .. n, j.x - 2, j.y - 6, C.rojo)
    if txt then avisar(txt, C.rojo, 1.5) end
    if j.vida <= 0 then
        j.vida = 0
        rescate = {t = 0, porque = "TU ROBOT SE DANO MUCHO"}
    end
end

local function irSuperficie()
    j.x, j.y = 97, (SUP - 1) * T - 7
    j.vx, j.vy, j.dig = 0, 0, nil
    j.enZona = "llegada"
    camY = 0
end

local function terminarRescate()
    save.carga = {}
    irSuperficie()
    j.vida = valorDe("blindaje")
    j.gas = valorDe("tanque") * 0.5
    rescate = nil
    avisar("UN DRON TE RESCATO. PERDISTE LA CARGA", C.amarillo, 3.5)
    guardar()
end

local function vender()
    local total, lista = 0, {}
    for i, mi in ipairs(MIN) do
        local n = save.carga[i] or 0
        if n > 0 then
            total = total + n * mi.val
            lista[#lista + 1] = {nombre = mi.nombre, n = n, val = n * mi.val, col = mi.col}
        end
    end
    save.carga = {}
    save.dinero = save.dinero + total
    save.total = save.total + total
    return total, lista
end

local function abrirTienda()
    local total, lista = vender()
    venta = {total = total, lista = lista, t = 0}
    j.vida = valorDe("blindaje")   -- la tienda repara gratis
    estado = "tienda"
    menu.tienda = 1
    tocarMusica("tienda")
    if total > 0 then sonar(SFX.compra) else sonar(SFX.menu) end
    guardar()
end

local function cargarGas()
    local falta = valorDe("tanque") - j.gas
    if falta < 0.5 then return end
    local costo = math.ceil(falta)
    local paga = math.min(save.dinero, costo)
    save.dinero = save.dinero - paga
    j.gas = valorDe("tanque")
    sonar(SFX.gas)
    if paga < costo then avisar("TANQUE LLENO! TE REGALAMOS LO QUE FALTABA", C.verde, 3)
    else avisar("TANQUE LLENO! -$" .. paga, C.verde, 2.5) end
end

-- ------------------------------------------------------------------ cavar
local function tiempoCavar(ch)
    local q = CUADRO[ch]
    return (0.1 + 0.17 * q.dureza) * 3 / (2 + save.taladro)
end

local function sacarCuadro(c, r, porDinamita)
    local ch = letra(c, r)
    if ch == "." or ch == "b" then return end
    local q = CUADRO[ch]
    local cx, cy = (c - 1) * T + 4, (r - 1) * T + 4
    mapa[r][c] = "."
    if q.mineral then
        local mi = MIN[q.mineral]
        if cargaTotal() >= valorDe("mochila") then
            flotar("LLENO!", cx - 10, cy - 6, C.rojo)
            avisar("MOCHILA LLENA! VUELVE A LA TIENDA", C.rojo, 2)
            chispazo(cx, cy, 4, {mi.col})
        else
            save.carga[q.mineral] = (save.carga[q.mineral] or 0) + 1
            flotar("+" .. mi.nombre, cx - textoAncho("+" .. mi.nombre) / 2, cy - 6, mi.col)
            chispazo(cx, cy, 8, {mi.col, C.blanco})
            sonar((q.mineral >= 5) and SFX.raro or SFX.mineral)
        end
    elseif ch == "c" then
        local i = reliquiaEn[r .. "," .. c] or 1
        local premio = 250 * i
        if not save.reliquias[i] then
            save.reliquias[i] = true
            avisar("RELIQUIA: " .. RELIQUIAS[i].nombre .. "!  +$" .. premio, C.amarillo, 4)
        else
            avisar("OTRO " .. RELIQUIAS[i].nombre .. "! +$" .. premio, C.amarillo, 3)
        end
        save.dinero = save.dinero + premio
        sonar(SFX.reliquia)
        chispazo(cx, cy, 16, ARCOIRIS)
        guardar()
    elseif ch == "~" then
        if not porDinamita then danar(math.floor(valorDe("blindaje") * 0.3) + 5, "AY! LAVA") end
        chispazo(cx, cy, 10, {C.naranja, C.amarillo, C.rojo})
    elseif ch == "g" then
        if not porDinamita then
            danar(12, "BUM! ERA ROCA CON GAS")
            sonar(SFX.boom)
            for dr = -1, 1 do for dc = -1, 1 do
                local l = letra(c + dc, r + dr)
                if (l == "t" or l == "r") and r + dr > SUP then mapa[r + dr][c + dc] = "." end
            end end
        end
        chispazo(cx, cy, 14, {C.verde, C.amarillo, C.blanco})
    elseif ch == "n" then
        final = {t = 0}
        save.corazones = save.corazones + 1
        save.dinero = save.dinero + 25000
        sonar(SFX.reliquia)
        chispazo(cx, cy, 40, ARCOIRIS)
        tocarMusica("titulo")
    else
        chispazo(cx, cy, 4, {ZONAS[zonaDe(r - SUP)].tierra, ZONAS[zonaDe(r - SUP)].roca})
    end
end

local function intentarCavar(c, r, dir)
    if c < 1 or c > COLS or r <= SUP - 1 then return false end
    local ch = letra(c, r)
    if ch == "." then return false end
    local q = CUADRO[ch]
    if save.taladro < q.nec then
        if j.avisoNec <= 0 then
            j.avisoNec = 1
            sonar(SFX.no)
            if q.nec > 6 then avisar("ESTA ROCA NO SE PUEDE ROMPER", C.gris, 1.5)
            else avisar("NECESITAS TALADRO NIVEL " .. q.nec, C.rojo, 1.8) end
        end
        return false
    end
    local x1, y1 = (c - 1) * T + 1, (r - 1) * T + 1
    if dir ~= "abajo" then y1 = j.y end
    j.dig = {c = c, r = r, t = 0, dur = tiempoCavar(ch), x0 = j.x, y0 = j.y, x1 = x1, y1 = y1, dir = dir, son = 0}
    j.vx, j.vy = 0, 0
    return true
end

-- ------------------------------------------------------------------ dinamita y teletransporte
local function ponerDinamita()
    if save.dinamita <= 0 then avisar("NO TIENES DINAMITA. COMPRA EN LA TIENDA", C.gris, 2); sonar(SFX.no); return end
    if metros() < 1 then avisar("AQUI NO! BAJA A LA MINA", C.gris, 1.5); sonar(SFX.no); return end
    save.dinamita = save.dinamita - 1
    dinamitas[#dinamitas + 1] = {x = j.x + 3, y = j.y + j.h - 2, t = 1.3}
    sonar(SFX.mecha)
    avisar("ALEJATE! 3, 2, 1...", C.naranja, 1.3)
end

local function explotar(d)
    local c, r = math.floor(d.x / T) + 1, math.floor(d.y / T) + 1
    for dr = -1, 1 do for dc = -1, 1 do
        local l = letra(c + dc, r + dr)
        if l ~= "." and l ~= "b" and l ~= "n" and r + dr > SUP then sacarCuadro(c + dc, r + dr, true) end
    end end
    for _, b in ipairs(bichos) do
        if math.abs(b.x - d.x) < 22 and math.abs(b.y - d.y) < 22 then
            b.muerto = true
            chispazo(b.x + 3, b.y + 2, 8, {C.verde, C.amarillo})
            save.dinero = save.dinero + 20
            flotar("+$20", b.x, b.y - 4, C.amarillo)
        end
    end
    sonar(SFX.boom)
    temblor = 0.4
    chispazo(d.x, d.y, 24, {C.naranja, C.amarillo, C.blanco, C.rojo})
end

local function usarTeleporte()
    if save.teleporte <= 0 then avisar("NO TIENES TELEPORTE. COMPRA EN LA TIENDA", C.gris, 2); sonar(SFX.no); return end
    if metros() < 2 then sonar(SFX.no); return end
    save.teleporte = save.teleporte - 1
    chispazo(j.x + 3, j.y + 3, 20, {C.cian, C.blanco, C.morado})
    irSuperficie()
    sonar(SFX.tele)
    chispazo(j.x + 3, j.y + 3, 20, {C.cian, C.blanco, C.morado})
    avisar("TELETRANSPORTE! YA ESTAS ARRIBA", C.cian, 2)
end

-- ------------------------------------------------------------------ entrada
local function leerEntrada()
    local kb = love.keyboard.isDown
    local e = {izq = kb("left", "a"), der = kb("right", "d"), arriba = kb("up", "w"), abajo = kb("down", "s"),
        volar = kb("z", "space", "j")}
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ax, ay = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
            e.izq = e.izq or js:isGamepadDown("dpleft") or ax < -0.45
            e.der = e.der or js:isGamepadDown("dpright") or ax > 0.45
            e.arriba = e.arriba or js:isGamepadDown("dpup") or ay < -0.5
            e.abajo = e.abajo or js:isGamepadDown("dpdown") or ay > 0.5
            e.volar = e.volar or js:isGamepadDown("a")
        end
    end
    e.volar = e.volar or e.arriba
    entrada = e
end

-- ------------------------------------------------------------------ actualizar
local function actualizarRobot(dt)
    j.inv = math.max(0, j.inv - dt)
    j.avisoNec = math.max(0, j.avisoNec - dt)
    local e = entrada
    local gasto = 0.04
    -- cavando: el robot se mueve solito hacia el cuadro
    if j.dig then
        local d = j.dig
        d.t = d.t + dt
        d.son = d.son - dt
        if d.son <= 0 then d.son = 0.11; sonar(SFX.cavar) end
        if rnd() < 0.5 then chispazo((d.c - 1) * T + 4, (d.r - 1) * T + 4, 1, {ZONAS[zonaDe(d.r - SUP)].tierra, C.gris}) end
        local p = math.min(1, d.t / d.dur)
        j.x = d.x0 + (d.x1 - d.x0) * p
        j.y = d.y0 + (d.y1 - d.y0) * p
        gasto = 0.16
        if p >= 1 then
            j.dig = nil
            sacarCuadro(d.c, d.r)
            j.x, j.y = d.x1, d.y1
        end
        j.gas = j.gas - gasto * dt
        return
    end
    -- caminar y volar
    local dir = (e.der and 1 or 0) - (e.izq and 1 or 0)
    if dir ~= 0 then j.mira = dir end
    local vel = 52
    local acel = j.suelo and 500 or 300
    local objetivo = dir * vel
    if j.vx < objetivo then j.vx = math.min(objetivo, j.vx + acel * dt)
    elseif j.vx > objetivo then j.vx = math.max(objetivo, j.vx - acel * dt) end
    if dir ~= 0 then gasto = 0.1 end
    local maxSube = valorDe("helice")
    if e.volar and not e.abajo then
        j.vy = math.max(-maxSube, j.vy - (330 + maxSube * 4) * dt)
        gasto = 0.22
        j.helice = j.helice + dt * 40
        tGas = tGas - dt
        if tGas <= 0 then tGas = 0.12; sonar(SFX.motor) end
        if rnd() < 0.4 then parts[#parts + 1] = {x = j.x + 3 + rnd(-2, 2), y = j.y + j.h, vx = rnd(-10, 10), vy = 40, vida = 0.3, col = C.gris} end
    else
        j.vy = math.min(220, j.vy + 320 * dt)
        j.helice = j.helice + dt * 6
    end
    j.choco = false
    local antes = moverCuerpo(j, dt)
    if j.y < 0 then j.y = 0; j.vy = math.max(0, j.vy) end   -- no se sale por el cielo
    if j.suelo and antes > 205 then danar(math.floor((antes - 205) / 4) + 2, "PUM! CAISTE MUY FUERTE") end
    -- empezar a cavar: abajo, o hacia un lado si estas en el piso empujando una pared
    if j.suelo then
        local cc = math.floor((j.x + 3) / T) + 1
        local fila = math.floor((j.y + 3.5) / T) + 1
        if e.abajo then
            local rAbajo = math.floor((j.y + j.h + 0.5) / T) + 1
            intentarCavar(cc, rAbajo, "abajo")
        elseif dir ~= 0 then
            local cl = (dir > 0) and (math.floor((j.x + j.w + 0.5) / T) + 1) or (math.floor((j.x - 0.5) / T) + 1)
            if solido(cl, fila) and math.abs(j.vx) < 1 and fila >= SUP then intentarCavar(cl, fila, (dir > 0) and "der" or "izq") end
        end
    end
    j.gas = j.gas - gasto * dt
end

local function actualizarJuego(dt)
    if final then
        final.t = final.t + dt
        return
    end
    if rescate then
        rescate.t = rescate.t + dt
        if rescate.t > 2.5 then terminarRescate() end
        return
    end
    actualizarRobot(dt)
    -- gasolina
    local tanque = valorDe("tanque")
    if j.gas < tanque * 0.25 and metros() > 0 then
        j.alarma = j.alarma - dt
        if j.alarma <= 0 then j.alarma = 2; sonar(SFX.alarma) end
    end
    if j.gas <= 0 then j.gas = 0; rescate = {t = 0, porque = "SE ACABO LA GASOLINA"} end
    -- edificios de la superficie
    local enPiso = j.suelo and math.abs(j.y + j.h - (SUP - 1) * T) < 1
    local zona = nil
    if enPiso and j.x + 3 > 14 and j.x + 3 < 50 then zona = "tienda"
    elseif enPiso and j.x + 3 > 150 and j.x + 3 < 186 then zona = "gas" end
    if zona ~= j.enZona then
        if j.enZona ~= "llegada" or zona == nil then
            j.enZona = zona
            if zona == "tienda" then abrirTienda()
            elseif zona == "gas" then cargarGas() end
        end
    end
    -- record y zonas
    local m = metros()
    if m > save.record then
        if math.floor(m / 50) > math.floor(save.record / 50) then avisar("NUEVO RECORD: " .. (math.floor(m / 50) * 50) .. " METROS!", C.amarillo, 2) end
        save.record = math.min(FONDO_MINA, m)
    end
    local z = (m > 0) and zonaDe(m) or 0
    if z ~= zonaVista then
        if z > zonaVista and z > 0 then avisar("ZONA " .. z .. ": " .. ZONAS[z].nombre, C.cian, 2.5) end
        zonaVista = z
        tocarMusica((z >= 3) and "hondo" or "mina")
    end
    -- bichos de las cuevas
    for i = #bichos, 1, -1 do
        local b = bichos[i]
        if b.muerto then table.remove(bichos, i)
        elseif math.abs(b.y - j.y) < 160 then
            b.fase = b.fase + dt * 6
            local nx = b.x + b.vx * dt
            if hayColision(nx, b.y, b.w, b.h) then b.vx = -b.vx else b.x = nx end
            if j.inv <= 0 and math.abs(b.x + 3 - (j.x + 3)) < 6 and math.abs(b.y + 2 - (j.y + 3.5)) < 6 then
                danar(6 + b.zona * 2, "UN BICHO TE MORDIO!")
                j.vy = -90; j.vx = (j.x > b.x) and 70 or -70
            end
        end
    end
    -- dinamita
    for i = #dinamitas, 1, -1 do
        local d = dinamitas[i]
        d.t = d.t - dt
        if rnd() < 0.5 then parts[#parts + 1] = {x = d.x, y = d.y - 3, vx = rnd(-15, 15), vy = -30, vida = 0.3, col = C.amarillo} end
        if d.t <= 0 then explotar(d); table.remove(dinamitas, i) end
    end
    -- camara
    local objetivo = math.max(0, math.min(PROF * T - H, j.y - 96))
    camY = camY + (objetivo - camY) * math.min(1, dt * 8)
end

local function actualizarEfectos(dt)
    for i = #parts, 1, -1 do
        local p = parts[i]
        p.vida = p.vida - dt
        p.x = p.x + p.vx * dt; p.y = p.y + p.vy * dt; p.vy = p.vy + 200 * dt
        if p.vida <= 0 then table.remove(parts, i) end
    end
    for i = #flot, 1, -1 do
        local f = flot[i]
        f.vida = f.vida - dt; f.y = f.y - 16 * dt
        if f.vida <= 0 then table.remove(flot, i) end
    end
    aviso.t = math.max(0, aviso.t - dt)
    temblor = math.max(0, temblor - dt)
end

-- ------------------------------------------------------------------ menus
local function filasTienda() return #MEJORAS + #OBJETOS + 1 end

local function comprar()
    local i = menu.tienda
    if i <= #MEJORAS then
        local m = MEJORAS[i]
        local nv = save[m.id]
        if nv >= 6 then sonar(SFX.no); return end
        local precio = m.precios[nv + 1]
        if save.dinero < precio then sonar(SFX.no); avisar("TE FALTAN $" .. (precio - save.dinero), C.rojo, 1.5); return end
        save.dinero = save.dinero - precio
        save[m.id] = nv + 1
        if m.id == "tanque" then j.gas = valorDe("tanque") end
        if m.id == "blindaje" then j.vida = valorDe("blindaje") end
        sonar(SFX.compra)
        avisar(m.nombre .. " NIVEL " .. (nv + 1) .. "!", C.verde, 1.5)
    elseif i <= #MEJORAS + #OBJETOS then
        local o = OBJETOS[i - #MEJORAS]
        if save[o.id] >= o.max then sonar(SFX.no); avisar("YA NO CABEN MAS", C.gris, 1.5); return end
        if save.dinero < o.precio then sonar(SFX.no); avisar("TE FALTAN $" .. (o.precio - save.dinero), C.rojo, 1.5); return end
        save.dinero = save.dinero - o.precio
        save[o.id] = save[o.id] + 1
        sonar(SFX.compra)
    else
        estado = "jugando"
        tocarMusica("mina"); zonaVista = 0
        guardar()
        return
    end
    guardar()
end

local function accion(a)
    if ultimo[a] and tiempo - ultimo[a] < 0.06 then return end   -- el mismo boton por dos lados (control y teclado)
    ultimo[a] = tiempo
    if estado == "jugando" then
        if final then
            if a == "aceptar" or a == "start" then
                if final.t > 2 then final = nil; irSuperficie(); guardar(); avisar("ERES UNA LEYENDA DE LA MINERIA!", C.amarillo, 3) end
            end
            return
        end
        if rescate then return end
        if a == "dinamita" then ponerDinamita()
        elseif a == "teleporte" then usarTeleporte()
        elseif a == "start" then estado = "pausa"; menu.pausa = 1; sonar(SFX.menu) end
    elseif estado == "titulo" then
        if a == "arriba" then menu.titulo = (menu.titulo - 2) % #TITULO_OPS + 1; menu.confirmar = false; sonar(SFX.menu)
        elseif a == "abajo" then menu.titulo = menu.titulo % #TITULO_OPS + 1; menu.confirmar = false; sonar(SFX.menu)
        elseif a == "aceptar" or a == "start" then
            local op = TITULO_OPS[menu.titulo]
            sonar(SFX.menu)
            if op == "JUGAR" then empezar()
            elseif op == "NUEVA MINA" then
                if menu.confirmar then
                    save.semilla = (save.semilla * 31 + os.time()) % 100000
                    save.reliquias = {}
                    save.carga = {}
                    generarMina(save.semilla)
                    soltarBichos()
                    guardar()
                    menu.confirmar = false
                    empezar()
                    avisar("MINA NUEVA! TUS MEJORAS SE QUEDAN", C.verde, 3)
                else
                    menu.confirmar = true
                end
            elseif op == "SONIDO" then
                save.sonido = not save.sonido
                love.audio.setVolume(save.sonido and 1 or 0)
                guardar()
            elseif op == "SALIR" then
                guardar()
                love.event.quit()
            end
        elseif a == "atras" then menu.confirmar = false
        end
    elseif estado == "tienda" then
        if a == "arriba" then menu.tienda = (menu.tienda - 2) % filasTienda() + 1; sonar(SFX.menu)
        elseif a == "abajo" then menu.tienda = menu.tienda % filasTienda() + 1; sonar(SFX.menu)
        elseif a == "aceptar" then comprar()
        elseif a == "atras" or a == "start" then menu.tienda = filasTienda(); comprar() end
    elseif estado == "pausa" then
        if a == "arriba" then menu.pausa = (menu.pausa - 2) % #PAUSA_OPS + 1; sonar(SFX.menu)
        elseif a == "abajo" then menu.pausa = menu.pausa % #PAUSA_OPS + 1; sonar(SFX.menu)
        elseif a == "start" or a == "atras" then estado = "jugando"; sonar(SFX.menu)
        elseif a == "aceptar" then
            local op = PAUSA_OPS[menu.pausa]
            sonar(SFX.menu)
            if op == "SEGUIR" then estado = "jugando"
            elseif op == "SONIDO" then
                save.sonido = not save.sonido
                love.audio.setVolume(save.sonido and 1 or 0)
            else
                guardar()
                estado = "titulo"
                tocarMusica("titulo")
            end
        end
    end
end

function love.keypressed(k)
    if k == "up" or k == "w" then accion("arriba")
    elseif k == "down" or k == "s" then accion("abajo")
    elseif k == "left" or k == "a" then accion("izq")
    elseif k == "right" or k == "d" then accion("der")
    elseif k == "z" or k == "space" or k == "j" then accion("aceptar")
    elseif k == "x" or k == "backspace" then
        if estado == "jugando" then accion("dinamita") else accion("atras") end
    elseif k == "c" or k == "v" then accion("teleporte")
    elseif k == "return" or k == "kpenter" then accion("start")
    elseif k == "escape" then
        if estado == "jugando" then accion("start") else accion("atras") end
    end
end

function love.gamepadpressed(js, b)
    if b == "dpup" then accion("arriba")
    elseif b == "dpdown" then accion("abajo")
    elseif b == "dpleft" then accion("izq")
    elseif b == "dpright" then accion("der")
    elseif b == "a" then accion("aceptar")
    elseif b == "b" then
        if estado == "jugando" then accion("dinamita") else accion("atras") end
    elseif b == "x" or b == "y" then accion("teleporte")
    elseif b == "start" then
        if js:isGamepadDown("back") then guardar(); love.event.quit() else accion("start") end
    end
end

-- stick en los menus y repetir al mantener una direccion
local rep = {dir = nil, t = 0}
local function repetirMenus(dt)
    if estado == "jugando" then rep.dir = nil; return end
    local d = nil
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local ay = js:getGamepadAxis("lefty")
            if js:isGamepadDown("dpup") or ay < -0.6 then d = "arriba"
            elseif js:isGamepadDown("dpdown") or ay > 0.6 then d = "abajo" end
        end
    end
    if love.keyboard.isDown("up", "w") then d = "arriba" elseif love.keyboard.isDown("down", "s") then d = "abajo" end
    if d ~= rep.dir then
        rep.dir = d; rep.t = 0.35
        if d then accion(d) end   -- el stick tambien mueve los menus (accion ignora si la cruceta ya lo hizo)
        return
    end
    if not d then return end
    rep.t = rep.t - dt
    if rep.t <= 0 then rep.t = 0.1; accion(d) end
end

-- ------------------------------------------------------------------ LOVE
function love.load()
    love.graphics.setDefaultFilter("nearest", "nearest")
    love.mouse.setVisible(false)
    canvas = love.graphics.newCanvas(W, H)
    cargarSonidos()
    cargarMusica()
    cargarGuardado()
    crearAtlas()
    crearLuz()
    love.audio.setVolume(save.sonido and 1 or 0)
    nuevoRobot()
    tocarMusica("titulo")
    love.resize(love.graphics.getDimensions())
end

function love.resize(w, h)
    escala = math.min(w / W, h / H)
    offX = math.floor((w - W * escala) / 2)
    offY = math.floor((h - H * escala) / 2)
end

function love.update(dt)
    dt = math.min(dt, 1 / 20)
    tiempo = tiempo + dt
    repetirMenus(dt)
    if estado == "jugando" then
        leerEntrada()
        actualizarJuego(dt)
    end
    if venta then venta.t = venta.t + dt end
    actualizarEfectos(dt)
end

function love.quit()
    if save then guardar() end
end

-- ------------------------------------------------------------------ dibujo
local function panel(x, y, w, h, borde)
    color(C.panel, 0.94)
    love.graphics.rectangle("fill", x, y, w, h)
    color(borde or C.oscuro)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
end

local COL_BOTON = {A = C.verde, B = C.rojo, X = C.azul, START = C.amarillo}
local function botones(lista, y)
    local partes, ancho = {}, 0
    for k, b in ipairs(lista) do
        local wb, wt = textoAncho(b[1], 1) + 4, textoAncho(b[2], 1)
        partes[k] = {b[1], b[2], wb, wt}
        ancho = ancho + wb + 3 + wt + ((k > 1) and 9 or 0)
    end
    local x = math.floor((W - ancho) / 2)
    for k, p in ipairs(partes) do
        if k > 1 then x = x + 9 end
        local cb = COL_BOTON[p[1]] or C.gris
        color({cb[1] * 0.5, cb[2] * 0.5, cb[3] * 0.5}); love.graphics.rectangle("fill", x, y, p[3], 8)
        color(cb); love.graphics.rectangle("fill", x, y - 1, p[3], 8)
        texto(p[1], x + 2, y + 1, 1, C.fondo)
        x = x + p[3] + 3
        texto(p[2], x, y + 1, 1, C.blanco)
        x = x + p[4]
    end
end

-- el robot (dibujado con cuadritos)
local function dibujarRobot(x, y, mira, helice, cavando, dir, parpadeo)
    if parpadeo and math.floor(tiempo * 16) % 2 == 0 then return end
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    -- helice
    local h = math.floor(helice) % 4
    color(C.gris); love.graphics.rectangle("fill", x + 2, y - 2, 2, 2)
    color(C.blanco)
    if h < 2 then love.graphics.rectangle("fill", x - 1, y - 3, 8, 1) else love.graphics.rectangle("fill", x + 1, y - 3, 4, 1) end
    -- cuerpo
    color({0.95, 0.6, 0.1}); love.graphics.rectangle("fill", x, y, 6, 5)
    color({1, 0.8, 0.3}); love.graphics.rectangle("fill", x, y, 6, 1)
    -- ventana
    color(C.cian); love.graphics.rectangle("fill", x + ((mira > 0) and 3 or 1), y + 1, 2, 2)
    color(C.blanco); love.graphics.rectangle("fill", x + ((mira > 0) and 3 or 1), y + 1, 1, 1)
    -- orugas
    color({0.2, 0.2, 0.25}); love.graphics.rectangle("fill", x - 1, y + 5, 8, 2)
    color(C.gris)
    local o = math.floor(tiempo * 10) % 2
    love.graphics.rectangle("fill", x + o, y + 6, 1, 1); love.graphics.rectangle("fill", x + 3 + o, y + 6, 1, 1)
    -- taladro
    local vib = cavando and ((math.floor(tiempo * 30) % 2 == 0) and 1 or 0) or 0
    color({0.75, 0.75, 0.8})
    if dir == "abajo" then
        love.graphics.polygon("fill", x + 1, y + 7, x + 5, y + 7, x + 3, y + 10 + vib)
    elseif dir == "izq" or (dir == nil and mira < 0) then
        love.graphics.polygon("fill", x, y + 1, x, y + 5, x - 3 - vib, y + 3)
    else
        love.graphics.polygon("fill", x + 6, y + 1, x + 6, y + 5, x + 9 + vib, y + 3)
    end
end

local function dibujarCielo()
    local cy = -camY
    if cy + SUP * T < 0 then return end
    -- cielo
    local tonos = {{0.35, 0.65, 1}, {0.45, 0.72, 1}, {0.58, 0.8, 1}, {0.7, 0.86, 1}}
    for k = 1, 4 do
        color(tonos[k]); love.graphics.rectangle("fill", 0, cy + (k - 1) * 18, W, 19)
    end
    color(C.amarillo); love.graphics.circle("fill", 170, cy + 16, 9)
    color({1, 1, 0.75}); love.graphics.circle("fill", 170, cy + 16, 6)
    -- nubes
    color(C.blanco, 0.9)
    local nx = (tiempo * 4) % 260 - 40
    love.graphics.rectangle("fill", nx, cy + 14, 22, 5); love.graphics.rectangle("fill", nx + 5, cy + 11, 12, 4)
    local nx2 = (tiempo * 2.5 + 130) % 260 - 40
    love.graphics.rectangle("fill", nx2, cy + 26, 18, 4); love.graphics.rectangle("fill", nx2 + 4, cy + 23, 9, 3)
    -- montanas
    color({0.35, 0.55, 0.45}); love.graphics.polygon("fill", -10, cy + 72, 40, cy + 38, 90, cy + 72)
    color({0.3, 0.5, 0.42}); love.graphics.polygon("fill", 60, cy + 72, 120, cy + 32, 190, cy + 72)
    color({0.38, 0.6, 0.48}); love.graphics.polygon("fill", 150, cy + 72, 190, cy + 45, 230, cy + 72)
    local piso = cy + (SUP - 1) * T
    -- TIENDA
    color({0.75, 0.3, 0.25}); love.graphics.rectangle("fill", 10, piso - 30, 44, 30)
    color({0.9, 0.85, 0.75}); love.graphics.polygon("fill", 6, piso - 30, 32, piso - 44, 58, piso - 30)
    color({0.55, 0.2, 0.15}); love.graphics.rectangle("fill", 26, piso - 16, 12, 16)
    color(C.amarillo); love.graphics.rectangle("fill", 35, piso - 9, 1, 2)
    color({0.4, 0.75, 1}); love.graphics.rectangle("fill", 14, piso - 22, 8, 7); love.graphics.rectangle("fill", 42, piso - 22, 8, 7)
    panel(12, piso - 30, 40, 8, C.amarillo)
    texto("TIENDA", 15, piso - 28, 1, C.amarillo)
    -- GASOLINERA
    color({0.85, 0.85, 0.9}); love.graphics.rectangle("fill", 146, piso - 34, 46, 5)
    color(C.rojo); love.graphics.rectangle("fill", 146, piso - 30, 46, 2)
    color(C.gris); love.graphics.rectangle("fill", 150, piso - 29, 3, 29); love.graphics.rectangle("fill", 185, piso - 29, 3, 29)
    color(C.verde); love.graphics.rectangle("fill", 163, piso - 18, 12, 18)
    color(C.negro); love.graphics.rectangle("fill", 165, piso - 15, 8, 5)
    color(C.amarillo); love.graphics.rectangle("fill", 166, piso - 14, 6, 3)
    color(C.negro); love.graphics.rectangle("fill", 175, piso - 14, 3, 1); love.graphics.rectangle("fill", 177, piso - 14, 1, 8)
    texto("GAS", 163, piso - 41, 1, C.rojo)
end

local function dibujarMina()
    local r1 = math.max(1, math.floor(camY / T) + 1)
    local r2 = math.min(PROF, math.floor((camY + H) / T) + 1)
    lote:clear()
    for r = r1, r2 do
        local z = zonaDe(math.max(0, r - SUP))
        local y = (r - 1) * T - camY
        local fila = mapa[r]
        for c = 1, COLS do
            local ch = fila[c]
            local v = (c * 7 + r * 13) % 3 + 1
            if ch == "." then
                if r > SUP then lote:add(QUAD.hueco[z][v], (c - 1) * T, y) end
            else
                local q = QUAD[ch]
                if q then lote:add(q[z][v], (c - 1) * T, y) end
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(lote, 0, 0)
    -- pasto arriba de la tierra
    local ys = (SUP - 1) * T - camY
    if ys > -4 and ys < H then
        for c = 1, COLS do
            if mapa[SUP][c] ~= "." then
                color({0.3, 0.78, 0.3}); love.graphics.rectangle("fill", (c - 1) * T, ys, T, 2)
                color({0.45, 0.9, 0.35}); love.graphics.rectangle("fill", (c - 1) * T + ((c % 3) + 1), ys - 1, 1, 1)
            end
        end
    end
    -- lava que brilla y el corazon
    for r = r1, r2 do
        local fila = mapa[r]
        for c = 1, COLS do
            local ch = fila[c]
            if ch == "~" then
                color(C.amarillo, 0.15 + 0.12 * math.sin(tiempo * 4 + c + r))
                love.graphics.rectangle("fill", (c - 1) * T, (r - 1) * T - camY, T, T)
            elseif ch == "n" then
                local cx, cy = (c - 1) * T + 4, (r - 1) * T + 4 - camY
                color(ARCOIRIS[math.floor(tiempo * 6) % 6 + 1], 0.35)
                love.graphics.circle("fill", cx, cy, 10 + math.sin(tiempo * 3) * 2)
            end
        end
    end
end

local function dibujarMundo()
    local dx = (temblor > 0) and rnd(-2, 2) or 0
    love.graphics.push()
    love.graphics.translate(dx, 0)
    color(C.fondo); love.graphics.rectangle("fill", 0, 0, W, H)
    dibujarCielo()
    dibujarMina()
    -- grietas del cuadro que se esta cavando
    if j.dig then
        local d = j.dig
        local p = math.min(1, d.t / d.dur)
        local x, y = (d.c - 1) * T, (d.r - 1) * T - camY
        color(C.negro, 0.6)
        if p > 0.2 then love.graphics.rectangle("fill", x + 2, y + 3, 4, 1) end
        if p > 0.45 then love.graphics.rectangle("fill", x + 1, y + 1, 1, 5); love.graphics.rectangle("fill", x + 5, y + 4, 2, 1) end
        if p > 0.7 then love.graphics.rectangle("fill", x + 3, y + 5, 1, 3); love.graphics.rectangle("fill", x + 6, y, 1, 3) end
    end
    -- bichos
    for _, b in ipairs(bichos) do
        local y = b.y - camY
        if y > -10 and y < H + 10 then
            local cc = (b.zona >= 4) and C.naranja or ((b.zona == 3) and C.morado or C.verde)
            color(cc); love.graphics.rectangle("fill", b.x, y + math.sin(b.fase) * 1, 6, 4)
            color(C.blanco); love.graphics.rectangle("fill", b.x + ((b.vx > 0) and 4 or 1), y + 1 + math.sin(b.fase), 1, 1)
            color(cc, 0.8)
            local pata = math.floor(b.fase) % 2
            love.graphics.rectangle("fill", b.x + pata, y + 4, 1, 1); love.graphics.rectangle("fill", b.x + 4 + pata, y + 4, 1, 1)
        end
    end
    -- dinamita
    for _, d in ipairs(dinamitas) do
        color(C.rojo); love.graphics.rectangle("fill", d.x - 2, d.y - 4 - camY, 4, 5)
        color(C.amarillo); love.graphics.rectangle("fill", d.x, d.y - 6 - camY, 1, 2)
    end
    -- robot
    if not rescate or rescate.t < 1.2 then
        local ry = j.y - camY
        if rescate then ry = ry - rescate.t * rescate.t * 40 end
        dibujarRobot(j.x, ry, j.mira, j.helice, j.dig ~= nil, j.dig and j.dig.dir, j.inv > 0)
        if rescate then   -- el dron que lo sube
            color(C.gris); love.graphics.rectangle("fill", j.x - 3, ry - 12, 12, 3)
            color(C.rojo); love.graphics.rectangle("fill", j.x + 2, ry - 11, 2, 1)
            color(C.blanco); love.graphics.rectangle("fill", j.x + 3, ry - 9, 1, 6)
        end
    end
    -- particulas
    for _, p in ipairs(parts) do
        color(p.col, math.min(1, p.vida * 3))
        love.graphics.rectangle("fill", p.x, p.y - camY, 1, 1)
    end
    -- oscuridad de lo hondo (la linterna alumbra alrededor)
    local m = metros()
    local oscuro = math.max(0, math.min(0.95, (m - 20) / 70))
    if oscuro > 0 then
        local rad = valorDe("linterna")
        local cx, cy = j.x + 3, j.y + 3 - camY
        love.graphics.setColor(1, 1, 1, oscuro)
        love.graphics.draw(LUZ, cx - rad, cy - rad, 0, rad * 2 / 64, rad * 2 / 64)
        color(C.negro, oscuro)
        love.graphics.rectangle("fill", 0, 0, W, math.max(0, cy - rad))
        love.graphics.rectangle("fill", 0, cy + rad, W, H)
        love.graphics.rectangle("fill", 0, cy - rad, math.max(0, cx - rad), rad * 2)
        love.graphics.rectangle("fill", cx + rad, cy - rad, W, rad * 2)
    end
    -- textos flotantes
    for _, f in ipairs(flot) do textoSombra(f.txt, f.x, f.y - camY, f.col) end
    love.graphics.pop()
end

local function barra(x, y, w, v, max, col, txt)
    color(C.negro, 0.7); love.graphics.rectangle("fill", x, y, w, 5)
    local p = math.max(0, math.min(1, v / max))
    color(col); love.graphics.rectangle("fill", x + 1, y + 1, (w - 2) * p, 3)
    texto(txt, x - textoAncho(txt) - 3, y, 1, C.blanco)
end

local function dibujarHUD()
    color(C.negro, 0.55); love.graphics.rectangle("fill", 0, 0, W, 17)
    local tanque = valorDe("tanque")
    local poca = j.gas < tanque * 0.25
    barra(22, 2, 50, j.gas, tanque, (poca and math.floor(tiempo * 4) % 2 == 0) and C.rojo or C.naranja, "GAS")
    barra(22, 10, 50, j.vida, valorDe("blindaje"), C.verde, "VIDA")
    local carga, cap = cargaTotal(), valorDe("mochila")
    texto("MOCHILA " .. carga .. "/" .. cap, 80, 2, 1, (carga >= cap) and C.rojo or C.blanco)
    texto("$" .. save.dinero, 80, 10, 1, C.amarillo)
    local m = metros()
    local s = m .. " M"
    texto(s, W - textoAncho(s) - 3, 2, 1, C.cian)
    local o = "B:" .. save.dinamita .. " X:" .. save.teleporte
    texto(o, W - textoAncho(o) - 3, 10, 1, C.gris)
    if poca and m > 0 then textoCentroSombra("POCA GASOLINA! REGRESA ARRIBA", 22, (math.floor(tiempo * 3) % 2 == 0) and C.rojo or C.amarillo) end
    if aviso.t > 0 and aviso.txt then
        local y = 178
        color(C.negro, 0.6); love.graphics.rectangle("fill", 0, y - 3, W, 11)
        textoCentro(aviso.txt, y, 1, aviso.col)
    end
    if j.enZona == nil and m == 0 and estado == "jugando" and not rescate then
        local px = j.x + 3
        if px < 70 then textoCentroSombra("<- TIENDA: VENDE Y MEJORA", 30, C.amarillo)
        elseif px > 130 then textoCentroSombra("GASOLINERA ->", 30, C.verde)
        else textoCentroSombra("ABAJO PARA CAVAR", 30, C.blanco) end
    end
end

local function dibujarTienda()
    color({0.1, 0.08, 0.16}); love.graphics.rectangle("fill", 0, 0, W, H)
    for k = 0, 12 do color(C.panel, 0.6); love.graphics.rectangle("fill", k * 18 - (tiempo * 6) % 18, 0, 9, H) end
    textoArcoiris("TIENDA", 3, 2, false)
    texto("$" .. save.dinero, W - textoAncho("$" .. save.dinero) - 4, 6, 1, C.amarillo)
    local rel = 0
    for i = 1, #RELIQUIAS do if save.reliquias[i] then rel = rel + 1 end end
    texto("RELIQUIAS " .. rel .. "/" .. #RELIQUIAS, 4, 6, 1, C.morado)
    -- lo que vendiste
    if venta and venta.total > 0 then
        local s = "VENDISTE MINERALES: +$" .. venta.total
        textoCentro(s, 16, 1, (math.floor(tiempo * 4) % 2 == 0) and C.verde or C.amarillo)
    else
        textoCentro("RECORD " .. save.record .. " M   ROBOT REPARADO", 16, 1, C.gris)
    end
    local y0 = 26
    for i = 1, filasTienda() do
        local y = y0 + (i - 1) * 15
        local sel = i == menu.tienda
        panel(6, y, 188, 13, sel and C.amarillo or C.oscuro)
        if i <= #MEJORAS then
            local m = MEJORAS[i]
            local nv = save[m.id]
            texto(m.nombre, 10, y + 4, 1, sel and C.amarillo or C.blanco)
            for k = 1, 6 do
                color((k <= nv) and C.verde or C.oscuro)
                love.graphics.rectangle("fill", 62 + (k - 1) * 7, y + 4, 5, 5)
            end
            local p = (nv >= 6) and "MAXIMO" or ("$" .. m.precios[nv + 1])
            local puede = nv < 6 and save.dinero >= m.precios[nv + 1]
            texto(p, 190 - textoAncho(p), y + 4, 1, (nv >= 6) and C.cian or (puede and C.amarillo or C.gris))
        elseif i <= #MEJORAS + #OBJETOS then
            local o = OBJETOS[i - #MEJORAS]
            texto(o.nombre, 10, y + 4, 1, sel and C.amarillo or C.blanco)
            texto("TIENES " .. save[o.id], 62, y + 4, 1, C.cian)
            local p = "$" .. o.precio
            texto(p, 190 - textoAncho(p), y + 4, 1, (save.dinero >= o.precio) and C.amarillo or C.gris)
        else
            textoCentro("VOLVER A LA MINA", y + 4, 1, sel and C.verde or C.blanco)
        end
    end
    -- explicacion del elegido
    local i = menu.tienda
    local y = 162
    if i <= #MEJORAS then
        local m = MEJORAS[i]
        local nv = save[m.id]
        textoCentro(m.txt, y, 1, C.blanco)
        local s = string.format(m.fmt, m.val[nv])
        if nv < 6 then s = s .. "  ->  " .. string.format(m.fmt, m.val[nv + 1]) end
        textoCentro(s, y + 8, 1, C.verde)
    elseif i <= #MEJORAS + #OBJETOS then
        textoCentro(OBJETOS[i - #MEJORAS].txt, y, 1, C.blanco)
    else
        textoCentro("LA GASOLINERA ESTA A LA DERECHA", y, 1, C.gris)
    end
    if aviso.t > 0 and aviso.txt and estado == "tienda" then
        color(C.negro, 0.7); love.graphics.rectangle("fill", 0, 176, W, 9)
        textoCentro(aviso.txt, 178, 1, aviso.col)
    end
    botones({{"A", "COMPRAR"}, {"B", "SALIR"}}, 189)
end

local function dibujarTitulo()
    -- fondo: corte de la tierra con capas
    for k = 0, 9 do
        local z = ZONAS[math.min(5, math.floor(k / 2) + 1)]
        color(z.tierra, 0.9); love.graphics.rectangle("fill", 0, 60 + k * 14, W, 14)
        color(z.roca); for c = 0, 8 do love.graphics.rectangle("fill", (c * 37 + k * 23) % 200, 64 + k * 14, 6, 4) end
        local mc = MIN[k % 8 + 1].col
        color(mc); love.graphics.rectangle("fill", (k * 53 + 20) % 190, 66 + k * 14, 3, 3)
    end
    color({0.4, 0.7, 1}); love.graphics.rectangle("fill", 0, 0, W, 60)
    color({0.3, 0.78, 0.3}); love.graphics.rectangle("fill", 0, 58, W, 3)
    -- tunel con el robot bajando
    local yb = 64 + (tiempo * 20) % 120
    color(C.negro, 0.6); love.graphics.rectangle("fill", 18, 60, 10, yb - 58)
    dibujarRobot(20, yb, 1, tiempo * 30, true, "abajo", false)
    if rnd() < 0.5 then chispazo(23, yb + 9, 1, {C.gris, C.naranja}) end
    for _, p in ipairs(parts) do color(p.col, math.min(1, p.vida * 3)); love.graphics.rectangle("fill", p.x, p.y, 1, 1) end
    textoArcoiris("EXCAVA", 8, 4, true)
    textoArcoiris("BOT", 32, 4, true)
    -- opciones
    for i, op in ipairs(TITULO_OPS) do
        local sel = i == menu.titulo
        local s = op
        if op == "SONIDO" then s = "SONIDO: " .. (save.sonido and "SI" or "NO") end
        if op == "NUEVA MINA" and sel and menu.confirmar then s = "SEGURO? A OTRA VEZ" end
        panel(50, 92 + (i - 1) * 18, 100, 14, sel and C.amarillo or C.oscuro)
        textoCentro(s, 97 + (i - 1) * 18, 1, sel and C.amarillo or C.blanco)
    end
    local s = "RECORD " .. save.record .. " M   $" .. save.dinero
    if save.corazones > 0 then s = s .. "   CORAZONES " .. save.corazones end
    color(C.negro, 0.6); love.graphics.rectangle("fill", 0, 167, W, 10)
    textoCentro(s, 169, 1, C.amarillo)
    botones({{"A", "ELEGIR"}}, 186)
end

local function dibujarPausa()
    color(C.negro, 0.7); love.graphics.rectangle("fill", 0, 0, W, H)
    textoCentro("PAUSA", 30, 3, C.amarillo)
    for i, op in ipairs(PAUSA_OPS) do
        local sel = i == menu.pausa
        local s = op
        if op == "SONIDO" then s = "SONIDO: " .. (save.sonido and "SI" or "NO") end
        panel(40, 62 + (i - 1) * 20, 120, 16, sel and C.amarillo or C.oscuro)
        textoCentro(s, 67 + (i - 1) * 20, 1, sel and C.amarillo or C.blanco)
    end
    local ayuda = {"ABAJO: CAVAR   LADOS: CAVAR PARED", "ARRIBA O A: VOLAR CON LA HELICE",
        "B: DINAMITA   X: TELEPORTE", "VENDE EN LA TIENDA, CARGA GASOLINA"}
    for k, s in ipairs(ayuda) do textoCentro(s, 128 + (k - 1) * 9, 1, C.gris) end
    botones({{"A", "OK"}, {"START", "SEGUIR"}}, 186)
end

local function dibujarFinal()
    color(C.negro, 0.75); love.graphics.rectangle("fill", 0, 0, W, H)
    for k = 1, 40 do
        local a = k * 0.6 + tiempo
        local r = 30 + (k * 7 + tiempo * 40) % 90
        color(ARCOIRIS[k % 6 + 1]); love.graphics.rectangle("fill", 100 + math.cos(a) * r, 90 + math.sin(a) * r, 2, 2)
    end
    textoArcoiris("LO LOGRASTE!", 40, 3, true)
    textoCentro("ENCONTRASTE EL CORAZON", 80, 1, C.blanco)
    textoCentro("DE LA TIERRA", 90, 1, C.blanco)
    textoCentro("+$25000", 108, 2, C.amarillo)
    textoCentro("CORAZONES ENCONTRADOS: " .. save.corazones, 130, 1, C.cian)
    textoCentro("PRUEBA UNA MINA NUEVA EN EL MENU", 142, 1, C.gris)
    if final.t > 2 then botones({{"A", "SEGUIR"}}, 180) end
end

local function dibujarRescate()
    color(C.negro, math.min(0.6, rescate.t * 0.5)); love.graphics.rectangle("fill", 0, 0, W, H)
    textoCentro(rescate.porque, 80, 1, C.rojo)
    textoCentro("LLEGA UN DRON DE RESCATE...", 94, 1, C.blanco)
end

function love.draw()
    love.graphics.setCanvas(canvas)
    love.graphics.clear(C.fondo[1], C.fondo[2], C.fondo[3], 1)
    if estado == "jugando" or estado == "pausa" then
        dibujarMundo()
        dibujarHUD()
        if rescate then dibujarRescate() end
        if final then dibujarFinal() end
        if estado == "pausa" then dibujarPausa() end
    elseif estado == "tienda" then dibujarTienda()
    elseif estado == "titulo" then dibujarTitulo()
    end
    love.graphics.setCanvas()
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(canvas, offX, offY, 0, escala, escala)
end
