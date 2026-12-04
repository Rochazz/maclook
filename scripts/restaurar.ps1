<#
  MacLook - Voltar ao Windows original
  Uso:  restaurar.ps1            -> desfaz tudo (pede admin sozinho)
        restaurar.ps1 -WhatIf    -> so simula e lista o que seria desfeito
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot   # pasta do MacLook (a que contem scripts\)
$Global:MacLookRoot = $root
New-Item -ItemType Directory -Force (Join-Path $root 'logs') -WhatIf:$false | Out-Null
$logR = Join-Path $root 'logs\restaurar.log'
$simular = [bool]$WhatIfPreference

function Log([string]$m, [string]$n = 'INFO') {
    $l = '{0} [{1}] {2}{3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $n, $(if ($simular) { '(SIMULACAO) ' } else { '' }), $m
    Add-Content -Path $logR -Value $l -Encoding UTF8 -WhatIf:$false
    Write-Host $l
}

# 1) Elevacao automatica (nao precisa na simulacao)
$admin = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin -and -not $simular) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

$manPath = Join-Path $root 'manifest.json'
if (-not (Test-Path $manPath)) {
    if ($simular) { Log "manifest.json nao encontrado em ${manPath}: o MacLook ainda nao foi instalado nesta pasta, nada a desfazer" 'AVISO'; exit 0 }
    Log "manifest.json nao encontrado em $manPath" 'ERRO'; exit 1
}
$m = Get-Content $manPath -Raw -Encoding UTF8 | ConvertFrom-Json
$achados = New-Object System.Collections.ArrayList
function Item([string]$t) { [void]$achados.Add($t) }

Log '===== RESTAURAR VISUAL ORIGINAL ====='
Log "Manifest: $(@($m.wingetPackages).Count) apps winget, $(@($m.githubApps).Count) itens GitHub, $(@($m.registry).Count) valores de registro, $(@($m.fonts).Count) fontes, $(@($m.startup).Count) inicializacoes, $(@($m.scheduledTasks).Count) tarefas"

# 2) Fecha os apps do MacLook
$procs = 'seelen-ui','slu-service','Flow.Launcher','WinDynamicDesktop','TranslucentTB','MicaForEveryone.App','Lively','Lively.UI.WinUI'   # Lively: so fecha (ja era instalado antes); a configuracao volta do backup
foreach ($p in $procs) {
    $r = Get-Process $p -ErrorAction SilentlyContinue
    if ($r) { Item "Fechar processo $p"; if ($PSCmdlet.ShouldProcess($p, 'Fechar processo')) { $r | Stop-Process -Force -ErrorAction SilentlyContinue } }
}
# Processo que esconde a barra do Windows (a barra volta quando o Explorer reinicia no passo 12)
#   (script antigo em PowerShell ou o IslandHelper.exe no modo --sem-barra, que o substituiu em 04/12/2026)
$sb = Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='IslandHelper.exe'" | Where-Object { $_.CommandLine -like '*esconder-barra.ps1*' -or $_.CommandLine -like '*--sem-barra*' }
if ($sb) { Item 'Fechar processo que esconde a barra do Windows (a barra volta)'; if ($PSCmdlet.ShouldProcess('esconder-barra', 'Fechar processo')) { $sb | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue } } }

# 2b) Dynamic Island: fecha, EXPORTA AS NOTAS (nunca sao apagadas), desinstala e remove o atalho "Desativar"
#     A chave Run "DynamicIsland" sai no passo 5; a pasta de dados so e apagada depois da exportacao.
$di = $m.dynamicIsland
$diPodeApagarDados = $false
if ($di) {
    $r = Get-Process 'Dynamic Island', IslandHelper -ErrorAction SilentlyContinue
    if ($r) {
        Item 'Fechar Dynamic Island (com calma: grava notas pendentes)'
        if ($PSCmdlet.ShouldProcess('Dynamic Island', 'Fechar processo')) {
            # "--quit" pede para a ilha aberta sair gravando o que estiver pendente (as notas sao gravadas 2 s depois de cada mudanca)
            if ($di.app -and (Test-Path $di.app)) { try { Start-Process $di.app -ArgumentList '--quit' -ErrorAction Stop } catch { } }
            for ($i = 0; $i -lt 30 -and (Get-Process 'Dynamic Island' -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
            Get-Process 'Dynamic Island', IslandHelper -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 1
        }
    }
    $notas = Join-Path $di.dados 'notas.json'
    if (Test-Path $notas) {
        $destino = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Notas Dynamic Island'
        Item "Exportar notas da Dynamic Island para $destino"
        if ($PSCmdlet.ShouldProcess($destino, 'Exportar notas')) {
            try {
                New-Item -ItemType Directory -Force $destino | Out-Null
                $carimbo = Get-Date -Format 'yyyy-MM-dd_HHmm'
                Copy-Item $notas (Join-Path $destino "notas-$carimbo.json") -Force -ErrorAction Stop
                $bruto = Get-Content $notas -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($bruto -and $bruto.PSObject.Properties.Name -contains 'notes') { $bruto = $bruto.notes }
                $lista = @($bruto | ForEach-Object { $_ } | Where-Object { $_ -and $_.text }) # PS 5.1 entrega o array como 1 item
                $md = @('# Notas da Dynamic Island', '', "Exportadas em $(Get-Date -Format 'dd/MM/yyyy HH:mm') pelo restaurar do MacLook.", '')
                foreach ($n in ($lista | Sort-Object @{ e = { [bool]$_.pinned }; Descending = $true }, @{ e = { $_.updatedAt }; Descending = $true })) {
                    $quando = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$n.updatedAt).LocalDateTime.ToString('dd/MM/yyyy HH:mm')
                    $md += "## $(if ($n.pinned) { '(fixada) ' })$quando"; $md += ''; $md += [string]$n.text; $md += ''
                }
                [IO.File]::WriteAllLines((Join-Path $destino "notas-$carimbo.md"), $md, (New-Object Text.UTF8Encoding $true))
                $diPodeApagarDados = $true
                Log "Notas exportadas para $destino ($($lista.Count) notas)" 'OK'
            } catch { Log "Falha ao exportar notas: $($_.Exception.Message). A pasta $($di.dados) foi mantida." 'ERRO' }
        }
    } else { $diPodeApagarDados = $true }
    if (Test-Path $di.desinstalador) {
        Item 'Desinstalar Dynamic Island'
        if ($PSCmdlet.ShouldProcess('Dynamic Island', 'Desinstalar')) {
            # o desinstalador do NSIS roda como o proprio usuario (instalacao por usuario)
            try {
                $p = Start-Process $di.desinstalador -ArgumentList '/currentuser /S' -PassThru -Wait -ErrorAction Stop
                for ($i = 0; $i -lt 30 -and (Test-Path $di.app); $i++) { Start-Sleep 1 } # ele se copia para a Temp e termina sozinho
                Log "Dynamic Island desinstalada (codigo $($p.ExitCode))" $(if ($p.ExitCode -eq 0) { 'OK' } else { 'AVISO' })
            } catch { Log "Desinstalador bloqueado pelo Windows ($($_.Exception.Message)); a pasta do app sera apagada no fim" 'AVISO' }
        }
    }
    # Plano B (desinstalador bloqueado ou instalacao por copia direta): atalho e registro de desinstalacao
    $diUninst = Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall' -ErrorAction SilentlyContinue | Where-Object { (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DisplayName -like 'Dynamic Island*' }
    foreach ($k in @($diUninst)) { if ($k) { Item "Remover registro de desinstalacao da Dynamic Island ($($k.PSChildName))"; if ($PSCmdlet.ShouldProcess($k.PSChildName, 'Remover chave')) { Remove-Item $k.PSPath -Recurse -Force -ErrorAction SilentlyContinue } } }
    foreach ($lnk in @($di.atalhoApp, $di.atalhoDesativar)) {
        if ($lnk -and (Test-Path $lnk)) {
            Item "Remover atalho $(Split-Path $lnk -Leaf)"
            if ($PSCmdlet.ShouldProcess($lnk, 'Remover atalho')) { Remove-Item $lnk -Force -ErrorAction SilentlyContinue }
        }
    }
}

# 3) Tarefas agendadas criadas (Seelen) - antes de desinstalar
foreach ($t in @($m.scheduledTasks)) {
    if (-not $t) { continue }
    $existe = Get-ScheduledTask -TaskPath $t.caminho -TaskName $t.nome -ErrorAction SilentlyContinue
    Item "Remover tarefa agendada $($t.caminho)$($t.nome) (existe agora: $([bool]$existe))"
    if ($existe -and $PSCmdlet.ShouldProcess("$($t.caminho)$($t.nome)", 'Remover tarefa')) {
        $svc = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\slu-service.exe'
        if (Test-Path $svc) { Start-Process $svc -ArgumentList 'uninstall' -Wait -WindowStyle Hidden -ErrorAction SilentlyContinue }
        if (Get-ScheduledTask -TaskPath $t.caminho -TaskName $t.nome -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskPath $t.caminho -TaskName $t.nome -Confirm:$false }
        Log "Tarefa removida: $($t.caminho)$($t.nome)" 'OK'
    }
}

# 4) Desinstala os apps do winget instalados pelo MacLook
$msix = @{ 'Seelen.SeelenUI' = 'Seelen.SeelenUI'; 'MicaForEveryone.MicaForEveryone' = 'MicaForEveryone.MicaForEveryone2'; 'CharlesMilette.TranslucentTB' = '28017CharlesMilette.TranslucentTB' }
foreach ($w in @($m.wingetPackages)) {
    if (-not $w -or -not $w.instaladoPeloMacLook) { continue }
    $presente = (winget list --id $w.id --exact --accept-source-agreements 2>$null | Out-String) -match [regex]::Escape($w.id)
    Item "Desinstalar via winget: $($w.id) (instalado agora: $presente)"
    if ($presente -and $PSCmdlet.ShouldProcess($w.id, 'winget uninstall')) {
        winget uninstall --id $w.id --exact --silent --accept-source-agreements --disable-interactivity 2>&1 | Out-Null
        $code = $LASTEXITCODE
        if ($code -ne 0 -and $msix.ContainsKey($w.id)) {
            Get-AppxPackage $msix[$w.id] | Remove-AppxPackage -ErrorAction SilentlyContinue
            Log "$($w.id): winget retornou $code; removido com Remove-AppxPackage" 'AVISO'
        } else { Log "$($w.id) desinstalado (codigo $code)" $(if ($code -eq 0) { 'OK' } else { 'ERRO' }) }
    }
}

# 5) Entradas de inicializacao que sobraram
foreach ($s in @($m.startup)) {
    if (-not $s) { continue }
    if ($s.tipo -eq 'RunKey') {
        $v = (Get-ItemProperty $s.caminho -ErrorAction SilentlyContinue).($s.nome)
        Item "Remover inicializacao (Run) $($s.nome) (existe agora: $([bool]$v))"
        if ($v -and $PSCmdlet.ShouldProcess($s.nome, 'Remover do Run')) { Remove-ItemProperty $s.caminho -Name $s.nome -ErrorAction SilentlyContinue; Log "Run removido: $($s.nome)" 'OK' }
    } else { Item "Inicializacao $($s.tipo) $($s.nome): some junto com o pacote" }
}

# 6) ExplorerBlurMica (desregistra a DLL)
foreach ($g in @($m.githubApps)) {
    if ($g -and $g.nome -eq 'ExplorerBlurMica') {
        $dll = Join-Path $g.pasta 'ExplorerBlurMica.dll'
        Item "Desregistrar ExplorerBlurMica ($dll existe: $(Test-Path $dll))"
        if ((Test-Path $dll) -and $PSCmdlet.ShouldProcess($dll, 'regsvr32 /u')) { Start-Process regsvr32.exe -ArgumentList "/u /s `"$dll`"" -Wait; Log 'ExplorerBlurMica desregistrado' 'OK' }
    }
}

# 7) Reimporta os .reg do backup
foreach ($r in Get-ChildItem (Join-Path $root 'backup') -Filter *.reg) {
    Item "Reimportar $($r.Name)"
    if ($PSCmdlet.ShouldProcess($r.Name, 'reg import')) { $null = & reg.exe import $r.FullName 2>&1; Log "Importado $($r.Name) (codigo $LASTEXITCODE)" $(if ($LASTEXITCODE -eq 0) { 'OK' } else { 'ERRO' }) }
}

# 8) Valores de registro do manifest: volta o valor antigo ou apaga o que foi criado
foreach ($e in @($m.registry)) {
    if (-not $e) { continue }
    if ($e.oldExisted) { Item "Registro: $($e.path)\$($e.name) <- valor original" } else { Item "Registro: apagar $($e.path)\$($e.name) (nao existia)" }
    if (-not $PSCmdlet.ShouldProcess("$($e.path)\$($e.name)", 'Restaurar valor')) { continue }
    try {
        if (-not (Test-Path $e.path)) { continue }
        if ($e.oldExisted) {
            $val = $e.oldValue
            if ($e.type -eq 'Binary') { $val = [byte[]]@($e.oldValue | ForEach-Object { [byte]$_ }) }
            New-ItemProperty -Path $e.path -Name $e.name -Value $val -PropertyType $e.type -Force | Out-Null
        } else {
            Remove-ItemProperty -Path $e.path -Name $e.name -ErrorAction SilentlyContinue
        }
    } catch { Log "Falha em $($e.path)\$($e.name): $($_.Exception.Message)" 'ERRO' }
}
if (-not $simular) { Log 'Valores de registro do manifest restaurados' 'OK' }

# 9) Fontes Inter (por usuario)
Add-Type -Namespace MR -Name G -MemberDefinition @'
[DllImport("gdi32.dll", CharSet=CharSet.Unicode)] public static extern bool RemoveFontResource(string f);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfo(uint a, uint b, IntPtr c, uint d);
[DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);
'@ -ErrorAction SilentlyContinue
foreach ($f in @($m.fonts)) {
    if (-not $f) { continue }
    Item "Remover fonte $($f.nome)"
    if ($PSCmdlet.ShouldProcess($f.nome, 'Remover fonte')) {
        [void][MR.G]::RemoveFontResource($f.arquivo)
        Remove-ItemProperty -Path $f.registro -Name $f.nome -ErrorAction SilentlyContinue
        Remove-Item $f.arquivo -Force -ErrorAction SilentlyContinue
    }
}

# 10) Papel de parede, cursor e barra de tarefas originais
$o = $m.original
$wp = $o.wallpaper
$wpArq = if ($wp.path -and (Test-Path $wp.path)) { $wp.path } elseif ($wp.copia -and (Test-Path $wp.copia)) { $wp.copia } else { $null }
Item "Papel de parede original: $wpArq"
if ($wpArq -and $PSCmdlet.ShouldProcess($wpArq, 'Aplicar papel de parede')) {
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value "$($wp.style)"
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value "$($wp.tile)"
    [void][MR.G]::SystemParametersInfo(0x0014, 0, $wpArq, 3)
    Log "Papel de parede restaurado: $wpArq" 'OK'
}
Item "Cursor original: '$($o.cursorScheme)'"
if ($PSCmdlet.ShouldProcess('cursores', 'Recarregar esquema')) { [void][MR.G]::SystemParametersInfo(0x0057, 0, [IntPtr]::Zero, 3); Log "Esquema de cursor recarregado: $((Get-ItemProperty 'HKCU:\Control Panel\Cursors').'(default)')" 'OK' }
Item "Barra de tarefas: alinhamento=$($o.taskbarAl) ocultar-auto(byte)=$($o.taskbarAutoHide) icones-desktop-ocultos=$($o.hideIcons)"
if ($o.taskbarAutoHide -ne $null -and $PSCmdlet.ShouldProcess('StuckRects3', 'Ocultar automaticamente original')) {
    $sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
    $b = (Get-ItemProperty $sr).Settings; if ($b) { $b[8] = [byte]$o.taskbarAutoHide; Set-ItemProperty $sr -Name Settings -Value $b }
}

# 10b) Arquivos de configuracao alterados (ex.: Windows Terminal): volta a copia original
foreach ($f in @($m.files)) {
    if (-not $f -or $f.tipo -ne 'arquivo-substituido') { continue }
    if (-not ($f.backup -and (Test-Path $f.backup))) { Log "Sem backup para $($f.caminho); mantido" 'AVISO'; continue }
    Item "Voltar arquivo original: $($f.caminho)"
    if ($PSCmdlet.ShouldProcess($f.caminho, 'Restaurar do backup')) {
        try { Copy-Item $f.backup $f.caminho -Force -ErrorAction Stop; Log "Arquivo restaurado: $($f.caminho)" 'OK' } catch { Log "Falha ao restaurar $($f.caminho): $($_.Exception.Message)" 'ERRO' }
    }
}

# 11) Apaga arquivos e pastas criados (mantem <pasta do MacLook>\ com backup, logs e scripts)
$pastas = @("$Global:MacLookRoot\apps", "$Global:MacLookRoot\cursors",
            (Join-Path $env:APPDATA 'com.seelen.seelen-ui'), (Join-Path $env:LOCALAPPDATA 'com.seelen.seelen-ui'),
            (Join-Path $env:APPDATA 'FlowLauncher'), (Join-Path $env:LOCALAPPDATA 'FlowLauncher'),
            (Join-Path $env:LOCALAPPDATA 'Programs\WinDynamicDesktop'))
foreach ($f in @($m.files)) { if ($f -and $f.tipo -in 'pasta-config','tema' -and $f.caminho) { $pastas += $f.caminho } }
# dados da Dynamic Island: so depois de exportar as notas (passo 2b); a pasta do app sai pelo desinstalador
if ($di -and ($diPodeApagarDados -or $simular)) { $pastas += $di.dados; $pastas += $di.pasta }

# 12) Reinicia o Explorer (sempre como usuario comum)
Item 'Reiniciar explorer.exe'
if ($PSCmdlet.ShouldProcess('explorer.exe', 'Reiniciar')) {
    & rundll32.exe user32.dll,UpdatePerUserSystemParameters 1, True
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep 5
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process runas.exe -ArgumentList '/trustlevel:0x20000 explorer.exe' -WindowStyle Hidden }
    Start-Sleep 2
    Log 'Explorer reiniciado' 'OK'
}
foreach ($p in ($pastas | Select-Object -Unique)) {
    if (Test-Path $p) { Item "Apagar pasta $p"; if ($PSCmdlet.ShouldProcess($p, 'Apagar pasta')) { Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue; if (Test-Path $p) { Log "Nao consegui apagar tudo em $p (arquivo em uso); apague depois de reiniciar" 'AVISO' } } }
}

# 13) Resultado
if ($simular) {
    Write-Host ''
    Write-Host "SIMULACAO: $($achados.Count) acoes seriam executadas:" -ForegroundColor Cyan
    $achados | ForEach-Object { Write-Host "  - $_" }
    Log "Simulacao concluida: $($achados.Count) acoes encontradas"
} else {
    Set-Content -Path (Join-Path $root 'estado.txt') -Value 'original' -Encoding ASCII -WhatIf:$false
    Log '===== VISUAL ORIGINAL RESTAURADO ====='
    Add-Type -AssemblyName PresentationFramework
    [System.Windows.MessageBox]::Show("Visual original restaurado.`n`nSe algo ainda estiver estranho, reinicie o computador. Se continuar, use o ponto de restauracao `"Antes do MacLook`" (Iniciar > digite `"Criar um ponto de restauracao`" > Restauracao do Sistema).`n`nPara voltar ao visual Mac, use o atalho `"Ativar visual Mac`".", 'MacLook', 'OK', 'Information') | Out-Null
}
