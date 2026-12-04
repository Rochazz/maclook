# MacLook - otimizacao leve dos apps do MacLook (so configuracoes internas deles; nada do Windows).
#   Antes de mudar, guarda o arquivo original em <pasta do MacLook>\backup\otimizacao (so na primeira vez) e registra no
#   manifest (lista "otimizacoes"). Desfazer so isto: desfazer-otimizacao.ps1. O restaurar.ps1 desinstala esses
#   apps e apaga as pastas de configuracao, entao tambem desfaz tudo. Reutilizado pelo reaplicar.ps1.
#   Nada aqui muda o visual: so intervalos, sincronizacao, atualizacao automatica e efeitos que nao aparecem.
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== OTIMIZACAO DOS APPS DO MACLOOK ====='
$bk = "$Global:MacLookRoot\backup\otimizacao"
New-Item -ItemType Directory -Force $bk | Out-Null
$utf8 = New-Object Text.UTF8Encoding $false

function Add-Otimizacao([string]$App, [string]$Arquivo, [string]$Backup, [string[]]$Mudancas) {
    $m = Get-MacManifest
    if (-not ($m.PSObject.Properties.Name -contains 'otimizacoes')) { $m | Add-Member -NotePropertyName otimizacoes -NotePropertyValue @() }
    $lista = @($m.otimizacoes | Where-Object { $_ -and $_.arquivo -ne $Arquivo })
    $m.otimizacoes = @($lista + [pscustomobject][ordered]@{ app = $App; arquivo = $Arquivo; backup = $Backup; mudancas = $Mudancas; data = (Get-Date).ToString('s') })
    Save-MacManifest $m
}

# Aplica trocas (regex -> texto) num arquivo de configuracao; guarda o original antes. Devolve as mudancas feitas.
function Edit-Config([string]$App, [string]$Arquivo, [object[]]$Trocas) {
    if (-not (Test-Path $Arquivo)) { Write-MacLog "$App : configuracao nao encontrada ($Arquivo)" 'AVISO'; return @() }
    $backup = Join-Path $bk ("{0}-{1}" -f ($App -replace '\W', ''), (Split-Path $Arquivo -Leaf))
    if (-not (Test-Path $backup)) { Copy-Item $Arquivo $backup -Force }
    $txt = [IO.File]::ReadAllText($Arquivo)
    $feitas = @()
    foreach ($t in $Trocas) {
        $novo = [regex]::Replace($txt, $t.de, $t.para, 'Singleline')
        if ($novo -ne $txt) { $txt = $novo; $feitas += $t.nome }
    }
    if ($feitas.Count) { [IO.File]::WriteAllText($Arquivo, $txt, $utf8) }
    Add-Otimizacao $App $Arquivo $backup $feitas
    Write-MacLog "$App : $(if ($feitas.Count) { $feitas -join '; ' } else { 'ja otimizado' })" 'OK'
    return $feitas
}

# 1) Seelen UI: intervalo de leitura do sistema 3 s -> 10 s (a barra so mostra Wi-Fi, volume, bateria e relogio,
#    que chegam por eventos) e sincronizacao de backup na nuvem desligada. O Seelen relê o arquivo sozinho.
Edit-Config 'Seelen UI' (Join-Path $env:APPDATA 'com.seelen.seelen-ui\settings.json') @(
    @{ nome = 'pollingInterval 3 -> 10 s'; de = '"pollingInterval":\s*[0-9]\b'; para = '"pollingInterval": 10' },
    @{ nome = 'backupSyncEnabled -> false'; de = '"backupSyncEnabled":\s*true'; para = '"backupSyncEnabled": false' }
) | Out-Null

# 2) TranslucentTB: a barra do Windows fica escondida de vez, entao os estados "janela maximizada" e
#    "visao de tarefas" nunca aparecem; desligados, o app deixa de acompanhar essas janelas. Ele relê o arquivo sozinho.
$ttb = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -Filter '*TranslucentTB*' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($ttb) {
    Edit-Config 'TranslucentTB' (Join-Path $ttb.FullName 'RoamingState\settings.json') @(
        @{ nome = 'maximized_window_appearance desligado'; de = '("maximized_window_appearance"\s*:\s*\{\s*"enabled"\s*:\s*)true'; para = '${1}false' },
        @{ nome = 'task_view_opened_appearance desligado'; de = '("task_view_opened_appearance"\s*:\s*\{\s*"enabled"\s*:\s*)true'; para = '${1}false' }
    ) | Out-Null
}

# 3) Flow Launcher: sem atualizacao automatica de plugins (a do app ja estava desligada) e sem os plugins
#    que nao tem uso aqui (Favoritos do navegador vigia os arquivos do Chrome; Indicador de plugins; Matar processos).
#    O Flow grava as configuracoes ao sair: fecha antes de editar e abre de novo depois.
$flowCfg = Join-Path $env:APPDATA 'FlowLauncher\Settings\Settings.json'
$flowRodando = Get-Process Flow.Launcher -ErrorAction SilentlyContinue
$flowExe = if ($flowRodando) { $flowRodando[0].Path } else { $null }
if ($flowRodando) { $flowRodando | Stop-Process -Force; Start-Sleep 1 }
$plug = @{ 'Browser Bookmarks' = '0ECADE17459B49F587BF81DC3A125110'; 'Plugin Indicator' = '6A122269676E40EB86EB543B945932B9'; 'Process Killer' = 'b64d0a79-329a-48b0-b53f-d658318a1bf6' }
$trocas = @(@{ nome = 'AutoUpdatePlugins -> false'; de = '"AutoUpdatePlugins":\s*true'; para = '"AutoUpdatePlugins": false' })
foreach ($n in $plug.Keys) { $trocas += @{ nome = "plugin $n desligado"; de = '("' + [regex]::Escape($plug[$n]) + '"\s*:\s*\{[^{}]*?"Disabled"\s*:\s*)false'; para = '${1}true' } }
Edit-Config 'Flow Launcher' $flowCfg $trocas | Out-Null
if ($flowRodando -and $flowExe) { Start-Process $flowExe }

# Mantidos de proposito (registrados no log de otimizacao):
#  - Mica For Everyone: a regra do Explorador repete o efeito do ExplorerBlurMica, mas tirar mudaria a barra de titulo.
#  - Seelen: animacoes, aceleracao de hardware e o modo de desempenho padrao (mudariam o visual do dock).
Write-MacLog "Otimizacao concluida (backups em $bk)" 'OK'
