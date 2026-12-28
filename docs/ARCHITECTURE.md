# First Degree — архитектура проекта

Срез по исходникам в коммите `43bcf05`. Сверяй пути и поведение с рабочей веткой. [Правила разработки](../AGENTS.md) · [Состояние работ](ROADMAP.md)

## Запуск и перемещение

[project.godot](../project.godot) задаёт Godot 4.7, Forward+, Jolt Physics, список Autoload и стартовую сцену `scenes/MainMenu.tscn`. [GameManager](../scripts/autoload/GameManager.gd) управляет сменой сцен, включая пролог, исследование, допрос и эпилог. При работе с участком начинай с `scenes/world/PoliceStationFloor.tscn`. В репозитории также есть отдельная сцена `Office3D.tscn`.

- [PoliceStationFloor](../scripts/world/PoliceStationFloor.gd) создаёт геометрию, мебель, двери и интерактивные зоны программно. Проверяй привязки коллизий и предметов при изменении размеров.
- [ResidentialBlock](../scripts/world/block/ResidentialBlock.gd) собирает квартал с помощью `BlockKit`, `CornerStore` и `Walkup`. Маршруты определены в `GameManager.LOCATIONS` и `EXITS`. У главной двери участка назначен обработчик `GameManager.travel`.
- [Player3D](../scenes/Player3D.tscn) объединяет `CharacterBody3D`, [контроллер](../scripts/exploration/PlayerController3D.gd) с `move_and_slide()` и [PlayerInteractor](../scripts/interaction/PlayerInteractor.gd). Действие `interact` привязано к E. ЛКМ разрешена целям с `allow_primary_click`. Перед выполнением действия цель проверяется повторно. Для интерактивных объектов выделен физический слой 4.
- [DEV-меню](../scripts/ui/DevMenu.gd) подключает `DevController`. Параметры определены в [ControllerSettings](../scripts/exploration/ControllerSettings.gd). Расширение капсулы проверяется через `intersect_shape`. Локальные настройки хранятся в `user://dev_controller.cfg`. Подробнее в [документации контроллера](PlayerController-RU.md).

## Игровое состояние и сохранения

В `scripts/autoload/` находятся глобальные сервисы. `GameManager` ведёт энергию, флаги и `world_state`. За задачи отвечает `ObjectiveManager`, за заметки — `NotebookManager`, за события открытий — `DiscoveryEventManager`, за профиль подозреваемого — `SuspectProfileManager`.

[SaveManager](../scripts/autoload/SaveManager.gd) работает с [SaveData](../scripts/save/SaveData.gd). Версия схемы на момент обзора — 1. В слоте есть путь сцены, позиция игрока, игровое состояние, состояние диалогов и статусы задач. При добавлении поля проверь запись, загрузку старого слота и повторное взаимодействие после загрузки.

## Диалоги и представление

Сценарии Уэллера и Сколфилда лежат в `data/ink/chapter1/` рядом со скомпилированными файлами. Включены плагины InkGD и Ink CSV Sync. [InkStorySession](../scripts/dialogue/InkStorySession.gd) связывает метаданные сценария с уликами, тактиками и событиями. См. также `DialogueStateManager`, `scripts/vn/DialogueUI.gd`, `InterrogationUI.gd` и `scripts/ui/DialogueStage.gd`.

Ресурсы персонажей находятся в `data/characters/`. Внутренние идентификаторы вроде `scolfield` используются в нескольких системах. Сохраняй их при правках отображаемых имён.

## Папка, улики и терминал

[InventoryUI](../scripts/ui/InventoryUI.gd) открывает `CaseFileUI.tscn` с `CaseDocumentViewer`. Справочный разворот описан в [ресурсе дела](../data/cases/chapter1/case_4417_c.tres). Каталог первичных материалов [materials.tres](../data/cases/materials.tres) читает `CaseMaterialLibrary`. [CaseMaterial](../scripts/cases/CaseMaterial.gd) разделяет просмотр, осмотр детали и завершение изучения.

В `scripts/rpd/` находятся `RpdTerminal`, архив, просмотр медиа, почта и база данных. Записи из [directory.tres](../data/rpd/directory.tres) обслуживают `DatabaseRepository` и `DatabaseSearchService`. Навигация терминала хранится в `world_state["rpd"]`, прогресс изучения — во флагах. [Инструкция по подключению материалов и записей](RPD-OS.md).

## Интерфейс и проверки

[LocalizationManager](../scripts/autoload/LocalizationManager.gd) использует русский по умолчанию и английский как резервный язык. Переводы находятся в `data/translations/`. Для оформления см. `UIPalette`, `UITheme`, `ThemeManager` и `WorldPalette`.

После импорта проекта соответствующие тестовые сцены можно запустить из корня, если Godot доступен в PATH.

```powershell
godot --headless --path . res://tests/ControllerTest.tscn
godot --headless --path . res://tests/RpdDataTest.tscn
```
