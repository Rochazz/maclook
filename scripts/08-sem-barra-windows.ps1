# MacLook - esconde a barra de tarefas do Windows (fica so o dock do Seelen). Reutilizado pelo reaplicar.ps1.
#   Reversivel: o restaurar.ps1 encerra o processo, remove a chave Run e reinicia o Explorer (a barra volta).
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== SEM BARRA DO WINDOWS ====='
$run  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$nome = 'MacLookSemBarra'
$psArgs = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSScriptRoot\esconder-barra.ps1`""
# Preferencia (04/12/2026): o IslandHelper.exe da Dynamic Island no modo --sem-barra (por eventos, ~20 MB).
# Reserva: o script em PowerShell (verifica a cada 400 ms, ~60 MB), se a ilha nao estiver instalada ou o
# Windows bloquear o exe.
$helper = Join-Path $env:LOCALAPPDATA 'Programs\dynamic-island\resources\helper\IslandHelper.exe'
$usaHelper = $false
if (Test-Path $helper) {
    $ja = Get-CimInstance Win32_Process -Filter "Name='IslandHelper.exe'" | Where-Object { $_.CommandLine -like '*--sem-barra*' }
    if ($ja) { $usaHelper = $true }
    else {
        # os dois usam o mesmo mutex: o script antigo sai antes (se o exe falhar, ele volta logo abaixo)
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*esconder-barra.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 300
        try {
            $p = Start-Process $helper -ArgumentList '--sem-barra' -PassThru -ErrorAction Stop
            Start-Sleep -Milliseconds 1500
            $usaHelper = -not $p.HasExited
        } catch { Write-MacLog "IslandHelper --sem-barra bloqueado ($($_.Exception.Message)); usando o script em PowerShell" 'AVISO' }
    }
}
if ($usaHelper) {
    $cmd = "`"$helper`" --sem-barra"
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*esconder-barra.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
} else {
    $cmd = "conhost.exe $psArgs"
}

# A barra continua em ocultar automaticamente (assim nao reserva espaco na tela)
$sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
$b = (Get-ItemProperty $sr).Settings
if ($b[8] -ne 3) { $b[8] = 3; Set-ItemProperty $sr -Name Settings -Value $b; Write-MacLog 'Barra do Windows em ocultar automaticamente' }

New-ItemProperty $run -Name $nome -Value $cmd -PropertyType String -Force | Out-Null
Add-MacManifest -Lista startup -Item ([ordered]@{ tipo = 'RunKey'; nome = $nome; caminho = $run }) -Chave nome

if (-not $usaHelper) {
    $rodando = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*esconder-barra.ps1*' }
    if (-not $rodando) { Start-Process conhost.exe -ArgumentList $psArgs -WindowStyle Hidden }
}
Write-MacLog "Barra do Windows escondida por: $(if ($usaHelper) { 'IslandHelper --sem-barra (eventos)' } else { 'esconder-barra.ps1 (reserva)' })" 'OK'
$dec = 'Barra de tarefas do Windows escondida de vez. Fica so o dock do Seelen; bandeja de icones volta para a barra de cima.'
if (@((Get-MacManifest).decisoes) -notcontains $dec) { Add-MacDecisao $dec }
