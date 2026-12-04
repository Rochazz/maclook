# MacLook - transparencia so onde fica bonita (reutilizado pelo reaplicar.ps1)
#  - Mica For Everyone: cantos arredondados em tudo; vidro Acrylic so em apps do sistema que aceitam bem
#  - Windows Terminal: fundo de vidro (backup do settings.json original em <pasta do MacLook>\backup)
#  - Menus abrem mais rapido (MenuShowDelay 400 -> 120)
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== TRANSPARENCIA SELETIVA ====='
$enc = New-Object Text.UTF8Encoding $false

# 1) Mica For Everyone
$mfe = Get-AppxPackage MicaForEveryone.MicaForEveryone2
if ($mfe) {
    Get-Process MicaForEveryone* -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 1
    $ls = Join-Path $env:LOCALAPPDATA "Packages\$($mfe.PackageFamilyName)\LocalState"
    New-Item -ItemType Directory -Force $ls | Out-Null
    Copy-Item "$Global:MacLookRoot\config\mica\settings.json" "$ls\settings.json" -Force
    Write-MacLog 'Mica For Everyone: Acrylic so em Explorador, Bloco de Notas, Gerenciador de Tarefas, Editor do Registro, MMC e Configuracoes; resto so com cantos arredondados' 'OK'
    Add-MacDecisao 'Mica For Everyone deixou de aplicar Acrylic em todos os apps: so nos apps do sistema onde o vidro fica legivel'
    Start-Process "shell:AppsFolder\$($mfe.PackageFamilyName)!App"
}

# 2) Windows Terminal com vidro
$wt = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
if (Test-Path $wt) {
    $bk = "$Global:MacLookRoot\backup\terminal-settings-antes.json"
    $txt = [IO.File]::ReadAllText($wt)
    if ($txt -notmatch '"useAcrylic"') {
        if (-not (Test-Path $bk)) { Copy-Item $wt $bk }
        $novo = ([regex]'"defaults"\s*:\s*\{').Replace($txt, '"defaults": { "opacity": 78, "useAcrylic": true,', 1)
        $novo = $novo -replace '"opacity": 78, "useAcrylic": true,\s*\}', '"opacity": 78, "useAcrylic": true }'
        if ($novo -ne $txt) {
            [IO.File]::WriteAllText($wt, $novo, $enc)
            Write-MacLog 'Windows Terminal: fundo de vidro (opacity 78, acrylic)' 'OK'
        } else { Write-MacLog 'Windows Terminal: bloco "defaults" nao encontrado; mantido como estava' 'AVISO' }
    } else { Write-MacLog 'Windows Terminal: vidro ja configurado' 'OK' }
    Add-MacManifest -Lista files -Item ([ordered]@{ tipo = 'arquivo-substituido'; caminho = $wt; backup = $bk; descricao = 'Configuracao do Windows Terminal (volta do backup no restaurar)' }) -Chave caminho
}

# 3) Menus mais rapidos
Set-MacReg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '120' 'String'
Write-MacLog 'Menus abrem mais rapido (MenuShowDelay 120)' 'OK'
