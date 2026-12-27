# BeamLauncher iOS (Fan Port Shell)

Нативная оболочка лаунчера для iPhone / iPad на **SwiftUI** (iOS 16+) без сторонних зависимостей.

## Возможности
- **Импорт и распаковка `.zip`** из приложения «Файлы» (чистый Swift + встроенный фреймворк `Compression`, потоковая распаковка Store/Deflate + поддержка ZIP64 и защита от path traversal).
- **Инспектор ПК-архивов BeamNG.drive** (`BeamArchiveInspector.swift`): проверяет структуру архива (`Bin64 / .exe`, `content/vehicles`, `content/levels`, `.jbeam`, `.dae`, `.lua`, `version.txt`).
- **Менеджер архивов**: выбор активного пакета, просмотр корневых файлов, перепроверка, удаление и подсчёт занятого места.
- **Настройки и живая консоль** с фильтрацией по уровню логов (`INFO`, `OK`, `WARN`, `ERR`).
- **Точка подключения движка** (`Services/EngineBridge.swift`): протокол `BeamEngineRuntime` для подключения собственного 3D-рендерера (SceneKit / Metal / JBeam-парсера) в будущем.

## Как собрать и установить на iPhone
1. Откройте `BeamLauncherIOS.xcodeproj` в **Xcode 15+**.
2. В настройках таргета `BeamLauncherIOS` → **Signing & Capabilities** выберите свой Apple ID (Team) и при необходимости измените Bundle Identifier.
3. Подключите iPhone по кабелю и нажмите **Run (⌘R)** — либо сделайте **Product → Archive** для экспорта `.ipa` (для установки через AltStore / SideStore).
