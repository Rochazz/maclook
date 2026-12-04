<#
  MacLook - Ativar visual Mac (reaplica tudo; reinstala o que faltar)
  Roda como usuario comum e pede admin so para a parte que precisa.
#>
. "$PSScriptRoot\comum.ps1"
$ErrorActionPreference = 'Continue'
Write-MacLog '===== REAPLICAR VISUAL MAC ====='
$m = Get-MacManifest

# 1) Reinstala os apps do winget que estiverem faltando
foreach ($w in @($m.wingetPackages)) {
    if (-not $w) { continue }
    $presente = (winget list --id $w.id --exact --accept-source-agreements 2>$null | Out-String) -match [regex]::Escape($w.id)
    if (-not $presente) {
        Write-MacLog "Instalando $($w.id) ..."
        winget install --id $w.id --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-Null
        Write-MacLog "$($w.id): codigo $LASTEXITCODE" $(if ($LASTEXITCODE -eq 0) { 'OK' } else { 'ERRO' })
    }
}
Get-Process WinDynamicDesktop, Flow.Launcher, MicaForEveryone.App -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 2

# 2) Fonte Inter (por usuario) e cursores
$freg = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
Add-Type -Namespace RA -Name F -MemberDefinition '[DllImport("gdi32.dll", CharSet=CharSet.Unicode)] public static extern int AddFontResource(string f);' -ErrorAction SilentlyContinue
foreach ($f in @($m.fonts)) {
    if (-not $f) { continue }
    if (-not (Test-Path $f.arquivo)) {
        $orig = Get-ChildItem "$Global:MacLookRoot\downloads\Inter\extras" -Recurse -Filter (Split-Path $f.arquivo -Leaf) | Select-Object -First 1
        if ($orig) { New-Item -ItemType Directory -Force (Split-Path $f.arquivo) | Out-Null; Copy-Item $orig.FullName $f.arquivo -Force }
    }
    New-ItemProperty -Path $freg -Name $f.nome -Value $f.arquivo -PropertyType String -Force | Out-Null
    [void][RA.F]::AddFontResource($f.arquivo)
}
Write-MacLog 'Fonte Inter conferida' 'OK'
if (-not (Test-Path "$Global:MacLookRoot\cursors\macOS\Pointer.cur")) {
    New-Item -ItemType Directory -Force "$Global:MacLookRoot\cursors\macOS" | Out-Null
    Copy-Item "$Global:MacLookRoot\downloads\AppleCursor\macOS-Regular-Windows\*" "$Global:MacLookRoot\cursors\macOS" -Force
}

# 3) Configuracoes dos apps (copias prontas em <pasta do MacLook>\config)
$cfg = "$Global:MacLookRoot\config"
# Papel de parede: flor do Windows 11 escura em alta resolucao (gerada a partir da imagem do proprio Windows)
& "$PSScriptRoot\07-papel-de-parede.ps1"
# Flow Launcher
$flowExe = Join-Path $env:LOCALAPPDATA 'FlowLauncher\Flow.Launcher.exe'
if (Test-Path $flowExe) {
    New-Item -ItemType Directory -Force "$env:APPDATA\FlowLauncher\Settings" | Out-Null
    Copy-Item "$cfg\flow\Settings.json" "$env:APPDATA\FlowLauncher\Settings\Settings.json" -Force
    Write-MacLog 'Flow Launcher configurado (Alt+Espaco, tema escuro translucido, Inter)' 'OK'
} else { Write-MacLog 'Flow Launcher nao encontrado' 'ERRO' }
# Mica For Everyone
$mfe = Get-AppxPackage MicaForEveryone.MicaForEveryone2
if ($mfe) {
    $k ="HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\$($mfe.PackageFamilyName)\MicaForEveryone2"
    if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
    New-ItemProperty $k -Name State -Value 2 -PropertyType DWord -Force | Out-Null
    Write-MacLog 'Mica For Everyone inicia com o Windows' 'OK'
}
# Mica seletivo, vidro no Terminal e menus rapidos (tambem inicia o Mica For Everyone)
& "$PSScriptRoot\05-transparencia.ps1"
# TranslucentTB
$ttb = Get-AppxPackage 28017CharlesMilette.TranslucentTB
if ($ttb) {
    $rs = Join-Path $env:LOCALAPPDATA "Packages\$($ttb.PackageFamilyName)\RoamingState"
    New-Item -ItemType Directory -Force $rs | Out-Null
    Copy-Item "$cfg\translucenttb\settings.json" "$rs\settings.json" -Force
    Write-MacLog 'TranslucentTB configurado (Acrylic)' 'OK'
}

# 4) Parte de administrador: ExplorerBlurMica + inicializacao do Seelen
Write-MacLog 'Pedindo permissao de administrador para ExplorerBlurMica e Seelen...'
try {
    $p = Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\admin-reaplicar.ps1`"" -Wait -PassThru -ErrorAction Stop
    Write-MacLog "Parte admin concluida (codigo $($p.ExitCode))" 'OK'
} catch { Write-MacLog 'Permissao de administrador negada: ExplorerBlurMica e a inicializacao automatica do Seelen ficaram como estavam' 'AVISO' }

# 5) Seelen UI (dock + barra superior) e visual do Windows
& "$PSScriptRoot\aplicar-visual.ps1"   # reinicia o Explorer primeiro
& "$PSScriptRoot\03-seelen.ps1"       # depois o Seelen, para ele reservar o espaco da barra de novo
& "$PSScriptRoot\08-sem-barra-windows.ps1"   # esconde a barra do Windows (fica so o dock)
if (-not $env:MACLOOK_SEM_ILHA) { & "$PSScriptRoot\09-dynamic-island.ps1" }      # reinstala a Dynamic Island se faltar e liga de novo
& "$PSScriptRoot\10-otimizar.ps1"            # otimizacao leve dos apps (as copias acima voltam com os valores antigos)

# 6) Inicia os apps
if (Test-Path $flowExe) { Start-Process $flowExe }
if ($ttb) { Start-Process "shell:AppsFolder\$($ttb.PackageFamilyName)!TranslucentTB" }

Set-Content -Path "$Global:MacLookRoot\estado.txt" -Value 'mac' -Encoding ASCII
Write-MacLog '===== VISUAL MAC ATIVADO ====='
Add-Type -AssemblyName PresentationFramework
[System.Windows.MessageBox]::Show("Visual Mac ativado.`n`nSpotlight: Alt + Espaco`nPara voltar: atalho `"Voltar ao Windows original`".", 'MacLook', 'OK', 'Information') | Out-Null
