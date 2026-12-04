# MacLook - papel de parede: flor do Windows 11 escura em alta resolucao (imagem parada, sem Lively).
#   Reutilizado pelo reaplicar.ps1. Versao anterior (metal liquido animado no Lively) trocada em 03/12/2026;
#   a imagem fica na pasta wallpaper do MacLook.
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== PAPEL DE PAREDE (flor do Windows escura) ====='
$w = "$Global:MacLookRoot\wallpaper"
$img = "$w\windows-escuro-4k.jpg"

# 1) Gera a imagem se faltar
if (-not (Test-Path $img)) { & "$PSScriptRoot\06-bloom-escuro.ps1" -Destino $img }

# 2) Windows nao recomprime o JPG do papel de parede (padrao: qualidade 85)
Set-MacReg 'HKCU:\Control Panel\Desktop' 'JPEGImportQuality' 100 'DWord'

# 3) Lively (so se o MacLook mexeu nele antes; ha backup da configuracao): fecha, nao inicia com o Windows e volta a configuracao original dele
$pkg = Get-AppxPackage 12030rocksdanister.LivelyWallpaper
if ($pkg -and (Test-Path "$Global:MacLookRoot\backup\lively-Settings.json")) {
    Get-Process Lively, Lively.UI.WinUI -ErrorAction SilentlyContinue | Stop-Process -Force
    $pfn = $pkg.PackageFamilyName
    $k = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\$pfn\AppStartup"
    if (Test-Path $k) { Set-ItemProperty $k -Name State -Value 1 }
    $lc = Join-Path $env:LOCALAPPDATA "Packages\$pfn\LocalCache\Local\Lively Wallpaper"
    foreach ($n in 'Settings.json', 'WallpaperLayout.json') {
        $bk = "$Global:MacLookRoot\backup\lively-$n"
        if (Test-Path $bk) { Copy-Item $bk "$lc\$n" -Force }
    }
    Write-MacLog 'Lively fechado, sem inicializacao automatica, configuracao original de volta' 'OK'
}
# WinDynamicDesktop continua desligado (trocaria a imagem), so se foi instalado pelo MacLook
if (@((Get-MacManifest).wingetPackages | Where-Object { $_ -and $_.id -eq 't1m0thyj.WinDynamicDesktop' }).Count) {
    Get-Process WinDynamicDesktop -ErrorAction SilentlyContinue | Stop-Process -Force
    Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name WinDynamicDesktop -ErrorAction SilentlyContinue
}

# 4) Aplica (preencher a tela em cada monitor)
if (-not (Test-Path $img)) { Write-MacLog "Papel de parede nao gerado; mantido o atual" 'AVISO'; return }
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '10'
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0'
Add-Type -Namespace MW -Name S -MemberDefinition '[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);' -ErrorAction SilentlyContinue
[void][MW.S]::SystemParametersInfo(0x14, 0, $img, 3)
Write-MacLog "Papel de parede: $img" 'OK'
