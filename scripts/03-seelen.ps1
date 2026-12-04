# MacLook - configura o Seelen UI (dock + barra superior). Reutilizado pelo reaplicar.ps1
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== SEELEN UI ====='
$data = Join-Path $env:APPDATA 'com.seelen.seelen-ui'
$pkg  = Get-AppxPackage Seelen.SeelenUI
if (-not $pkg) { Write-MacLog 'Seelen UI nao esta instalado' 'ERRO'; exit 1 }

# Para o Seelen antes de editar os arquivos (ele regrava o estado ao sair)
Get-Process seelen-ui -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 2

# 1) Tema MacLook Glass
$temaSrc = "$Global:MacLookRoot\config\seelen\maclook-glass"
$temaDst = Join-Path $data 'themes\maclook-glass'
New-Item -ItemType Directory -Force $temaDst | Out-Null
Copy-Item "$temaSrc\*" $temaDst -Recurse -Force
Write-MacLog "Tema MacLook Glass copiado para $temaDst" 'OK'

# 2) settings.json (mescla com o existente)
$setPath = Join-Path $data 'settings.json'
if (Test-Path $setPath) {
    if (-not (Test-Path "$Global:MacLookRoot\backup\seelen-settings-antes.json")) { Copy-Item $setPath "$Global:MacLookRoot\backup\seelen-settings-antes.json" }
    $s = Get-Content $setPath -Raw -Encoding UTF8 | ConvertFrom-Json
} else { $s = [pscustomobject]@{} }
function Set-Prop($obj, $nome, $valor) { if ($obj.PSObject.Properties.Name -contains $nome) { $obj.$nome = $valor } else { $obj | Add-Member -NotePropertyName $nome -NotePropertyValue $valor } }
Set-Prop $s 'dateFormat' 'ddd D MMM  HH:mm'   # relogio 24h
Set-Prop $s 'activeThemes' @('@default/theme', '@maclook/glass')
if (-not ($s.PSObject.Properties.Name -contains 'byWidget')) { Set-Prop $s 'byWidget' ([pscustomobject]@{}) }
$bw = $s.byWidget
$weg = [ordered]@{ enabled = $true; mode = 'MinContent'; hideMode = 'OnOverlap'; position = 'Bottom'; showInstanceCounter = $false; showWindowTitle = $false
                   temporalItemsVisibility = 'All'; pinnedItemsVisibility = 'Always'; size = 44; margin = 8; padding = 6; spaceBetweenItems = 6
                   delayToShow = 100; delayToHide = 600; revealOnAttention = 'UntilActivated'; showEndTask = $false; splitWindows = $false; middleClickAction = 'OpenNewInstance' }
$tb  = [ordered]@{ enabled = $true; itemSize = 15; padding = 4; margin = 0; position = 'Top'; hideMode = 'Never'; delayToShow = 100; delayToHide = 800 }
Set-Prop $bw '@seelen/weg' ([pscustomobject]$weg)
Set-Prop $bw '@seelen/fancy-toolbar' ([pscustomobject]$tb)
Set-Prop $bw '@seelen/apps-menu' ([pscustomobject]@{ enabled = $false })   # Iniciar normal do Windows (tecla Win e botao do dock)
Set-Prop $bw '@seelen/wallpaper-manager' ([pscustomobject]@{ enabled = $false })   # papel de parede fica com o WinDynamicDesktop
Set-Prop $bw '@seelen/window-manager' ([pscustomobject]@{ enabled = $false })      # sem tiling (macOS nao usa)
[IO.File]::WriteAllText($setPath, ($s | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))   # sem BOM: o Seelen (serde) nao aceita BOM
Write-MacLog 'Seelen settings.json: dock inferior centralizado (44px, vidro, ampliacao via tema), barra superior, wallpaper-manager e window-manager desligados' 'OK'

# 3) Itens fixos do dock: Explorador, Chrome, Configuracoes, Terminal
$term = Get-AppxPackage Microsoft.WindowsTerminal | Select-Object -First 1
$termExe = if ($term) { Join-Path $term.InstallLocation 'WindowsTerminal.exe' } else { Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\wt.exe' }
$chrome = @((Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'), (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'), (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')) | Where-Object { Test-Path $_ } | Select-Object -First 1
$navegador = if ($chrome) { @{ nome = 'Google Chrome'; umid = 'Chrome'; path = $chrome } } else { @{ nome = 'Microsoft Edge'; umid = 'MSEdge'; path = (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe') } }
function Item($nome, $umid, $path) {
@"
- type: AppOrFile
  id: $([guid]::NewGuid())
  displayName: $nome
  umid: $umid
  path: $path
  pinned: true
  preventPinning: false
  relaunch: null
"@
}
$wegState = @"
isReorderDisabled: false
left:
- type: Plugin
  id: $([guid]::NewGuid())
  plugin: '@default/weg-start-menu'
center:
$(Item 'File Explorer' 'Microsoft.Windows.Explorer' "$env:WINDIR\explorer.exe")
$(Item $navegador.nome $navegador.umid $navegador.path)
$(Item 'Configuracoes' 'windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel' "$env:WINDIR\ImmersiveControlPanel\SystemSettings.exe")
$(Item 'Terminal' 'Microsoft.WindowsTerminal_8wekyb3d8bbwe!App' $termExe)
right:
- type: Media
  id: $([guid]::NewGuid())
- type: Plugin
  id: $([guid]::NewGuid())
  plugin: '@default/weg-trash-bin'
"@
$wegFile = Join-Path $data 'data\seelen-weg\state.yml'
New-Item -ItemType Directory -Force (Split-Path $wegFile) | Out-Null
if ((Test-Path $wegFile) -and -not (Test-Path "$Global:MacLookRoot\backup\seelen-weg-state-antes.yml")) { Copy-Item $wegFile "$Global:MacLookRoot\backup\seelen-weg-state-antes.yml" }
[IO.File]::WriteAllText($wegFile, $wegState, (New-Object Text.UTF8Encoding $false))
Write-MacLog "Dock: fixados Explorador, $($navegador.nome), Configuracoes e Terminal; lixeira a direita" 'OK'

# 4) Barra superior minimalista: nome do app a esquerda; Wi-Fi, volume, bateria e relogio a direita
$tbFile = Join-Path $data 'data\seelen-fancy-toolbar\state.yml'
New-Item -ItemType Directory -Force (Split-Path $tbFile) | Out-Null
if ((Test-Path $tbFile) -and -not (Test-Path "$Global:MacLookRoot\backup\seelen-toolbar-state-antes.yml")) { Copy-Item $tbFile "$Global:MacLookRoot\backup\seelen-toolbar-state-antes.yml" }
Copy-Item "$Global:MacLookRoot\config\seelen\toolbar-state.yml" $tbFile -Force
Write-MacLog 'Barra superior: layout minimalista (nome do app | Wi-Fi, volume, bateria, relogio)' 'OK'

Add-MacManifest -Lista files -Item ([ordered]@{ tipo = 'pasta-config'; caminho = $data; descricao = 'Dados do Seelen UI (apagados no restaurar)' }) -Chave caminho

# 5) Inicia o Seelen de novo
Start-Process "shell:AppsFolder\$($pkg.PackageFamilyName)!App"
Write-MacLog 'Seelen UI reiniciado' 'OK'
