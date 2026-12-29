# Локальный keep-alive для бесплатного Render-сервиса.
# Запускается Планировщиком задач Windows каждые 5 минут, пока компьютер включён и пользователь вошёл.
$ErrorActionPreference = 'SilentlyContinue'
$url = 'https://star-realms-online.onrender.com/api/health'
try {
    $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 100
    if ($response.StatusCode -eq 200) { exit 0 }
} catch {
    # Сервис мог засыпать: запрос сам разбудит его; при ошибке просто ждём следующего запуска.
}
exit 1
