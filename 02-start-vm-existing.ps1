# Ukur waktu start VM Ubuntu yang SUDAH ADA (VirtualBox) dari Windows.
# Contoh:
#   powershell -ExecutionPolicy Bypass -File .\scripts\windows\02-start-vm-existing.ps1 -VmName "Ubuntu" -N 5
# Syarat: service api sudah aktif otomatis saat boot (setup-vm-manual.sh), dan port forwarding
#   VirtualBox NAT: host 8081 -> guest 8080 sudah dibuat. Nama VM: VBoxManage list vms
param(
  [Parameter(Mandatory=$true)][string]$VmName,
  [int]$N = 5,
  [string]$Url = "http://127.0.0.1:8081/health",
  [string]$SshUser = "",            # opsional, untuk ukur restart service saja
  [int]$SshPort = 2222              # port forward SSH (host) -> guest 22
)
$vbm = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
Set-Location (Join-Path $PSScriptRoot "..\..")
New-Item -ItemType Directory -Force hasil | Out-Null

function Wait-Health { while ($true) { $c = & curl.exe -s -o NUL -w "%{http_code}" --max-time 1 $Url 2>$null; if ($c -eq "200") { return }; Start-Sleep -Milliseconds 100 } }
function Get-State { ((& $vbm showvminfo $VmName --machinereadable) -join "`n") }
function Wait-Off {
  $t = [Diagnostics.Stopwatch]::StartNew(); $forced = $false
  while ((Get-State) -notmatch 'VMState="poweroff"') {
    if (-not $forced -and $t.Elapsed.TotalSeconds -gt 60) {
      Write-Host "  VM tidak mati dengan halus dalam 60 detik, dimatikan paksa..."
      & $vbm controlvm $VmName poweroff | Out-Null; $forced = $true
    }
    Start-Sleep -Milliseconds 500
  }
}

$boot = @()
for ($i = 1; $i -le $N; $i++) {
  Write-Host "Putaran $i dari $N"
  if ((Get-State) -match 'VMState="running"') {
    Write-Host "  mematikan VM..."
    & $vbm controlvm $VmName acpipowerbutton | Out-Null; Wait-Off
  }
  Write-Host "  menyalakan VM, menunggu /health..."
  $sw = [Diagnostics.Stopwatch]::StartNew()
  & $vbm startvm $VmName --type headless | Out-Null
  Wait-Health; $sw.Stop()
  $boot += [pscustomobject]@{ run = $i; ms_boot_penuh = [int]$sw.ElapsedMilliseconds }
  Write-Host "boot penuh #$i : $($sw.ElapsedMilliseconds) ms"
  Start-Sleep -Seconds 5
}
$boot | Export-Csv hasil\start-vm.csv -NoTypeInformation
"Rata-rata boot penuh: {0:N0} ms" -f ($boot | Measure-Object ms_boot_penuh -Average).Average

if ($SshUser) {
  $svc = @()
  for ($i = 1; $i -le $N; $i++) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    ssh -t -p $SshPort "$SshUser@127.0.0.1" "sudo systemctl restart api" | Out-Null
    Wait-Health; $sw.Stop()
    $svc += [pscustomobject]@{ run = $i; ms_restart_service = [int]$sw.ElapsedMilliseconds }
    Write-Host "restart service #$i : $($sw.ElapsedMilliseconds) ms"
  }
  $svc | Export-Csv hasil\start-vm-service.csv -NoTypeInformation
  "Rata-rata restart service: {0:N0} ms" -f ($svc | Measure-Object ms_restart_service -Average).Average
}
