-- -- -- -- -- -- -- -- -- --
--          ASURA          --
--   личные настройки поверх райса 43PR   --
-- -- -- -- -- -- -- -- -- --

-- Этот файл загружается в самом конце hyprland.lua, поэтому всё, что тут
-- задано, главнее настроек райса. Здесь только то, что общее для всех компов.
-- Мониторы и прочее, что зависит от железа, лежит в local.lua (у каждого компа свой).
--
-- Бинды живут в keybinds.lua (их же показывает и меняет Super+I → Бинды).
-- Внешний вид окон - в Super+I → Внешний вид.

local home = os.getenv("HOME")

------------------------------
---- Переменные окружения ----
------------------------------

hl.env("QT_QPA_PLATFORMTHEME", "qt6ct") -- Qt-программы (Dolphin и др.) берут тему из qt6ct

-----------------------------
----- Цвета и рендеринг -----
-----------------------------

-- Решение проблемы с серостью демонстрации экрана в TeamSpeak
hl.config({
    render = {
        cm_auto_hdr = 0,      -- не переключать монитор в HDR при полноэкранном режиме
        cm_enabled = false,   -- выключить цветовой менеджмент целиком
    },
})

hl.config({
    misc = {
        force_default_wallpaper = 0, -- без стандартных аниме-обоев Hyprland
    },
})

----------------
---- Тачпад ----
----------------

-- 3 пальца влево/вправо - переключение рабочих столов
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

----------------------------------
---- Правила окон и столов ----
----------------------------------

-- Firefox: все окна по умолчанию → стол 3 (silent - не переключаться туда)
hl.window_rule({
    name      = "firefox-main",
    match     = { class = "^(firefox)$" },
    workspace = "3 silent",
})

-- Giat Music → стол 2 (один раз за сеанс).
-- Окно узнаётся по заголовку: в нём должно быть «Giat Music».
-- Проверить заголовок: hyprctl clients (строка title)
local music_moved = false
hl.on("window.title", function(w)
    if not music_moved
       and w.class == "firefox"
       and string.find(string.lower(w.title or ""), "giat music", 1, true) then
        hl.dispatch(hl.dsp.window.move({ workspace = 2, follow = false, window = w }))
        music_moved = true
    end
end)

-- fastfetch и окно с конфигом → стол 1
hl.window_rule({ name = "fastfetch",  match = { class = "^(fastfetch)$" },  workspace = "1 silent" })
hl.window_rule({ name = "hyprconfig", match = { class = "^(hyprconfig)$" }, workspace = "1 silent" })

-- Игнорировать запросы программ «разверни меня на весь экран»
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Исправляет перетаскивание в старых X11-программах (XWayland)
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Окно hyprland-run: плавающее, в левом нижнем углу
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

--------------------
---- Автозапуск ----
--------------------

-- Вызывается из автозапуска в hyprland.lua (один раз при старте Hyprland).
-- Quickshell и обои райс запускает сам - здесь их НЕ добавлять, иначе будет два бара.
function asura_autostart()
    -- стол 1: fastfetch, а через секунду справа от него этот файл в vim
    hl.exec_cmd("kitty --class fastfetch --hold fastfetch")
    hl.exec_cmd("sleep 1 && kitty --class hyprconfig -e vim -n " .. home .. "/.config/hypr/asura.lua")

    -- стол 3: Firefox
    hl.exec_cmd("firefox")
    -- стол 2: Giat Music (отдельным окном, правило выше перекинет его на стол 2).
    -- Firefox сам восстанавливает окна прошлой сессии, и музыка часто уже открыта -
    -- поэтому ждём 6 секунд и открываем новое окно, только если окна с «Giat Music» ещё нет.
    hl.exec_cmd([[sh -c 'sleep 6; hyprctl clients | grep -qi "giat music" || firefox --new-window https://music.giat.online']])
end
