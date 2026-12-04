# MacLook - mede CPU, RAM e GPU de cada processo do MacLook por um periodo (padrao 120 s).
#   Uso: medir-consumo.ps1 -Rotulo antes -Segundos 120   (grava <pasta do MacLook>\logs\medicao-<rotulo>.json)
#   So le contadores; nao muda nada no sistema.
param([string]$Rotulo = 'agora', [int]$Segundos = 120, [int]$Intervalo = 5)
$Global:MacLookRoot = Split-Path -Parent $PSScriptRoot

$apps = [ordered]@{
    'Dynamic Island'      = { $_.Name -eq 'Dynamic Island' }
    'IslandHelper'        = { $_.Name -eq 'IslandHelper' }
    'Seelen UI'           = { $_.Name -like 'seelen*' -or $_.Name -like 'slu-*' }
    'Flow Launcher'       = { $_.Name -like 'Flow.Launcher*' }
    'TranslucentTB'       = { $_.Name -eq 'TranslucentTB' }
    'Mica For Everyone'   = { $_.Name -like 'MicaForEveryone*' }
    'WinDynamicDesktop'   = { $_.Name -eq 'WinDynamicDesktop' }
    'Lively'              = { $_.Name -like 'Lively*' }
    'Rainmeter'           = { $_.Name -eq 'Rainmeter' }
    'Windhawk'            = { $_.Name -like 'windhawk*' }
    'Esconder barra'      = { $script:barraPids -contains $_.Id }
}

function Get-BarraPids {
    $ps = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='MacLookSemBarra.exe'" | Where-Object { $_.Name -eq 'MacLookSemBarra.exe' -or $_.CommandLine -like '*esconder-barra.ps1*' })
    $ids = @($ps.ProcessId)
    # conhost --headless que hospeda o PowerShell
    $ids += @(Get-CimInstance Win32_Process -Filter "Name='conhost.exe'" | Where-Object { $_.CommandLine -like '*esconder-barra.ps1*' } | ForEach-Object { $_.ProcessId })
    return $ids
}
$script:barraPids = Get-BarraPids

function Get-Grupos {
    $todos = Get-Process -ErrorAction SilentlyContinue
    $r = [ordered]@{}
    foreach ($k in $apps.Keys) { $r[$k] = @($todos | Where-Object $apps[$k]) }
    return $r
}

$cpu0 = @{}; $ram = @{}; $gpu = @{}; $n = 0
$g0 = Get-Grupos
foreach ($k in $g0.Keys) { $cpu0[$k] = ($g0[$k] | Measure-Object -Property CPU -Sum).Sum; $ram[$k] = 0.0; $gpu[$k] = 0.0 }
$t0 = Get-Date
$fim = $t0.AddSeconds($Segundos)
while ((Get-Date) -lt $fim) {
    $g = Get-Grupos
    $gc = $null
    try { $gc = (Get-Counter '\GPU Engine(*)\Utilization Percentage' -ErrorAction Stop).CounterSamples } catch { }
    foreach ($k in $g.Keys) {
        $ram[$k] += (($g[$k] | Measure-Object -Property PrivateMemorySize64 -Sum).Sum / 1MB)
        if ($gc -and $g[$k].Count) {
            $ids = $g[$k].Id
            $s = 0.0
            foreach ($c in $gc) { if ($c.InstanceName -match '^pid_(\d+)_' -and $ids -contains [int]$Matches[1]) { $s += $c.CookedValue } }
            $gpu[$k] += $s
        }
    }
    $n++
    Start-Sleep -Seconds $Intervalo
}
$dur = ((Get-Date) - $t0).TotalSeconds
$g1 = Get-Grupos
$nucleos = [Environment]::ProcessorCount
$res = foreach ($k in $g1.Keys) {
    $c1 = ($g1[$k] | Measure-Object -Property CPU -Sum).Sum
    $c0v = $cpu0[$k]
    $cpu = if ($g1[$k].Count -and $c0v -ne $null -and $c1 -ne $null) { [Math]::Max(0, ($c1 - $c0v)) / $dur * 100 } else { 0 }
    [pscustomobject]@{
        app        = $k
        processos  = $g1[$k].Count
        cpuNucleo  = [Math]::Round($cpu, 2)          # % de um nucleo
        cpuTotal   = [Math]::Round($cpu / $nucleos, 3) # % do processador inteiro
        ramMB      = [Math]::Round($ram[$k] / [Math]::Max(1, $n), 1)
        gpu        = [Math]::Round($gpu[$k] / [Math]::Max(1, $n), 2)
    }
}
$saida = "$Global:MacLookRoot\logs\medicao-$Rotulo.json"
[ordered]@{ rotulo = $Rotulo; inicio = $t0.ToString('s'); segundos = [Math]::Round($dur); amostras = $n; nucleos = $nucleos; apps = @($res) } | ConvertTo-Json -Depth 5 | Set-Content $saida -Encoding UTF8
$res | Format-Table -AutoSize | Out-String -Width 200

