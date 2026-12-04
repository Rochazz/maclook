# MacLook - aplica as configuracoes visuais do Windows (idempotente; usado na instalacao e no reaplicar)
param([switch]$SemReiniciarExplorer)
. "$PSScriptRoot\comum.ps1"
Write-MacLog '===== APLICAR VISUAL (registro) ====='

# No PowerShell 5.1 o literal 0xFFxxxxxx ja vira Int32 (negativo), que e o formato que o registro DWORD espera
function ConvertTo-DWord($u) { [BitConverter]::ToInt32([BitConverter]::GetBytes([int64]$u), 0) }

$per = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
$acc = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'

# 1) Modo escuro e transparencia
Set-MacReg $per 'AppsUseLightTheme' 0
Set-MacReg $per 'SystemUsesLightTheme' 0
Set-MacReg $per 'EnableTransparency' 1
Set-MacReg $per 'ColorPrevalence' 0          # sem cor forte no Iniciar/barra

# 2) Cor de destaque discreta: cinza-azulado #5E7186
Set-MacReg 'HKCU:\Control Panel\Desktop' 'AutoColorization' '0' 'String'
$paleta = [byte[]](0xC9,0xD3,0xDE,0, 0xA9,0xB7,0xC6,0, 0x84,0x96,0xA9,0, 0x5E,0x71,0x86,0, 0x4B,0x5B,0x6D,0, 0x39,0x46,0x54,0, 0x26,0x30,0x3B,0, 0x7A,0x8B,0xA0,0)
Set-MacReg $acc 'AccentPalette' $paleta 'Binary'
Set-MacReg $acc 'AccentColorMenu' (ConvertTo-DWord 0xFF6D5B4B) 'DWord'   # ABGR de #4B5B6D
Set-MacReg $acc 'StartColorMenu'  (ConvertTo-DWord 0xFF544639) 'DWord'   # ABGR de #394654
Set-MacReg $dwm 'AccentColor'        (ConvertTo-DWord 0xFF86715E) 'DWord' # ABGR de #5E7186
Set-MacReg $dwm 'ColorizationColor'  (ConvertTo-DWord 0xC45E7186) 'DWord' # ARGB
Set-MacReg $dwm 'ColorizationAfterglow' (ConvertTo-DWord 0xC45E7186) 'DWord'
Set-MacReg $dwm 'ColorPrevalence' 0
Set-MacReg $dwm 'EnableWindowColorization' 0

# 3) Animacoes e efeitos visuais
Set-MacReg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '1' 'String'
Set-MacReg $adv 'TaskbarAnimations' 1
Set-MacReg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 0  # deixa o Windows escolher (tudo ligado neste PC)
Add-Type -Namespace W -Name S -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct ANIMATIONINFO { public uint cbSize; public int iMinAnimate; }
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfo(uint a, uint b, ref ANIMATIONINFO c, uint d);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfo(uint a, uint b, IntPtr c, uint d);
[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);
'@ -ErrorAction SilentlyContinue
$ai = New-Object W.S+ANIMATIONINFO; $ai.cbSize = 8; $ai.iMinAnimate = 1
[void][W.S]::SystemParametersInfo(0x0049, 8, [ref]$ai, 3)                 # SPI_SETANIMATION
[void][W.S]::SystemParametersInfo(0x1043, 0, [IntPtr]1, 3)                 # SPI_SETCLIENTAREAANIMATION
[void][W.S]::SystemParametersInfo(0x1003, 0, [IntPtr]1, 3)                 # SPI_SETCOMBOBOXANIMATION
[void][W.S]::SystemParametersInfo(0x1005, 0, [IntPtr]1, 3)                 # SPI_SETLISTBOXSMOOTHSCROLLING
Write-MacLog 'Animacoes de janela, cliente e listas confirmadas como ativas' 'OK'

# 4) Cursor apple_cursor (macOS)
$c = "$Global:MacLookRoot\cursors\macOS"
$mapa = [ordered]@{
  Arrow='Pointer.cur'; Help='Help.cur'; AppStarting='Work.ani'; Wait='Busy.ani'; Crosshair='Cross.cur'; precisionhair='Cross.cur'
  IBeam='Text.cur'; NWPen='Handwriting.cur'; No='Unavailiable.cur'; SizeNS='Vert.cur'; SizeWE='Horz.cur'
  SizeNWSE='Dng1.cur'; SizeNESW='Dng2.cur'; SizeAll='Move.cur'; UpArrow='Alternate.cur'; Hand='Link.cur'; Pin='Pin.cur'; Person='Person.cur'
}
if (Test-Path "$c\Pointer.cur") {
  $curKey = 'HKCU:\Control Panel\Cursors'
  Set-MacReg $curKey '(default)' 'macOS (MacLook)' 'String'
  foreach ($k in $mapa.Keys) { Set-MacReg $curKey $k "$c\$($mapa[$k])" 'ExpandString' }
  $ordem = 'Arrow','Help','AppStarting','Wait','Crosshair','IBeam','NWPen','No','SizeNS','SizeWE','SizeNWSE','SizeNESW','SizeAll','UpArrow','Hand','Pin','Person'
  Set-MacReg "$curKey\Schemes" 'macOS (MacLook)' (($ordem | ForEach-Object { "$c\$($mapa[$_])" }) -join ',') 'String'
  [void][W.S]::SystemParametersInfo(0x0057, 0, [IntPtr]::Zero, 3)          # SPI_SETCURSORS
  Write-MacLog 'Esquema de cursor "macOS (MacLook)" aplicado' 'OK'
} else { Write-MacLog "Cursores nao encontrados em $c" 'ERRO' }

# 5) Barra de tarefas: centralizada e com ocultar automaticamente; icones da area de trabalho ocultos
Set-MacReg $adv 'TaskbarAl' 1
Set-MacReg $adv 'HideIcons' 1
$sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
$bin = (Get-ItemProperty $sr).Settings
if ($bin) { $novo = [byte[]]$bin.Clone(); $novo[8] = 3; Set-MacReg $sr 'Settings' $novo 'Binary' }

# 6) Aplica tema/cores e reinicia o Explorer
rundll32.exe user32.dll,UpdatePerUserSystemParameters 1, True
if (-not $SemReiniciarExplorer) {
  Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
  Start-Sleep 2
  if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
  Write-MacLog 'Explorer reiniciado' 'OK'
}
Write-MacLog '===== APLICAR VISUAL CONCLUIDO ====='
