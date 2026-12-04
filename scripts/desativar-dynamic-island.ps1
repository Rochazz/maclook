# MacLook - Desativar Dynamic Island: fecha o app e desliga a inicializacao automatica. NAO desinstala e NAO apaga notas.
#   Para ligar de novo: atalho "Dynamic Island" no Menu Iniciar (e, se quiser, "Iniciar com o Windows" nas configuracoes da ilha).
#   O processo que esconde a barra do Windows (IslandHelper.exe --sem-barra) continua: ele e do MacLook, nao da ilha.
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== DESATIVAR DYNAMIC ISLAND ====='
$exe = Join-Path $env:LOCALAPPDATA 'Programs\dynamic-island\Dynamic Island.exe'
# fecha com calma (a ilha grava notas e configuracoes pendentes) e so depois forca
if ((Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue) -and (Test-Path $exe)) { try { Start-Process $exe -ArgumentList '--quit' -ErrorAction Stop } catch { } }
for ($i = 0; $i -lt 30 -and (Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue | Stop-Process -Force
Get-CimInstance Win32_Process -Filter "Name='IslandHelper.exe'" | Where-Object { $_.CommandLine -notlike '*--sem-barra*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name DynamicIsland -ErrorAction SilentlyContinue
# o app religaria a inicializacao ao abrir se a configuracao continuasse "ligada"
$cfg = Join-Path $env:APPDATA 'DynamicIsland\config.json'
if (Test-Path $cfg) {
    try {
        $j = Get-Content $cfg -Raw -Encoding UTF8 | ConvertFrom-Json
        $j.autostart = $false
        [IO.File]::WriteAllText($cfg, ($j | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false))
    } catch { Write-MacLog "Nao consegui ajustar $cfg : $($_.Exception.Message)" 'AVISO' }
}
Write-MacLog 'Dynamic Island fechada e fora da inicializacao (continua instalada; notas mantidas)' 'OK'
