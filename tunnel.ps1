param($Role, $Minutes, $HttpPort, $SshPort, $AdminPort)
$ErrorActionPreference = 'Stop'

# operator admin access (sshd on the runner, key auth only)
Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0 | Out-Null
$cfg = "$env:ProgramData\ssh\sshd_config"
Start-Service sshd; Stop-Service sshd
(Get-Content $cfg) -replace '^#?PasswordAuthentication .*', 'PasswordAuthentication no' | Set-Content $cfg
Set-Content "$env:ProgramData\ssh\administrators_authorized_keys" $env:ADMIN_PUBKEY
icacls.exe "$env:ProgramData\ssh\administrators_authorized_keys" /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F' | Out-Null
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -Value 'C:\Program Files\PowerShell\7\pwsh.exe' -PropertyType String -Force | Out-Null
Start-Service sshd

$key = "$env:RUNNER_TEMP\relay"
Set-Content $key $env:RELAY_KEY -NoNewline
Add-Content $key "`n"
icacls.exe $key /inheritance:r /grant "$($env:USERNAME):R" | Out-Null

$fw = @('-R', "127.0.0.1:${HttpPort}:127.0.0.1:8080", '-R', "127.0.0.1:${AdminPort}:127.0.0.1:22")
if ($Role -eq 'replica') { $fw += @('-R', "127.0.0.1:${SshPort}:127.0.0.1:2222") }
$deadline = (Get-Date).AddMinutes([int]$Minutes)
Write-Host "role $Role up until $deadline"
while ((Get-Date) -lt $deadline) {
  $p = Start-Process ssh.exe -PassThru -NoNewWindow -ArgumentList (@('-N', '-i', $key, '-o', 'StrictHostKeyChecking=accept-new', '-o', 'ServerAliveInterval=20', '-o', 'ExitOnForwardFailure=yes') + $fw + @("labrelay@$env:RELAY_HOST"))
  while (-not $p.HasExited -and (Get-Date) -lt $deadline) { Start-Sleep 10 }
  if (-not $p.HasExited) { $p.Kill() }
  Start-Sleep 5
}
