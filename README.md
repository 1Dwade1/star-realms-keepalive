# Keep-alive для Java-версии «Звёздных империй» на Render

Render засыпает бесплатный веб-сервис после **15 минут без входящего трафика** (HTTP-запросов или сообщений существующих WebSocket-соединений). Это правило тарифа `free`, а не приложения; отключить его в настройках Render нельзя. Чтобы сервис не засыпал, нужно периодически запрашивать его healthcheck:

```
https://star-realms-online.onrender.com/api/health
```

Сам сервис и его исходники остаются в приватных репозиториях; здесь нет ни кода игры, ни секретов — только публичный health-URL.

## Текущее состояние (29.12.2026)

- **Работает сейчас — локальный fallback на Windows:** задача Планировщика задач `StarRealmsKeepAlive` запускает `local/ping-hidden.vbs` → `local/ping-local.ps1` каждые 5 минут, пока этот компьютер включён и пользователь вошёл в систему. Проверено: `LastTaskResult = 0`, первые запуски прошли, сервис отвечает без холодного старта. Это не облачный мониторинг: если компьютер выключен, пинги не идут.
- **Облачный резерв — GitHub Actions:** два workflow (`keep-awake.yml`, `keep-awake-backup.yml`) умеют пинговать сервис каждые 5 минут; ручной запуск через `workflow_dispatch` прошёл успешно (health = 200). **Однако плановые запуски (`schedule`) для этого нового публичного репозитория GitHub пока не начал** — за 40+ минут после создания не было ни одного события `schedule` (несмотря на активный workflow и работоспособный GitHub Actions). Возможно, GitHub задерживает первый плановый запуск; загляните в Actions позже. Пока на них нельзя полагаться как на единственный keep-alive.

## Варианты для 24/7 без вашего компьютера

1. **Бесплатный внешний монитор** — UptimeRobot, cron-job.org, Better Stack и т. п.: создать аккаунт (обычно вход через GitHub/Google), добавить HTTP-монитор на `https://star-realms-online.onrender.com/api/health` с интервалом 5 минут. Это самый надёжный бесплатный вариант; аккаунт я за вас создать не могу.
2. **Render Starter** (платный compute-план, ~$7/мес) — снимает засыпание и разрешает persistent disk для SQLite. Это единственный способ получить «всегда включено» без внешних пингов.
3. **VPS** с Docker и томом — если нужен полный контроль.

## Локальный fallback: как проверить и удалить

Установленная задача:

```powershell
Get-ScheduledTask -TaskName StarRealmsKeepAlive
Get-ScheduledTaskInfo -TaskName StarRealmsKeepAlive   # LastTaskResult должен быть 0
Start-ScheduledTask -TaskName StarRealmsKeepAlive     # запустить прямо сейчас
```

Удалить:

```powershell
Unregister-ScheduledTask -TaskName StarRealmsKeepAlive -Confirm:$false
```

Заново установить (Windows PowerShell от имени администратора):

```powershell
$vbs = (Resolve-Path .\local\ping-hidden.vbs).Path
$action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "`"$vbs`""
$once = New-ScheduledTaskTrigger -Once -At ((Get-Date).AddMinutes(1)) -RepetitionInterval (New-TimeSpan -Minutes 5) -RepetitionDuration (New-TimeSpan -Days 3650)
$logon = New-ScheduledTaskTrigger -AtLogOn
Register-ScheduledTask -TaskName StarRealmsKeepAlive -Action $action -Trigger @($once, $logon) -Force
```

Скрипт `local/ping-local.ps1` просто делает `Invoke-WebRequest` к `/api/health` с таймаутом 100 с; `ping-hidden.vbs` запускает его без окна консоли.

## Как устроен GitHub Actions-вариант

- `.github/workflows/keep-awake.yml`: cron `*/5 * * * *`, один пинг и раз в месяц коммит `.keepalive` (чтобы GitHub не отключил плановый workflow после 60 дней без активности репозитория). Права `contents: write` нужны только для этого коммита; секретов нет.
- `.github/workflows/keep-awake-backup.yml`: упрощённый дубль с явным списком минут `3,8,13,...,58`.
- Публичный репозиторий выбран потому, что минуты GitHub Actions для публичных репозиториев бесплатны; в приватном репозитории запуск каждые 5 минут не уложился бы в бесплатные 2 000 минут в месяц.

## Важные ограничения

- **Лимит Render:** на workspace даётся **750 бесплатных instance-часов в месяц**. Один сервис, работающий круглосуточно, расходует ~720–744 часа; запас всего несколько часов. Если Render предупредит о приближении лимита или приостановит сервис до начала месяца — отключите пинги (или локальную задачу) или перейдите на платный план. Render уведомляет об этом по почте.
- **Render может перезапустить** бесплатный сервис в любой момент; при рестарте/деплое локальная SQLite-база всё равно теряется, keep-alive этого не предотвращает. Keep-alive лишь не даёт сервису уснуть по таймеру простоя.
- **GitHub Actions** может задерживать плановые запуски под нагрузкой; при пропуске дольше 15 минут сервис успеет заснуть, но следующий пинг разбудит его (первый запрос будет медленнее).
- Если нужен гарантированный всегда-включённый сервис без пингов и с сохранением данных — это **платный инстанс Render** (Starter) и persistent disk, либо VPS.

## Отключить всё

- Локально: `Unregister-ScheduledTask -TaskName StarRealmsKeepAlive -Confirm:$false`.
- В GitHub: Actions → **Keep Star Realms awake** / **(backup ping)** → `…` → Disable workflow, либо удалить репозиторий.
- После отключения сервис снова начнёт засыпать после 15 минут простоя.
