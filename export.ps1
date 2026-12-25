$o='C:\export'; New-Item -ItemType Directory -Force $o | Out-Null
Copy-Item C:\Windows\System32\inetsrv $o\inetsrv -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $o\Framework64 | Out-Null
Copy-Item C:\Windows\Microsoft.NET\Framework64\v4.0.30319\* $o\Framework64 -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $o\GAC | Out-Null
foreach($g in 'GAC_64','GAC_MSIL'){ Get-ChildItem C:\Windows\Microsoft.NET\assembly\$g -Directory -Filter 'System*' | % { Copy-Item $_.FullName "$o\GAC\$g-$($_.Name)" -Recurse -Force } }
# the native pieces a Classic ASP request goes through: the kernel listener, the script engines and the COM objects
# a page can create
New-Item -ItemType Directory -Force $o\System32\drivers | Out-Null
foreach($f in 'drivers\http.sys','vbscript.dll','jscript.dll','jscript9.dll','scrrun.dll','msxml3.dll','msxml6.dll','oleaut32.dll','asycfilt.dll','comsvcs.dll','iertutil.dll','urlmon.dll','wininet.dll','msado15.dll','asp.dll'){ $p="C:\Windows\System32\$f"; if(Test-Path $p){ Copy-Item $p "$o\System32\$f" -Force } }
foreach($d in 'C:\Program Files\Common Files\System\ado','C:\Windows\System32\inetsrv\config'){ if(Test-Path $d){ Copy-Item $d "$o\$(Split-Path $d -Leaf)" -Recurse -Force } }
Get-WindowsFeature | ? Installed | % Name | Set-Content $o\features.txt
Get-ChildItem C:\inetpub -Recurse -File -ErrorAction SilentlyContinue | % FullName | Set-Content $o\inetpub-files.txt
tar.exe -czf C:\export.tgz -C C:\ export
(Get-Item C:\export.tgz).Length
