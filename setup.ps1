param([string]$Role = 'target', [string]$Case = 'iis-aspnet')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# iis-aspnet: Microsoft's IIS + ASP.NET image, pinned. classic-asp: Microsoft's IIS image at the December 2026
# servicing level, with the Classic ASP role added the way Server Manager adds it.
$img = @{
  'iis-aspnet'  = 'mcr.microsoft.com/dotnet/framework/aspnet:4.8.1-20261013-windowsservercore-ltsc2022'
  'classic-asp' = 'mcr.microsoft.com/windows/servercore/iis:20261210-windowsservercore-ltsc2022'
}[$Case]
if (-not $img) { throw "unknown case $Case" }
New-Item -ItemType Directory -Force C:\lab | Out-Null
# the runner's docker service is sometimes still starting
Start-Service docker -ErrorAction SilentlyContinue
for ($i = 0; $i -lt 30 -and -not (docker version --format '{{.Server.Version}}' 2>$null); $i++) { Start-Sleep 5 }
docker pull -q $img
docker rm -f web 2>$null | Out-Null
$global:LASTEXITCODE = 0
$ports = @('-p', '8080:80')
if ($Role -eq 'replica') { $ports += @('-p', '2222:22') }
docker run -d --name web @ports $img
if ($LASTEXITCODE) { throw 'container did not start' }

# the page a new IIS site shows
Set-Content C:\lab\iisstart.htm '<!DOCTYPE html><html><head><title>IIS Windows Server</title></head><body><h1>Internet Information Services</h1></body></html>'
docker cp C:\lab\iisstart.htm web:C:\inetpub\wwwroot\iisstart.htm

if ($Case -eq 'classic-asp') {
  docker exec web powershell -NoProfile -Command "Install-WindowsFeature Web-ASP | Out-Null; (Get-WindowsFeature Web-ASP).InstallState"
  if ($LASTEXITCODE) { throw 'Web-ASP did not install' }
  # the site's one page: a classic ASP page with the default session state
  Set-Content C:\lab\default.asp '<%@ Language="VBScript" %><html><head><title>Welcome</title></head><body><h1>Welcome</h1><p>Server time: <%= Now() %></p></body></html>'
  docker cp C:\lab\default.asp web:C:\inetpub\wwwroot\default.asp
}

if ($Role -eq 'replica') {
  # a shell inside the container, for the person working on the replica
  Invoke-WebRequest 'https://github.com/PowerShell/Win32-OpenSSH/releases/latest/download/OpenSSH-Win64.zip' -OutFile C:\lab\ssh.zip
  Expand-Archive C:\lab\ssh.zip C:\lab\ssh -Force
  Set-Content C:\lab\dev.pub $env:DEV_PUBKEY
  Set-Content C:\lab\sshd.ps1 @'
$ErrorActionPreference = 'Stop'
$pw = ConvertTo-SecureString ([Guid]::NewGuid().ToString('N') + 'aA1!') -AsPlainText -Force
New-LocalUser -Name dev -Password $pw -PasswordNeverExpires | Out-Null
Add-LocalGroupMember -Group Administrators -Member dev
& C:\OpenSSH\install-sshd.ps1 | Out-Null
New-Item -ItemType Directory -Force C:\ProgramData\ssh | Out-Null
New-Item -Path HKLM:\SOFTWARE\OpenSSH -Force | Out-Null
New-ItemProperty -Path HKLM:\SOFTWARE\OpenSSH -Name DefaultShell -Value C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -PropertyType String -Force | Out-Null
$ak = 'C:\ProgramData\ssh\administrators_authorized_keys'
Set-Content $ak (Get-Content C:\dev.pub)
Remove-Item C:\dev.pub
icacls.exe $ak /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F' | Out-Null
icacls.exe $ak /setowner Administrators | Out-Null
Start-Service sshd
(Get-Service sshd).Status
# no way out of the replica except replies to the host that publishes its ports
$if = (Get-NetRoute -DestinationPrefix 0.0.0.0/0).ifIndex
$gw = (Get-NetRoute -DestinationPrefix 0.0.0.0/0).NextHop
New-NetRoute -DestinationPrefix 10.0.0.0/8 -InterfaceIndex $if -NextHop $gw -PolicyStore ActiveStore | Out-Null
Remove-NetRoute -DestinationPrefix 0.0.0.0/0 -Confirm:$false
'@
  docker cp C:\lab\ssh\OpenSSH-Win64 web:C:\OpenSSH
  docker cp C:\lab\dev.pub web:C:\dev.pub
  docker cp C:\lab\sshd.ps1 web:C:\sshd.ps1
  docker exec web powershell -NoProfile -ExecutionPolicy Bypass -File C:\sshd.ps1
  docker exec web cmd /c del C:\sshd.ps1
}

for ($i = 0; $i -lt 30; $i++) {
  $r = Invoke-WebRequest http://127.0.0.1:8080/ -UseBasicParsing -SkipHttpErrorCheck -ErrorAction SilentlyContinue
  if ($r.StatusCode -eq 200) { break }
  Start-Sleep 3
}
Write-Host "GET / -> $($r.StatusCode)"
if ($r.StatusCode -ne 200) { throw 'site not ready' }
