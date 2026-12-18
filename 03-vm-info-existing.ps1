# Spesifikasi, memori (sisi host), dan ukuran disk VM yang sudah ada.
#   powershell -ExecutionPolicy Bypass -File .\scripts\windows\03-vm-info-existing.ps1 -VmName "Ubuntu"
# Lalu DI DALAM VM jalankan manual:  free -m   dan   df -h /
param([Parameter(Mandatory=$true)][string]$VmName)
$vbm = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
Set-Location (Join-Path $PSScriptRoot "..\..")
New-Item -ItemType Directory -Force hasil | Out-Null
& {
  "===== SPESIFIKASI VM ====="
  & $vbm showvminfo $VmName --machinereadable | Select-String '^(memory|cpus|ostype|vram)='

  "`n===== MEMORI VM DARI SISI HOST WINDOWS ====="
  Get-Process | Where-Object { $_.Name -match "VBoxHeadless|VirtualBoxVM" } |
    Select-Object Name, @{n="WorkingSet_MB";e={[int]($_.WorkingSet64/1MB)}} | Format-Table -AutoSize

  "===== DISK VM ====="
  $disk = (& $vbm showvminfo $VmName --machinereadable | Select-String '\.(vdi|vmdk|vhd|qcow2)"' | Select-Object -First 1).ToString()
  $path = ($disk -split '=',2)[1].Trim('"')
  "File disk: $path"
  "Ukuran di host: {0:N0} MB" -f ((Get-Item $path).Length/1MB)
  & $vbm showmediuminfo disk "$path" | Select-String 'Capacity|Size on disk'
} | Tee-Object -FilePath hasil\vm-info.txt
