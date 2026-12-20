# Primal Beast Pro (Umbrella API v2.0)

**Версия:** `v1.0.0`  
**Путь в меню:** `Heroes → Hero List → Primal Beast Pro`

Самодостаточный скрипт на Primal Beast (`npc_dota_hero_primal_beast`) для Umbrella v2.0 с абузами Trample, умным Onslaught, Uproar + Аганим Break, защитой Pulverize, чейн-станом Shard Rock Throw и встроенным автообновлением с GitHub.

## Основные функции и абузы

* **Абуз Trample (шаг 140u):** непрерывное движение по адаптивной орбите / плотному зигзагу вокруг цели с отключением автоатак в активном Trample (чтобы замах 0.6с не тормозил удары), авто-прожимом **Phase Boots**, опциональной **Shiva's Guard** и сейвом **Wind Waker Air-Walk** (неуязвимость с продолжением урона Trample).
* **Связка Onslaught + Trample:** автоматический прожим `Trample` прямо перед выпуском длинного `Onslaught` для нанесения серии проков на скорости `1200 u/s`.
* **Умный Onslaught:** предсказание траектории цели, авто-руление во время разгона (`70°/с`) и рывка (`50°/с`), а также мгновенный авто-выпуск (`primal_beast_onslaught_release`) при гарантированном попадании, килле или сбиве TP/каста.
* **Умный Uproar и Aghanim's Scepter:** авто-активация на 5 стаках (настраивается), приоритет волн Break по героям с пассивками (PA, Bristleback, Spectre, Huskar, Timber и др.), триггер брони при низком HP и авто-диспел при взятом таланте.
* **Pre-Pulverize и Shard Rock Throw:** автоматический прожим **BKB**, **Blade Mail**, **Shiva's Guard**, **Uproar** и **Trample** до/в момент ульта, жёсткая блокировка приказов на время канала `Pulverize` и добивающий чейн-стан камнем (`550–1800u`) с расчётом времени полёта.
* **Полная синергия предметов:** **Blink / Overwhelming Blink**, **Harpoon**, **Hex**, **Abyssal Blade**, **Orchid / Bloodthorn**, **Lotus Orb**, **Nullifier**, **Refresher Orb**, учёт **Eternal Shroud** / **Kaya & Sange** / **Sange & Yasha**, сбив Linken's Sphere, авто-стики и нейтральные сейвы.
* **Побег и Фарм:** клавиша `Escape` (диспел + предметы побега + Onslaught к фонтану/курсору/от врагов с быстрым отбрасыванием преследователя) и клавиша `Wave Clear` (быстрый фарм линий, леса и Рошана через Trample-зигзаг + Uproar).
* **Авто-киллстил и авто-сбив:** сбив TP и ченнелингов, добивание через `Rock Throw`, `Onslaught`, `Shiva's Guard` и `Harpoon`.
* **Визуалы и HUD:** линия и текущая дальность разгона Onslaught, радиус и счётчик шагов Trample, стаки Uproar, радиус Rock Throw, бейдж `УБИВАЮ`, кликабельные кнопки `ВКЛ/ВЫКЛ` на слотах инвентаря и встроенное автообновление с GitHub.

## Горячие клавиши

Настраиваются в **Main Settings** (`Heroes → Hero List → Primal Beast Pro`):
* **Клавиша комбо** (по умолчанию `Mouse5`) — полное комбо (инициация, предметы, Trample-орбита, Pulverize, Rock Throw).
* **Клавиша абуза Trample** — мгновенная активация Trample и плотная орбита/зигзаг по цели.
* **Клавиша прицела Onslaught** — разгон, авто-докрутка и авто-выпуск Onslaught в цель.
* **Клавиша побега (Escape)** — диспел, мобильные/сейв предметы и отход на Onslaught / Blink.
* **Клавиша фарма / пуша (Wave Clear)** — фарм волн, нейтралов и Рошана через Trample + Uproar.

## Установка

1. Скачайте [`primal_beast.lua`](https://raw.githubusercontent.com/ro33-it/Primal_Beast/main/primal_beast.lua) (или файл из [Releases](https://github.com/ro33-it/Primal_Beast/releases)).
2. Поместите `primal_beast.lua` в папку `Umbrella/scripts/`.
3. Перезагрузите скрипты в меню Umbrella и включите **Heroes → Hero List → Primal Beast Pro**.

## История изменений

Полный список изменений доступен в [`changelog.txt`](https://github.com/ro33-it/Primal_Beast/blob/main/changelog.txt).
