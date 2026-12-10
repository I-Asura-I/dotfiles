#!/usr/bin/env python3
# Заряд мышки Attack Shark через донгл 1d57:fa60.
# Протокол разобран в проекте Attack Shark Battery KDE (MIT).
# Печатает строку при каждом изменении: "<процент> <состояние>"
# Состояния: battery / charging / asleep / absent / noaccess

import glob
import os
import select
import subprocess
import time

ASLEEP_AFTER = 30   # донгл молчит дольше 30 с — мышка спит или на проводе
MOVED_WINDOW = 60   # курсор двигался за последнюю минуту — мышка не спит


def find_device():
    """Ищем hidraw служебного канала донгла. Номер меняется при каждом переподключении."""
    for node in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        try:
            with open(os.path.join(node, "device/../modalias")) as f:
                modalias = f.read().strip()
        except OSError:
            continue
        if modalias.startswith("usb:v1D57pFA60") and modalias.endswith("in02"):
            return "/dev/" + os.path.basename(node)
    return None


def cursor():
    """Где сейчас курсор (по словам Hyprland). Не вышло — пустая строка."""
    try:
        result = subprocess.run(["hyprctl", "cursorpos"], capture_output=True, text=True, timeout=2)
        return result.stdout.strip()
    except Exception:
        return ""


last_said = None


def say(text):
    """Печатаем, только если что-то изменилось."""
    global last_said
    if text != last_said:
        print(text, flush=True)
        last_said = text


level = 0
last_pos = cursor()
last_move = 0.0

while True:
    path = find_device()
    if path is None:
        say(f"{level} absent")
        time.sleep(4)
        continue

    try:
        fd = os.open(path, os.O_RDONLY)
    except PermissionError:
        say(f"{level} noaccess")
        time.sleep(10)
        continue

    last_frame = time.time()
    try:
        while True:
            ready, _, _ = select.select([fd], [], [], 5)
            now = time.time()

            # Двигался ли курсор с прошлой проверки
            pos = cursor()
            if pos and pos != last_pos:
                last_move = now
            last_pos = pos

            if ready:
                data = os.read(fd, 64)
                if len(data) >= 5 and data[0] == 0x03 and data[2] == 0x40 and data[4] <= 100:
                    level = data[4]
                    last_frame = now
                    state = "charging" if data[3] == 0x03 else "battery"
                    say(f"{level} {state}")

            if now - last_frame > ASLEEP_AFTER:
                # Донгл молчит. Курсор двигался недавно — значит, мышка на проводе.
                if now - last_move < MOVED_WINDOW:
                    say(f"{level} charging")
                else:
                    say(f"{level} asleep")
    except OSError:
        pass  # донгл выдернули — пойдём искать заново
    finally:
        os.close(fd)
