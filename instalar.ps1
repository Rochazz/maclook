<#
  MacLook - instalador
  Uso:  instalar.ps1                    -> instala em %USERPROFILE%\MacLook
        instalar.ps1 -Destino D:\Mac    -> instala em outra pasta
        instalar.ps1 -WhatIf            -> so simula: confere requisitos e downloads e lista o que seria feito
        instalar.ps1 -SemDynamicIsland  -> instala o visual sem a Dynamic Island

  Ordem: copia os arquivos -> backup do estado atual -> baixa os apps de terceiros (fontes oficiais, com SHA256)
         -> ponto de restauracao "Antes do MacLook" (admin) -> instala os apps pelo winget -> fonte Inter
         -> atalhos "Voltar ao Windows original" e "Ativar visual Mac" -> aplica o visual (reaplicar.ps1).
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Destino = (Join-Path $env:USERPROFILE 'MacLook'),
    [switch]$SemDynamicIsland
)
$ErrorActionPreference = 'Continue'
$simular = [bool]$WhatIfPreference
$origem = $PSScriptRoot

# Apps de terceiros: nunca vem no pacote, sao baixados das fontes oficiais
$winget = @('Seelen.SeelenUI', 'Flow-Launcher.Flow-Launcher', 'MicaForEveryone.MicaForEveryone', 'CharlesMilette.TranslucentTB')
$github = @(
    [ordered]@{ nome = 'ExplorerBlurMica'; versao = '2.1.0'; fonte = 'https://github.com/Maplespe/ExplorerBlurMica'
                url = 'https://github.com/Maplespe/ExplorerBlurMica/releases/download/2.1.0/Release_x64.zip'
                sha256 = '71F678C2356A11A18F9B1E3935D64E035C4F3DB71ECF76FF3D27878694F358D5'; pasta = 'ExplorerBlurMica' },
    [ordered]@{ nome = 'apple_cursor'; versao = 'v2.0.1'; fonte = 'https://github.com/ful1e5/apple_cursor'
                url = 'https://github.com/ful1e5/apple_cursor/releases/download/v2.0.1/macOS-Windows.zip'
                sha256 = '64A2C74780908954A2EC497F67919709280EBB8EBDF3E3B9336BAC071589C9DE'; pasta = 'AppleCursor' },
    [ordered]@{ nome = 'Inter'; versao = 'v4.1'; fonte = 'https://github.com/rsms/inter'
                url = 'https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip'
                sha256 = '9883FDD4A49D4FB66BD8177BA6625EF9A64AA45899767DDE3D36AA425756B11E'; pasta = 'Inter' }
)
$fontes = 'Inter-Regular', 'Inter-Medium', 'Inter-SemiBold', 'Inter-Bold', 'Inter-Light', 'Inter-Italic'

function Say([string]$t, [string]$cor = 'Gray') { Write-Host $t -ForegroundColor $cor }
$plano = New-Object System.Collections.ArrayList
function Passo([string]$t) { [void]$plano.Add($t); if ($simular) { Say "  - $t" } else { Say "==> $t" 'Cyan' } }

Say ''
Say 'MacLook - visual estilo macOS para o Windows' 'White'
if ($simular) { Say "SIMULACAO (-WhatIf): nada sera alterado. Destino: $Destino" 'Yellow' }

# 0) Requisitos
$wi = $WhatIfPreference; $WhatIfPreference = $false; Import-Module CimCmdlets -ErrorAction SilentlyContinue; $WhatIfPreference = $wi
$os = Get-CimInstance Win32_OperatingSystem
$build = [int]$os.BuildNumber
$erros = @()
if ($build -lt 19041) { $erros += "Windows 10 (2004) ou 11 necessario; este e build $build" }
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { $erros += 'winget nao encontrado (instale o "Instalador de Aplicativo" da Microsoft Store)' }
Say "Sistema: $($os.Caption) build $build"
if ($build -lt 22000) { Say 'Aviso: no Windows 10 o Mica For Everyone (cantos e vidro nas janelas) nao tem efeito.' 'Yellow' }
foreach ($e in $erros) { Say "ERRO: $e" 'Red' }
if ($erros.Count -and -not $simular) { exit 1 }

# 1) Copia o pacote para a pasta de destino (os scripts rodam de la)
$Destino = [IO.Path]::GetFullPath($Destino)
$mesmaPasta = ([IO.Path]::GetFullPath($origem).TrimEnd('\') -eq $Destino.TrimEnd('\'))
Passo "Copiar scripts, configuracoes e icones para $Destino"
if (-not $simular -and -not $mesmaPasta) {
    New-Item -ItemType Directory -Force $Destino | Out-Null
    foreach ($i in 'scripts', 'config', 'icons', 'instalar.ps1', 'instalar.bat', 'README.md', 'LICENSE') {
        $p = Join-Path $origem $i
        if (Test-Path $p) { Copy-Item $p $Destino -Recurse -Force }
    }
    Get-ChildItem $Destino -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
}
$scripts = Join-Path $Destino 'scripts'

# 2) Backup do estado atual (so leitura: exporta registro, papel de parede, listas de apps)
Passo 'Backup do estado atual (registro, papel de parede, apps instalados e de inicializacao)'
if (-not $simular) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$scripts\00-backup.ps1" | Out-Host }

# 3) Downloads de terceiros (com conferencia do SHA256)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
$dl = Join-Path $Destino 'downloads'
foreach ($g in $github) {
    Passo "Baixar $($g.nome) $($g.versao) de $($g.url)"
    if ($simular) {
        try { $r = Invoke-WebRequest $g.url -Method Head -UseBasicParsing -ErrorAction Stop; Say "      disponivel ($($r.StatusCode))" 'Green' }
        catch { Say "      NAO disponivel: $($_.Exception.Message)" 'Red' }
        continue
    }
    New-Item -ItemType Directory -Force $dl | Out-Null
    $zip = Join-Path $dl "$($g.pasta).zip"
    if (-not (Test-Path $zip) -or (Get-FileHash $zip -Algorithm SHA256).Hash -ne $g.sha256) {
        Invoke-WebRequest $g.url -OutFile $zip -UseBasicParsing
    }
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash
    if ($hash -ne $g.sha256) { Say "ERRO: SHA256 de $($g.nome) nao confere ($hash). Instalacao interrompida." 'Red'; exit 1 }
    Expand-Archive $zip -DestinationPath (Join-Path $dl $g.pasta) -Force
    Get-ChildItem (Join-Path $dl $g.pasta) -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
}
Passo 'Copiar cursores macOS (tamanho normal) para a pasta do MacLook'
if (-not $simular) {
    New-Item -ItemType Directory -Force "$Destino\cursors\macOS" | Out-Null
    Copy-Item "$dl\AppleCursor\macOS-Regular-Windows\*" "$Destino\cursors\macOS" -Force
}

# 4) Parte de administrador: ponto de restauracao "Antes do MacLook" e ExplorerBlurMica
Passo 'Criar ponto de restauracao "Antes do MacLook" e registrar o ExplorerBlurMica (pede administrador)'
if (-not $simular) {
    try {
        $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$scripts\01-admin.ps1`"" -ErrorAction Stop
        if ($p.ExitCode -ne 0) { Say 'Aviso: a etapa de administrador terminou com erro (veja logs\instalacao.log).' 'Yellow' }
    } catch { Say 'Permissao de administrador negada: sem ponto de restauracao e sem ExplorerBlurMica. Instalacao interrompida.' 'Red'; exit 1 }
}

# 5) Apps pelo winget (registra no manifest quais foram instalados pelo MacLook, para o restaurar desinstalar so esses)
if (-not $simular) { . "$scripts\comum.ps1" }
foreach ($id in $winget) {
    Passo "winget install $id"
    if ($simular) {
        $info = (winget show --id $id --exact --source winget --accept-source-agreements --disable-interactivity 2>$null | Out-String)
        if ($info -match [regex]::Escape($id) -or $info -match 'Version|Vers') { Say '      encontrado no winget' 'Green' } else { Say '      NAO encontrado no winget' 'Red' }
        continue
    }
    $ja = (winget list --id $id --exact --accept-source-agreements 2>$null | Out-String) -match [regex]::Escape($id)
    if (-not $ja) {
        winget install --id $id --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-Null
        Write-MacLog "$id instalado (codigo $LASTEXITCODE)" $(if ($LASTEXITCODE -eq 0) { 'OK' } else { 'ERRO' })
    } else { Write-MacLog "$id ja estava instalado; mantido" 'OK' }
    Add-MacManifest -Lista wingetPackages -Item ([ordered]@{ id = $id; instaladoPeloMacLook = (-not $ja); data = (Get-Date).ToString('s') }) -Chave id
}
if (-not $simular) {
    Add-MacManifest -Lista startup -Item ([ordered]@{ tipo = 'RunKey'; nome = 'Flow.Launcher'; caminho = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' }) -Chave nome
    Add-MacManifest -Lista startup -Item ([ordered]@{ tipo = 'MSIX StartupTask'; nome = 'TranslucentTB'; pacote = '28017CharlesMilette.TranslucentTB' }) -Chave nome
    Add-MacManifest -Lista startup -Item ([ordered]@{ tipo = 'MSIX StartupTask'; nome = 'MicaForEveryone2'; pacote = 'MicaForEveryone.MicaForEveryone2' }) -Chave nome
    foreach ($g in $github) {
        $pasta = switch ($g.nome) { 'ExplorerBlurMica' { "$Destino\apps\ExplorerBlurMica" } 'apple_cursor' { "$Destino\cursors\macOS" } default { "$env:LOCALAPPDATA\Microsoft\Windows\Fonts" } }
        Add-MacManifest -Lista githubApps -Item ([ordered]@{ nome = $g.nome; versao = $g.versao; fonte = $g.fonte; pasta = $pasta }) -Chave nome
    }
}

# 6) Fonte Inter (so para o usuario atual; a fonte do sistema nao muda)
Passo "Instalar a fonte Inter para o usuario atual ($($fontes.Count) estilos)"
if (-not $simular) {
    $fdir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $freg = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    New-Item -ItemType Directory -Force $fdir | Out-Null
    if (-not (Test-Path $freg)) { New-Item $freg -Force | Out-Null }
    Add-Type -Namespace MI -Name F -MemberDefinition '[DllImport("gdi32.dll", CharSet=CharSet.Unicode)] public static extern int AddFontResource(string f);' -ErrorAction SilentlyContinue
    foreach ($f in $fontes) {
        $src = Get-ChildItem "$dl\Inter\extras\ttf" -Filter "$f.ttf" | Select-Object -First 1
        if (-not $src) { Write-MacLog "Fonte $f nao encontrada no pacote Inter" 'ERRO'; continue }
        $dst = Join-Path $fdir $src.Name
        Copy-Item $src.FullName $dst -Force
        $nome = ($f -replace '^Inter-', 'Inter ') + ' (TrueType)'
        New-ItemProperty -Path $freg -Name $nome -Value $dst -PropertyType String -Force | Out-Null
        [void][MI.F]::AddFontResource($dst)
        Add-MacManifest -Lista fonts -Item ([ordered]@{ nome = $nome; arquivo = $dst; registro = $freg }) -Chave nome
        Write-MacLog "Fonte instalada (usuario): $nome" 'OK'
    }
}

# 7) Atalhos: "Voltar ao Windows original" e "Ativar visual Mac" (Area de Trabalho e Menu Iniciar > MacLook)
$desk = [Environment]::GetFolderPath('Desktop')
$menuMac = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\MacLook'
$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$atalhos = @(
    @{ nome = 'Voltar ao Windows original'; script = 'restaurar.ps1'; icone = 'voltar.ico'; desc = 'Desfaz o MacLook e volta o visual original do Windows' },
    @{ nome = 'Ativar visual Mac'; script = 'reaplicar.ps1'; icone = 'visual-mac.ico'; desc = 'Aplica (ou reaplica) o visual do MacLook' }
)
foreach ($a in $atalhos) {
    foreach ($pasta in $desk, $menuMac) {
        $lnk = Join-Path $pasta "$($a.nome).lnk"
        Passo "Criar atalho $lnk"
        if ($simular) { continue }
        New-Item -ItemType Directory -Force $pasta | Out-Null
        $ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut($lnk)
        $s.TargetPath = $ps
        $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$scripts\$($a.script)`""
        $s.WorkingDirectory = $scripts
        $s.IconLocation = "$Destino\icons\$($a.icone),0"
        $s.Description = $a.desc
        $s.Save()
        Add-MacManifest -Lista shortcuts -Item ([ordered]@{ nome = $a.nome; caminho = $lnk; admin = ($a.script -eq 'restaurar.ps1'); observacao = 'mantido apos restaurar (para poder reativar)' }) -Chave caminho
        Write-MacLog "Atalho criado: $lnk" 'OK'
    }
}

# 8) Aplica o visual (configuracoes dos apps, registro, Seelen, papel de parede, barra, Dynamic Island, otimizacao)
Passo 'Aplicar o visual: modo escuro, destaque ardosia, cursores, dock e barra superior (Seelen UI), Spotlight (Flow Launcher, Alt+Espaco), vidro nas janelas, papel de parede'
if (-not $SemDynamicIsland) { Passo 'Instalar a Dynamic Island (release oficial no GitHub)' }
if ($simular) {
    Say ''
    Say "SIMULACAO: $($plano.Count) passos seriam executados. Nada foi alterado." 'Yellow'
    Say "Para desfazer depois de instalar: atalho 'Voltar ao Windows original' ou scripts\restaurar.ps1." 'Yellow'
    exit 0
}
if ($SemDynamicIsland) { $env:MACLOOK_SEM_ILHA = '1' }
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$scripts\reaplicar.ps1" | Out-Host
Say ''
Say "MacLook instalado em $Destino." 'Green'
Say "Para voltar ao Windows original: atalho 'Voltar ao Windows original' (Area de Trabalho ou Menu Iniciar > MacLook)." 'Green'
