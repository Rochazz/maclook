# MacLook - desfaz so a otimizacao dos apps (10-otimizar.ps1): devolve os arquivos de configuracao guardados em
#   <pasta do MacLook>\backup\otimizacao. Nao mexe no resto do visual. Simulacao: desfazer-otimizacao.ps1 -WhatIf
[CmdletBinding(SupportsShouldProcess = $true)]
param()
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== DESFAZER OTIMIZACAO ====='
$m = Get-MacManifest
$itens = @($m.otimizacoes | Where-Object { $_ -and $_.backup -and (Test-Path $_.backup) })
if (-not $itens.Count) { Write-MacLog 'Nada para desfazer' 'INFO'; return }
$flow = Get-Process Flow.Launcher -ErrorAction SilentlyContinue
$flowExe = if ($flow) { $flow[0].Path } else { $null }
foreach ($o in $itens) {
    if ($PSCmdlet.ShouldProcess($o.arquivo, "Devolver configuracao original de $($o.app)")) {
        if ($o.app -eq 'Flow Launcher' -and $flow) { $flow | Stop-Process -Force; Start-Sleep 1 }
        Copy-Item $o.backup $o.arquivo -Force
        Write-MacLog "$($o.app): configuracao original devolvida" 'OK'
    }
}
if ($flowExe -and -not $WhatIfPreference) { Start-Process $flowExe }
if (-not $WhatIfPreference) { $m.otimizacoes = @(); Save-MacManifest $m }
