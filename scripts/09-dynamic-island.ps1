# MacLook - Dynamic Island: instala (se faltar), cria os atalhos, liga a inicializacao e registra tudo no manifest.
#   Reutilizado pelo reaplicar.ps1. O restaurar.ps1 exporta as notas, desinstala e tira da inicializacao.
#   O app vem da release oficial do projeto no GitHub (instalador ou ZIP portatil). Se existir uma versao
#   compilada localmente (pasta dynamic-island\release\win-unpacked ao lado do MacLook), ela tem preferencia.
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== DYNAMIC ISLAND ====='
$repoIlha = 'Rochazz/dynamic-island'
$pasta  = Join-Path $env:LOCALAPPDATA 'Programs\dynamic-island'
$exe    = Join-Path $pasta 'Dynamic Island.exe'
$desins = Join-Path $pasta 'Uninstall Dynamic Island.exe'
$dados  = Join-Path $env:APPDATA 'DynamicIsland'
$menu   = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$run    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$baixar = Join-Path $Global:MacLookRoot 'downloads\dynamic-island'
$lnkApp = Join-Path $menu 'Dynamic Island.lnk'

# Origem dos arquivos: build local (maclook-completo compilado) ou release baixada
$local = @($env:MACLOOK_ILHA_LOCAL, (Join-Path (Split-Path $Global:MacLookRoot) 'dynamic-island\release\win-unpacked'),
           (Join-Path $Global:MacLookRoot 'DynamicIsland\release\win-unpacked')) | Where-Object { $_ -and (Test-Path (Join-Path $_ 'Dynamic Island.exe')) } | Select-Object -First 1
$unpacked = if ($local) { $local } else { Join-Path $baixar 'portatil' }

# Fecha a ilha com calma ("--quit" grava notas pendentes) e depois os helpers (inclusive o --sem-barra,
# religado no fim deste script)
function Stop-Island {
    if ((Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue) -and (Test-Path $exe)) { try { Start-Process $exe -ArgumentList '--quit' -ErrorAction Stop } catch { } }
    for ($i = 0; $i -lt 30 -and (Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
    Get-Process 'Dynamic Island', IslandHelper -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 1
}

# Baixa um arquivo da release mais recente da ilha. $true se baixou.
function Get-IslandAsset([string]$Nome, [string]$Destino) {
    if (Test-Path $Destino) { return $true }
    $url = "https://github.com/$repoIlha/releases/latest/download/$Nome"
    try {
        New-Item -ItemType Directory -Force (Split-Path $Destino) | Out-Null
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest $url -OutFile $Destino -UseBasicParsing -ErrorAction Stop
        Unblock-File $Destino -ErrorAction SilentlyContinue
        Write-MacLog "Baixado: $url" 'OK'
        return $true
    } catch { Write-MacLog "Falha ao baixar $url : $($_.Exception.Message)" 'AVISO'; Remove-Item $Destino -Force -ErrorAction SilentlyContinue; return $false }
}

# Copia os arquivos do app ja montado (win-unpacked ou ZIP portatil) para a pasta de instalacao.
# Usado quando o Smart App Control bloqueia o instalador sem assinatura.
function Copy-IslandFiles {
    if (-not (Test-Path (Join-Path $unpacked 'Dynamic Island.exe'))) {
        $zip = Join-Path $baixar 'DynamicIsland-Portatil.zip'
        if (-not (Get-IslandAsset 'DynamicIsland-Portatil.zip' $zip)) { return $false }
        Expand-Archive $zip -DestinationPath $unpacked -Force
        Get-ChildItem $unpacked -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
    }
    robocopy $unpacked $pasta /E /IS /IT /NFL /NDL /NJH /NJS /NP /R:2 /W:1 | Out-Null
    $ok = ($LASTEXITCODE -lt 8); $global:LASTEXITCODE = 0
    return $ok
}

# Instalador por usuario, silencioso (atualiza tambem o registro de desinstalacao). $false se bloqueado/falhou.
function Install-Island {
    if ($local) { return $false }   # build local: copia direta
    $inst = Join-Path $baixar 'DynamicIsland-Setup.exe'
    if (-not (Get-IslandAsset 'DynamicIsland-Setup.exe' $inst)) { return $false }
    try {
        $p = Start-Process $inst -ArgumentList '/S' -PassThru -Wait -ErrorAction Stop
        $ok = ($p.ExitCode -eq 0) -and (Test-Path $exe)
        Write-MacLog "Instalador da Dynamic Island: codigo $($p.ExitCode)" $(if ($ok) { 'OK' } else { 'AVISO' })
        return $ok
    } catch { Write-MacLog "Instalador bloqueado pelo Windows ($($_.Exception.Message)); usando a copia direta" 'AVISO'; return $false }
}

# 1) Instala ou atualiza (instalador; se o Windows bloquear, copia os arquivos)
$dif = @()
if (Test-Path $exe) {
    if ($local) {
        $dif = @(foreach ($f in 'Dynamic Island.exe', 'resources\app.asar', 'resources\helper\IslandHelper.exe') {
            $a = Join-Path $pasta $f; $b = Join-Path $local $f
            if ((Test-Path $b) -and (-not (Test-Path $a) -or (Get-FileHash $a).Hash -ne (Get-FileHash $b).Hash)) { $f }
        })
    }
} else { $dif = @('instalacao nova') }
if ($dif.Count) {
    Stop-Island
    $ok = [bool](@(Install-Island)[-1])
    if (-not $ok) {
        if (Copy-IslandFiles) { Write-MacLog "Dynamic Island copiada para $pasta ($($dif -join ', '))" 'OK' } else { Write-MacLog 'Falha ao instalar a Dynamic Island' 'ERRO'; return }
    }
}

# Atalho do app no Menu Iniciar (o instalador cria; na copia direta, cria aqui). O exe e o Electron original sem
# alteracao (o Smart App Control aceita; um exe editado com o icone e bloqueado), entao o icone vem de resources\icon.ico.
$ico = Join-Path $pasta 'resources\icon.ico'
$icone = if (Test-Path $ico) { "$ico,0" } else { "$exe,0" }
$ws0 = New-Object -ComObject WScript.Shell; $s0 = $ws0.CreateShortcut($lnkApp)
$s0.TargetPath = $exe; $s0.WorkingDirectory = $pasta; $s0.IconLocation = $icone; $s0.Description = 'Dynamic Island'; $s0.Save()

# 2) Reativar: inicializacao automatica ligada de novo
$cfg = Join-Path $dados 'config.json'
if (Test-Path $cfg) {
    try { $j = Get-Content $cfg -Raw -Encoding UTF8 | ConvertFrom-Json; $j.autostart = $true; [IO.File]::WriteAllText($cfg, ($j | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false)) } catch { }
}

# 3) Atalho "Desativar Dynamic Island" (o "Dynamic Island" vem do instalador)
$lnkDes = Join-Path $menu 'Desativar Dynamic Island.lnk'
$ws = New-Object -ComObject WScript.Shell
$s = $ws.CreateShortcut($lnkDes)
$s.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
$s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSScriptRoot\desativar-dynamic-island.ps1`""
$s.IconLocation = $icone
$s.Description = 'Fecha a Dynamic Island e desliga a inicializacao automatica (sem desinstalar)'
$s.Save()

# 4) Manifest (o restaurar usa estas entradas)
Add-MacManifest -Lista startup -Item ([ordered]@{ tipo = 'RunKey'; nome = 'DynamicIsland'; caminho = $run }) -Chave nome
Add-MacManifest -Lista shortcuts -Item ([ordered]@{ nome = 'Dynamic Island'; caminho = $lnkApp; admin = $false; observacao = 'criado pelo instalador (ou pelo 09 na copia direta); o restaurar remove' }) -Chave caminho
Add-MacManifest -Lista shortcuts -Item ([ordered]@{ nome = 'Desativar Dynamic Island'; caminho = $lnkDes; admin = $false; observacao = 'removido pelo restaurar' }) -Chave caminho
Add-MacManifest -Lista files -Item ([ordered]@{ tipo = 'app-dynamic-island'; caminho = $pasta; descricao = 'App instalado (por usuario); o restaurar roda o desinstalador' }) -Chave caminho
Add-MacManifest -Lista files -Item ([ordered]@{ tipo = 'dados-dynamic-island'; caminho = $dados; descricao = 'Notas, configuracoes e historico; o restaurar exporta as notas para Documentos\Notas Dynamic Island antes de apagar' }) -Chave caminho
$m = Get-MacManifest
$info = [ordered]@{ app = $exe; pasta = $pasta; desinstalador = $desins; dados = $dados; repositorio = $repoIlha; atalhoApp = $lnkApp; atalhoDesativar = $lnkDes; runKey = 'DynamicIsland' }
if ($m.PSObject.Properties.Name -contains 'dynamicIsland') { $m.dynamicIsland = [pscustomobject]$info } else { $m | Add-Member -NotePropertyName dynamicIsland -NotePropertyValue ([pscustomobject]$info) }
Save-MacManifest $m

# 5) A barra do Windows passa a ser escondida pelo IslandHelper --sem-barra (ou volta ao script, se bloqueado)
& "$PSScriptRoot\08-sem-barra-windows.ps1" | Out-Null

# 6) Inicia (o proprio app grava a chave Run "DynamicIsland" quando "Iniciar com o Windows" esta ligado)
if ((Test-Path $exe) -and -not (Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue)) { Start-Process $exe }
Write-MacLog 'Dynamic Island ativa (atalhos no Menu Iniciar, inicia com o Windows)' 'OK'
