# 슥슥 와이파이 연결 감시
# 평일 근무시간에 5분마다 예약 작업이 실행한다.
# 아이폰이 네트워크(Bonjour)에는 보이는데 Apple 연결 서비스 목록에 없으면
# (와이파이가 끊겼다 다시 붙으면 생기는 문제) iTunes를 재시작한다.

$ErrorActionPreference = 'SilentlyContinue'
$log = Join-Path $env:LOCALAPPDATA 'milkey-watch.log'
$stamp = Join-Path $env:LOCALAPPDATA 'milkey-watch.last'

function Get-NetworkDeviceCount {
    # usbmuxd(127.0.0.1:27015)에 ListDevices 요청
    $client = New-Object Net.Sockets.TcpClient
    try { $client.Connect('127.0.0.1', 27015) } catch { return 0 }
    try {
        $s = $client.GetStream()
        $s.ReadTimeout = 3000
        $xml = '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>MessageType</key><string>ListDevices</string><key>ClientVersionString</key><string>milkey-watch</string><key>ProgName</key><string>milkey-watch</string></dict></plist>'
        $body = [Text.Encoding]::UTF8.GetBytes($xml)
        $hdr = New-Object byte[] 16
        [BitConverter]::GetBytes([uint32](16 + $body.Length)).CopyTo($hdr, 0)
        [BitConverter]::GetBytes([uint32]1).CopyTo($hdr, 4)
        [BitConverter]::GetBytes([uint32]8).CopyTo($hdr, 8)
        [BitConverter]::GetBytes([uint32]1).CopyTo($hdr, 12)
        $s.Write($hdr, 0, 16); $s.Write($body, 0, $body.Length)
        $h = New-Object byte[] 16; $got = 0
        while ($got -lt 16) { $n = $s.Read($h, $got, 16 - $got); if ($n -le 0) { return 0 }; $got += $n }
        $len = [BitConverter]::ToUInt32($h, 0) - 16
        $buf = New-Object byte[] $len; $got = 0
        while ($got -lt $len) { $n = $s.Read($buf, $got, $len - $got); if ($n -le 0) { break }; $got += $n }
        $text = [Text.Encoding]::UTF8.GetString($buf, 0, $got)
        return ([regex]::Matches($text, '<string>Network</string>')).Count
    } catch { return 0 } finally { $client.Close() }
}

function Test-PhoneOnNetwork {
    # dns-sd로 3초간 아이폰 와이파이 광고(_apple-mobdev2)를 찾는다
    $out = Join-Path $env:TEMP 'milkey-dnssd.txt'
    $p = Start-Process dns-sd -ArgumentList '-B', '_apple-mobdev2._tcp' -RedirectStandardOutput $out -WindowStyle Hidden -PassThru
    Start-Sleep -Seconds 3
    Stop-Process -Id $p.Id -Force
    Start-Sleep -Milliseconds 300
    return [bool](Select-String -Path $out -Pattern ' Add ' -Quiet)
}

if ((Get-NetworkDeviceCount) -gt 0) { exit 0 }
if (-not (Test-PhoneOnNetwork)) { exit 0 }

# 재시작 직후 아직 연결 중일 수 있으니 10분 안엔 다시 하지 않는다
if (Test-Path $stamp) {
    if (((Get-Date) - (Get-Item $stamp).LastWriteTime).TotalMinutes -lt 10) { exit 0 }
}
Set-Content -Path $stamp -Value (Get-Date) -Encoding utf8
Add-Content -Path $log -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') 아이폰 미인식 -> iTunes 재시작" -Encoding utf8
& (Join-Path $PSScriptRoot 'restart-itunes.ps1')
