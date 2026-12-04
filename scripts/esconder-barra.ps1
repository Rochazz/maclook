# MacLook - mantem a barra de tarefas do Windows escondida (o dock do Seelen fica no lugar).
#   Roda em segundo plano, sem janela (inicia com o Windows pela chave Run "MacLookSemBarra").
#   Nao altera arquivos do sistema: so chama ShowWindow na janela da barra. Ao reiniciar o Explorer
#   sem este processo, a barra volta. O restaurar.ps1 encerra este processo e reinicia o Explorer.
$mutex = New-Object Threading.Mutex($false, 'Local\MacLookSemBarra')
if (-not $mutex.WaitOne(0)) { exit }   # ja existe uma copia rodando

Add-Type -Namespace MacLook -Name Barra -MemberDefinition @'
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string t);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
'@

while ($true) {
    foreach ($classe in 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') {
        $h = [IntPtr]::Zero
        while (($h = [MacLook.Barra]::FindWindowEx([IntPtr]::Zero, $h, $classe, $null)) -ne [IntPtr]::Zero) {
            if ([MacLook.Barra]::IsWindowVisible($h)) { [void][MacLook.Barra]::ShowWindow($h, 0) }
        }
    }
    Start-Sleep -Milliseconds 400
}
