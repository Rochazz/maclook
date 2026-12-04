# MacLook - parte que exige administrador (chamada pelo reaplicar.ps1 e na instalacao)
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== ADMIN (reaplicar) ====='

# 1) ExplorerBlurMica
$dst = "$Global:MacLookRoot\apps\ExplorerBlurMica"
$clsidOk = $false
if (Test-Path "$dst\ExplorerBlurMica.dll") {
    $clsidOk = [bool](Get-ChildItem 'Registry::HKEY_CLASSES_ROOT\CLSID' -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty "$($_.PSPath)\InprocServer32" -ErrorAction SilentlyContinue).'(default)' -like "*ExplorerBlurMica.dll" } | Select-Object -First 1)
}
if (-not $clsidOk) {
    New-Item -ItemType Directory -Force $dst | Out-Null
    Copy-Item "$Global:MacLookRoot\downloads\ExplorerBlurMica\Release\ExplorerBlurMica.dll" $dst -Force
    if (-not (Test-Path "$dst\config.ini")) { Copy-Item "$Global:MacLookRoot\config\explorerblurmica-config.ini" "$dst\config.ini" -Force -ErrorAction SilentlyContinue }
    $p = Start-Process regsvr32.exe -ArgumentList "/s `"$dst\ExplorerBlurMica.dll`"" -Wait -PassThru
    Write-MacLog "ExplorerBlurMica registrado (codigo $($p.ExitCode))" $(if ($p.ExitCode -eq 0) { 'OK' } else { 'ERRO' })
} else { Write-MacLog 'ExplorerBlurMica ja registrado' 'OK' }

# 2) Seelen UI: tarefa agendada "\Seelen\Seelen UI Service" (inicia o Seelen no logon)
$svc = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\slu-service.exe'
$pkg = Get-AppxPackage Seelen.SeelenUI
if ($pkg) {
    if (-not (Test-Path $svc)) { $svc = Join-Path $pkg.InstallLocation 'slu-service.exe' }
    $p = Start-Process $svc -ArgumentList 'install' -Wait -PassThru -WindowStyle Hidden
    $t = Get-ScheduledTask -TaskPath '\Seelen\' -TaskName 'Seelen UI Service' -ErrorAction SilentlyContinue
    if ($t) {
        Write-MacLog "Tarefa de inicializacao do Seelen criada/reparada: \Seelen\Seelen UI Service (gatilhos: $(@($t.Triggers).Count))" 'OK'
        Add-MacManifest -Lista scheduledTasks -Item ([ordered]@{ caminho = '\Seelen\'; nome = 'Seelen UI Service'; removerCom = 'slu-service.exe uninstall' }) -Chave nome
    } else { Write-MacLog "slu-service install terminou com codigo $($p.ExitCode), mas a tarefa nao foi encontrada" 'ERRO' }
}
Write-MacLog '===== ADMIN (reaplicar) CONCLUIDO ====='
