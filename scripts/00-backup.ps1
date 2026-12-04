# MacLook - Etapa 0: backup do estado atual (nao altera nada)
. "$PSScriptRoot\comum.ps1"
$bk = "$Global:MacLookRoot\backup"
Write-MacLog '===== ETAPA 0: BACKUP ====='
$os = Get-CimInstance Win32_OperatingSystem
$m = Get-MacManifest; $m.windows = "$($os.Caption) $($os.Version) build $($os.BuildNumber)"; Save-MacManifest $m
Write-MacLog "Sistema: $($m.windows)"

# 1) Exporta as chaves de registro pedidas
$chaves = [ordered]@{
  'desktop'      = 'HKCU\Control Panel\Desktop'
  'cursors'      = 'HKCU\Control Panel\Cursors'
  'themes'       = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes'
  'explorer-adv' = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
  'dwm'          = 'HKCU\Software\Microsoft\Windows\DWM'
  'personalize'  = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
  'stuckrects3'  = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
  'hide-desktop-icons' = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons'
  'colors'       = 'HKCU\Control Panel\Colors'
  'accent'       = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
  'visualfx'     = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
  'windowmetrics'= 'HKCU\Control Panel\Desktop\WindowMetrics'
}
foreach ($k in $chaves.Keys) {
    $arq = Join-Path $bk "$k.reg"
    if (Test-Path $arq) { Write-MacLog "Backup ja existe, mantido: $arq"; continue }
    $null = & reg.exe export $chaves[$k] $arq /y 2>&1
    if ($LASTEXITCODE -eq 0) { Write-MacLog "Exportado $($chaves[$k]) -> $arq" 'OK' }
    else { Write-MacLog "Chave nao existe ou falhou exportar: $($chaves[$k])" 'AVISO' }
}

# 2) Papel de parede atual
$wp = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
$wpStyle = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallpaperStyle
$wpTile  = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').TileWallpaper
$copiaWp = $null
if ($wp -and (Test-Path $wp)) {
    $copiaWp = Join-Path $bk ('wallpaper-original' + [IO.Path]::GetExtension($wp))
    Copy-Item $wp $copiaWp -Force
    Write-MacLog "Papel de parede copiado: $wp -> $copiaWp" 'OK'
} else {
    $tw = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\TranscodedWallpaper'
    if (Test-Path $tw) { $copiaWp = Join-Path $bk 'wallpaper-original.jpg'; Copy-Item $tw $copiaWp -Force; Write-MacLog "Papel de parede (TranscodedWallpaper) copiado -> $copiaWp" 'OK' }
    else { Write-MacLog 'Nenhum arquivo de papel de parede encontrado (fundo de cor solida ou Spotlight?)' 'AVISO' }
}
Set-MacOriginal 'wallpaper' ([ordered]@{ path = $wp; copia = $copiaWp; style = $wpStyle; tile = $wpTile })

# 3) Valores originais importantes (para restauracao direta)
$adv = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$per = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction SilentlyContinue
$cur = Get-ItemProperty 'HKCU:\Control Panel\Cursors'
$sr3 = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3' -ErrorAction SilentlyContinue).Settings
Set-MacOriginal 'cursorScheme' $cur.'(default)'
Set-MacOriginal 'taskbarAl' $adv.TaskbarAl
Set-MacOriginal 'hideIcons' $adv.HideIcons
Set-MacOriginal 'taskbarAutoHide' ($(if ($sr3) { [int]$sr3[8] } else { $null }))
Set-MacOriginal 'appsUseLightTheme' $per.AppsUseLightTheme
Set-MacOriginal 'systemUsesLightTheme' $per.SystemUsesLightTheme
Set-MacOriginal 'enableTransparency' $per.EnableTransparency
Write-MacLog "Originais: cursor='$($cur.'(default)')' TaskbarAl=$($adv.TaskbarAl) HideIcons=$($adv.HideIcons) AutoHide=$(if($sr3){$sr3[8]}) AppsLight=$($per.AppsUseLightTheme) SysLight=$($per.SystemUsesLightTheme) Transp=$($per.EnableTransparency)"

# 4) Lista de apps instalados e de inicializacao
winget list --accept-source-agreements 2>$null | Out-File (Join-Path $bk 'apps-instalados-winget.txt') -Encoding UTF8
Write-MacLog 'Lista winget salva em backup\apps-instalados-winget.txt' 'OK'
$ini = @()
$ini += Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location, User
$ini | Format-Table -AutoSize | Out-String -Width 400 | Out-File (Join-Path $bk 'apps-inicializacao.txt') -Encoding UTF8
foreach ($rk in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Run') {
  "`n== $rk" | Out-File (Join-Path $bk 'apps-inicializacao.txt') -Append -Encoding UTF8
  (Get-ItemProperty $rk -ErrorAction SilentlyContinue | Out-String) | Out-File (Join-Path $bk 'apps-inicializacao.txt') -Append -Encoding UTF8
}
"`n== Pasta Inicializar" | Out-File (Join-Path $bk 'apps-inicializacao.txt') -Append -Encoding UTF8
Get-ChildItem ([Environment]::GetFolderPath('Startup')) -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name | Out-File (Join-Path $bk 'apps-inicializacao.txt') -Append -Encoding UTF8
# Guarda a lista de Run do usuario para o restaurar comparar depois
$runAntes = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { $_.Name }
Set-MacOriginal 'runKeysAntes' @($runAntes)
$startupAntes = @(Get-ChildItem ([Environment]::GetFolderPath('Startup')) -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
Set-MacOriginal 'startupFolderAntes' $startupAntes
$appxAntes = @(Get-AppxPackage | ForEach-Object { $_.Name })
$appxAntes | Out-File (Join-Path $bk 'appx-antes.txt') -Encoding UTF8
Write-MacLog 'Lista de inicializacao salva em backup\apps-inicializacao.txt' 'OK'
Write-MacLog '===== BACKUP CONCLUIDO ====='
