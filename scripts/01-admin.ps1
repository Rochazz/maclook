# MacLook - Etapa 0/2 (admin): protecao do sistema, ponto de restauracao e ExplorerBlurMica
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== ETAPA ADMIN ====='
$adm = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $adm) { Write-MacLog 'Etapa admin rodou sem elevacao. Abortando.' 'ERRO'; exit 1 }

# 1) Protecao do sistema no C:
$srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
try {
    $rpAntes = @(Get-ComputerRestorePoint -ErrorAction Stop).Count
    $ativo = $true
} catch { $ativo = $false; $rpAntes = 0 }
$cfg = (vssadmin list shadowstorage 2>$null | Out-String)
Write-MacLog "Pontos de restauracao existentes: $rpAntes"
try {
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    Write-MacLog 'Protecao do Sistema ativada/confirmada no C:' 'OK'
    Add-MacManifest -Lista files -Item ([ordered]@{ tipo = 'info'; descricao = 'Protecao do Sistema do C: ativada (mantida no restaurar, por seguranca)' })
} catch { Write-MacLog "Falha ao ativar Protecao do Sistema: $($_.Exception.Message)" 'ERRO' }

Set-MacReg -Caminho $srKey -Nome 'SystemRestorePointCreationFrequency' -Valor 0 -Tipo DWord

# 2) Ponto de restauracao
$ok = $false
try {
    Checkpoint-Computer -Description 'Antes do MacLook' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    $ok = $true
} catch { Write-MacLog "Checkpoint-Computer falhou: $($_.Exception.Message). Tentando via WMI." 'AVISO' }
if (-not $ok) {
    try {
        $r = Invoke-CimMethod -Namespace root/default -ClassName SystemRestore -MethodName CreateRestorePoint -Arguments @{ Description = 'Antes do MacLook'; RestorePointType = [uint32]12; EventType = [uint32]100 }
        if ($r.ReturnValue -eq 0) { $ok = $true } else { Write-MacLog "WMI CreateRestorePoint retornou $($r.ReturnValue)" 'ERRO' }
    } catch { Write-MacLog "WMI falhou: $($_.Exception.Message)" 'ERRO' }
}
$rp = Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { $_.Description -eq 'Antes do MacLook' } | Select-Object -Last 1
if ($rp) { Write-MacLog "Ponto de restauracao criado: #$($rp.SequenceNumber) '$($rp.Description)' em $($rp.CreationTime)" 'OK'; Set-MacOriginal 'restorePoint' ([ordered]@{ numero = $rp.SequenceNumber; descricao = $rp.Description }) }
else { Write-MacLog 'NAO foi possivel confirmar o ponto de restauracao "Antes do MacLook".' 'ERRO' }

# 3) ExplorerBlurMica (desfoque no Explorador) - registrado so depois do ponto de restauracao
$src = "$Global:MacLookRoot\downloads\ExplorerBlurMica\Release"
$dst = "$Global:MacLookRoot\apps\ExplorerBlurMica"
try {
    New-Item -ItemType Directory -Force $dst | Out-Null
    Copy-Item "$src\ExplorerBlurMica.dll" $dst -Force
    @'
[config]
effect=1
clearAddress=true
clearBarBg=true
clearWinUIBg=true
showLine=false
[light]
r=245
g=247
b=250
a=170
[dark]
r=28
g=30
b=36
a=110
'@ | Set-Content "$dst\config.ini" -Encoding ASCII
    $p = Start-Process regsvr32.exe -ArgumentList "/s `"$dst\ExplorerBlurMica.dll`"" -Wait -PassThru
    if ($p.ExitCode -eq 0) {
        Write-MacLog "ExplorerBlurMica 2.1.0 registrado (efeito Acrylic) em $dst" 'OK'
        Add-MacManifest -Lista githubApps -Item ([ordered]@{ nome = 'ExplorerBlurMica'; versao = '2.1.0'; fonte = 'https://github.com/Maplespe/ExplorerBlurMica'; pasta = $dst; desinstalar = "regsvr32 /u /s `"$dst\ExplorerBlurMica.dll`"" }) -Chave nome
    } else { Write-MacLog "regsvr32 retornou $($p.ExitCode)" 'ERRO' }
} catch { Write-MacLog "ExplorerBlurMica falhou: $($_.Exception.Message)" 'ERRO' }
Write-MacLog '===== ETAPA ADMIN CONCLUIDA ====='
