# 슥슥 와이파이 자동 갱신 준비
# 평일 9:38 예약 작업이 실행한다. 아이폰 와이파이가 켜지는 9:40 전에
# iTunes(= Apple 연결 서비스)를 새로 시작하고, Sideloadly 갱신 프로그램이 떠 있는지 확인한다.

Stop-Process -Name iTunes, AppleMobileDeviceProcess -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

# Microsoft Store 버전 iTunes
Start-Process "shell:AppsFolder\AppleInc.iTunes_nzyj5cx40ttqa!iTunes" -WindowStyle Minimized

$daemon = Join-Path $env:LOCALAPPDATA "Sideloadly\sideloadlydaemon.exe"
if (-not (Get-Process sideloadlydaemon -ErrorAction SilentlyContinue) -and (Test-Path $daemon)) {
    Start-Process $daemon -WindowStyle Hidden
}
