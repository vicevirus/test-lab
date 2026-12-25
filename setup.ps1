$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# IIS with ASP.NET 4.x, as Server Manager installs it
Install-WindowsFeature Web-Server, Web-Asp-Net45, Web-Mgmt-Tools | Out-Null

# The box stays on the October 2026 .NET Framework cumulative update (KB5127693)
$msuUrl = 'https://catalog.s.download.windowsupdate.com/d/msdownload/update/software/secu/2026/10/windows10.0-kb5127693-x64-ndp481_4e84967600fe142948af741fa2b2736f8ed88637.msu'
$work = 'C:\lab\cu'
New-Item -ItemType Directory -Force $work, "$work\msu", "$work\cab" | Out-Null
Invoke-WebRequest $msuUrl -OutFile "$work\cu.msu"
expand.exe -F:* "$work\cu.msu" "$work\msu" | Out-Null
Get-ChildItem "$work\msu" | Format-Table Name, Length -AutoSize | Out-String | Write-Host
foreach ($cab in Get-ChildItem "$work\msu\*.cab" | Where-Object Name -notmatch 'WSUSSCAN') {
  expand.exe -F:* $cab.FullName "$work\cab" | Out-Null
}
$found = Get-ChildItem "$work\cab" -Recurse -Filter System.Web.dll
$found | ForEach-Object { '{0}  {1}  {2}' -f $_.FullName.Substring($work.Length), $_.Length, $_.VersionInfo.FileVersion } | Write-Host

$gac = 'C:\Windows\Microsoft.NET\assembly'
$targets = @{ 'GAC_64' = 'amd64_'; 'GAC_32' = 'x86_' }
foreach ($g in $targets.Keys) {
  $dst = "$gac\$g\System.Web\v4.0_4.0.0.0__b03f5f7f11d50a3a\System.Web.dll"
  $src = $found | Where-Object { $_.FullName -match ('\\' + $targets[$g] + 'system.web_') -and $_.FullName -notmatch '\\r\\' } | Select-Object -First 1
  if (-not $src) { throw "no full System.Web.dll for $g in the CU" }
  Write-Host "before $g $((Get-Item $dst).VersionInfo.FileVersion)"
  takeown.exe /f $dst | Out-Null
  icacls.exe $dst /grant 'Administrators:F' | Out-Null
  Copy-Item $src.FullName $dst -Force
  Write-Host "after  $g $((Get-Item $dst).VersionInfo.FileVersion)"
}
# stale native images of the old file would be rejected anyway; drop them so the IL is used
Get-ChildItem 'C:\Windows\assembly\NativeImages_v4.0.30319_*\System.Web' -Directory -ErrorAction SilentlyContinue | ForEach-Object {
  takeown.exe /f $_.FullName /r /d y | Out-Null
  icacls.exe $_.FullName /grant 'Administrators:F' /t | Out-Null
  Remove-Item $_.FullName -Recurse -Force
}
iisreset.exe /restart | Out-Null

Write-Host "OS $([Environment]::OSVersion.Version) $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').UBR)"
Write-Host ".NET release $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Release)"
foreach ($f in 'C:\Windows\System32\inetsrv\iisutil.dll', 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\aspnet_filter.dll', 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\webengine4.dll') {
  Write-Host "$f $((Get-Item $f).VersionInfo.FileVersion)"
}
(Invoke-WebRequest http://127.0.0.1/ -UseBasicParsing).StatusCode | Write-Host
