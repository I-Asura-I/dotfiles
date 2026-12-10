#!/usr/bin/env bash
# Установка Giat Greeter (экран входа) через greetd.
# Запуск:  sudo ~/dotfiles/greeter/install.sh
#
# Что делает:
#   1. ставит greetd и cage (маленький композитор только для экрана входа);
#   2. копирует экран в /etc/greetd/giat-greeter;
#   3. пишет /etc/greetd/config.toml (старый сохраняет в .bak);
#   4. выключает прежний экран входа (sddm/gdm/lightdm/ly) и включает greetd.
# Перезагрузку не делает - это ты сам, когда будешь готов.
#
# Откат (если что-то пошло не так): Ctrl+Alt+F2, войти в консоль, затем
#   sudo systemctl disable greetd && sudo systemctl enable <старый, например sddm>
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST=/etc/greetd/giat-greeter

if [[ $EUID -ne 0 ]]; then
    echo "Нужны права root: sudo $0"
    exit 1
fi
command -v qs >/dev/null || { echo "Не найден quickshell (qs)"; exit 1; }

echo "== Пакеты"
pacman -S --needed --noconfirm greetd cage

echo "== Файлы экрана -> $DEST"
install -d "$DEST"
install -m 644 "$SRC/shell.qml" "$DEST/shell.qml"

# чем запускать Hyprland: start-hyprland (новые версии) или Hyprland
if command -v start-hyprland >/dev/null; then sess=start-hyprland; else sess=Hyprland; fi
printf '{ "session": ["%s"] }\n' "$sess" > "$DEST/config.json"
echo "   сессия: $sess"

# папка, куда экран входа запоминает последнего пользователя и кладёт свой кэш
install -d -o greeter -g greeter -m 755 /var/cache/giat-greeter

echo "== /etc/greetd/config.toml"
if [[ -f /etc/greetd/config.toml && ! -f /etc/greetd/config.toml.bak ]]; then
    cp /etc/greetd/config.toml /etc/greetd/config.toml.bak
fi
cat > /etc/greetd/config.toml <<EOF
[terminal]
vt = 1

[default_session]
# cage -s: экран входа на весь экран, Ctrl+Alt+F1..F6 работают.
# XKB_*: раскладки us/ru, переключение Alt+Shift (как в Hyprland)
# QT_WAYLAND_DISABLE_WINDOWDECORATION: без рамки и заголовка «как у окна Windows»
command = "env QT_WAYLAND_DISABLE_WINDOWDECORATION=1 XKB_DEFAULT_LAYOUT=us,ru XKB_DEFAULT_OPTIONS=grp:alt_shift_toggle XDG_CACHE_HOME=/var/cache/giat-greeter XDG_STATE_HOME=/var/cache/giat-greeter cage -s -- qs -p $DEST"
user = "greeter"
EOF

echo "== Экран входа: прежний -> greetd"
for dm in sddm gdm lightdm ly; do
    if systemctl is-enabled "$dm" >/dev/null 2>&1; then
        echo "   выключаю $dm (вернуть: sudo systemctl enable $dm)"
        systemctl disable "$dm"
    fi
done
systemctl enable greetd

echo
echo "Готово. Перезагрузись, чтобы увидеть новый экран входа."
echo "Если не заработает: Ctrl+Alt+F2 -> войти в консоль -> sudo systemctl disable greetd"
