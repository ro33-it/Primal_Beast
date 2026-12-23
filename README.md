# Primal Beast Pro (Umbrella API v2.0)

**Версия:** `v1.2.3`  
**Путь в меню:** `Heroes → Hero List → Primal Beast Pro`

Самодостаточный скрипт на Primal Beast (`npc_dota_hero_primal_beast`) для Umbrella v2.0 с плавной орбитой Trample, умным Onslaught, Uproar + Аганим Break, защитой Pulverize, чейн-станом Shard Rock Throw и встроенным автообновлением с GitHub.

## Основные функции

* **Абуз Trample:** плавная касательная орбита и широкий зигзаг вокруг цели без лишних остановок на автоатаку, авто-прожим **Phase Boots**, опциональная **Shiva's Guard** и сейв **Wind Waker**, плюс связка **Onslaught + Trample**.
* **Умный Onslaught:** предсказание траектории цели, авто-руление во время разгона и рывка, а также своевременный авто-выпуск при гарантированном попадании, килле или сбиве.
* **Умный Uproar и Aghanim's Scepter:** авто-активация на заданном числе стаков только когда враги реально в зоне удара/волн, приоритет волн Break по героям с пассивками (PA, Bristleback, Spectre, Huskar, Timber и др.), триггер брони при низком HP и авто-диспел с талантом.
* **Pre-Pulverize и Shard Rock Throw:** автоматический прожим **BKB**, **Blade Mail**, **Shiva's Guard**, **Uproar** до ульта, защита канала `Pulverize`, **продление стана Onslaught после Pulverize** (Trample-орбита стартует только после разгона), запрет `Pulverize` во время активного `Trample` и чейн-стан броском камня с упреждением.
* **Полная синергия предметов:** **Blink / Overwhelming Blink**, **Harpoon**, **Hex**, **Abyssal Blade**, **Orchid / Bloodthorn**, **Lotus Orb**, **Nullifier**, **Refresher Orb**, учёт **Eternal Shroud** / **Kaya & Sange**, сбив Linken's Sphere, авто-стики и нейтральные сейвы.
* **Побег и Фарм:** клавиша `Escape` (диспел + обычные и нейтральные предметы побега + Onslaught в безопасную сторону) и клавиша `Wave Clear` (фарм линий, леса и Рошана).
* **Авто-киллстил и авто-сбив:** сбив TP (в том числе опциональное **сбитие TP в тумане** через `Rock Throw` / `Onslaught`) и прерываемых заклинаний (`Rock Throw`, `Onslaught`, `Pulverize`, `Hex`, `Abyssal`, `Eul`), а также добивание (`Rock Throw`, `Uproar` с Аганимом, `Pulverize`, `Onslaught`, `Shiva's Guard`, `Harpoon`) с точным расчётом урона и упреждением.
* **Визуалы и HUD:** линия разгона Onslaught, радиус Trample, стаки Uproar, радиус Rock Throw, метка `УБИВАЮ`, кликабельные кнопки `ВКЛ/ВЫКЛ` на слотах инвентаря и автообновление с GitHub.

## Горячие клавиши

Настраиваются в **Main Settings** (`Heroes → Hero List → Primal Beast Pro`):
* **Клавиша комбо** (по умолчанию `Mouse5`) — полное комбо (инициация через Onslaught/Blink, предметы, Pulverize, продление стана Onslaught, затем Trample-орбита и Rock Throw).
* **Клавиша прицела Onslaught** — разгон, авто-руление и авто-выпуск Onslaught в цель.
* **Клавиша побега (Escape)** — диспел, предметы и нейтралки побега, отход на Onslaught / Blink.
* **Клавиша фарма / пуша (Wave Clear)** — фарм волн, нейтралов и Рошана.

## Установка

1. Скачайте [`primal_beast.lua`](https://raw.githubusercontent.com/ro33-it/Primal_Beast/main/primal_beast.lua) (или файл из [Releases](https://github.com/ro33-it/Primal_Beast/releases)).
2. Поместите `primal_beast.lua` в папку `Umbrella/scripts/`.
3. Перезагрузите скрипты в меню Umbrella и включите **Heroes → Hero List → Primal Beast Pro**.

## История изменений

Полный список изменений доступен в [`changelog.txt`](https://github.com/ro33-it/Primal_Beast/blob/main/changelog.txt).