$o='C:\export'; New-Item -ItemType Directory -Force $o | Out-Null
Copy-Item C:\Windows\System32\inetsrv $o\inetsrv -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $o\Framework64 | Out-Null
Copy-Item C:\Windows\Microsoft.NET\Framework64\v4.0.30319\* $o\Framework64 -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $o\GAC | Out-Null
foreach($g in 'GAC_64','GAC_MSIL'){ Get-ChildItem C:\Windows\Microsoft.NET\assembly\$g -Directory -Filter 'System*' | % { Copy-Item $_.FullName "$o\GAC\$g-$($_.Name)" -Recurse -Force } }
Get-ChildItem C:\inetpub -Recurse -File -ErrorAction SilentlyContinue | % FullName | Set-Content $o\inetpub-files.txt
tar.exe -czf C:\export.tgz -C C:\ export
(Get-Item C:\export.tgz).Length
