# MacLook - funcoes comuns (log e manifest)
$Global:MacLookRoot     = Split-Path -Parent $PSScriptRoot   # pasta do MacLook (a que contem scripts\)
$Global:MacLookLog      = "$Global:MacLookRoot\logs\instalacao.log"
$Global:MacLookManifest = "$Global:MacLookRoot\manifest.json"
foreach ($d in 'logs', 'backup', 'downloads') { New-Item -ItemType Directory -Force (Join-Path $Global:MacLookRoot $d) -WhatIf:$false | Out-Null }

function Write-MacLog {
    param([string]$Mensagem, [ValidateSet('INFO','OK','AVISO','ERRO','DECISAO')][string]$Nivel = 'INFO')
    $linha = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Nivel, $Mensagem
    Add-Content -Path $Global:MacLookLog -Value $linha -Encoding UTF8
    Write-Output $linha
}

function Get-MacManifest {
    if (-not (Test-Path $Global:MacLookManifest)) {
        $novo = [ordered]@{
            criadoEm       = (Get-Date).ToString('s')
            windows        = ''
            wingetPackages = @()
            githubApps     = @()
            registry       = @()
            files          = @()
            fonts          = @()
            shortcuts      = @()
            startup        = @()
            scheduledTasks = @()
            original       = [ordered]@{}
            decisoes       = @()
        }
        $novo | ConvertTo-Json -Depth 10 | Set-Content $Global:MacLookManifest -Encoding UTF8
    }
    return (Get-Content $Global:MacLookManifest -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Save-MacManifest($m) {
    $m | ConvertTo-Json -Depth 10 | Set-Content $Global:MacLookManifest -Encoding UTF8
}

# Acrescenta um item a uma lista do manifest, sem duplicar (compara pela chave indicada)
function Add-MacManifest {
    param([string]$Lista, [object]$Item, [string]$Chave)
    $m = Get-MacManifest
    $atual = @($m.$Lista | Where-Object { $_ -ne $null })
    if ($Chave) { $atual = @($atual | Where-Object { $_.$Chave -ne $Item.$Chave }) }
    $m.$Lista = @($atual + [pscustomobject]$Item)
    Save-MacManifest $m
}

function Set-MacOriginal {
    param([string]$Nome, $Valor)
    $m = Get-MacManifest
    if (-not ($m.original.PSObject.Properties.Name -contains $Nome)) {
        $m.original | Add-Member -NotePropertyName $Nome -NotePropertyValue $Valor
        Save-MacManifest $m
    }
}

# Grava um valor de registro e registra no manifest o valor anterior
function Set-MacReg {
    param([string]$Caminho, [string]$Nome, $Valor, [string]$Tipo = 'DWord')
    if (-not (Test-Path $Caminho)) { New-Item -Path $Caminho -Force | Out-Null; $existia = $false } else { $existia = $true }
    $antigo = $null
    try { $antigo = (Get-ItemProperty -Path $Caminho -Name $Nome -ErrorAction Stop).$Nome } catch { }
    $m = Get-MacManifest
    $jaTem = @($m.registry | Where-Object { $_.path -eq $Caminho -and $_.name -eq $Nome })
    if ($jaTem.Count -eq 0) {
        Add-MacManifest -Lista registry -Item ([ordered]@{ path = $Caminho; name = $Nome; type = $Tipo; oldValue = $antigo; oldExisted = ($antigo -ne $null); keyExisted = $existia; newValue = $Valor })
    }
    New-ItemProperty -Path $Caminho -Name $Nome -Value $Valor -PropertyType $Tipo -Force | Out-Null
    Write-MacLog "Registro: $Caminho\$Nome = $Valor (antes: $antigo)"
}

function Add-MacDecisao([string]$Texto) {
    $m = Get-MacManifest
    $m.decisoes = @(@($m.decisoes) + $Texto)
    Save-MacManifest $m
    Write-MacLog $Texto 'DECISAO'
}
