# MacLook - papel de parede "flor do Windows 11 escura" em alta resolucao.
#   Parte da imagem oficial do Windows (%WINDIR%\Web\Wallpaper\Windows\img19.jpg, 3840x2400, so leitura)
#   e copia o tom de uma versao preta de referencia por casamento de histograma.
#   O tom de referencia vem de config\wallpaper-tom.txt (so o histograma, 4096 niveis), ou de uma imagem
#   passada em -Referencia. Resultado: imagem nova em <pasta do MacLook>\wallpaper (nao altera nada do sistema).
param(
    [string]$Fonte      = '',
    [string]$Referencia = '',
    [string]$Tom        = '',
    [string]$Destino    = ''
)
. "$PSScriptRoot\comum.ps1"
if (-not $Fonte) {
    $Fonte = @("$env:WINDIR\Web\Wallpaper\Windows\img19.jpg", "$env:WINDIR\Web\Wallpaper\Windows\img0.jpg") | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $Tom)     { $Tom = "$Global:MacLookRoot\config\wallpaper-tom.txt" }
if (-not $Destino) { $Destino = "$Global:MacLookRoot\wallpaper\windows-escuro-4k.jpg" }
if (-not $Fonte -or -not (Test-Path $Fonte)) { Write-MacLog 'Imagem da flor do Windows nao encontrada; papel de parede mantido' 'AVISO'; return }
New-Item -ItemType Directory -Force (Split-Path $Destino) | Out-Null

Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing @'
using System; using System.IO; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class MacBloom {
  const int N = 4096;
  static byte[] Ler(Bitmap b, out int stride) {
    var d = b.LockBits(new Rectangle(0,0,b.Width,b.Height), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
    stride = d.Stride; var px = new byte[stride*b.Height]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d); return px;
  }
  // tom da fonte: pesa mais o azul (a flor original e azul) para manter o detalhe das dobras
  static double TomFonte(byte bl, byte g, byte r) { return 0.15*r + 0.25*g + 0.60*bl; }
  static double TomRef(byte bl, byte g, byte r)   { return 0.2126*r + 0.7152*g + 0.0722*bl; }
  static double[] Cdf(double[] h) { var c = new double[N]; double s = 0, t = 0; foreach (var v in h) t += v;
    for (int i = 0; i < N; i++) { s += h[i]; c[i] = s / t; } return c; }
  // histograma de tom de uma imagem de referencia
  public static double[] HistRef(string refe) {
    var hr = new double[N];
    using (var br = new Bitmap(refe)) {
      int sr; var pr = Ler(br, out sr);
      for (int y = 0; y < br.Height; y++) for (int x = 0; x < br.Width; x++) { int o = y*sr + x*3;
        hr[Math.Min(N-1,(int)(TomRef(pr[o],pr[o+1],pr[o+2])*N/256.0))]++; }
    }
    return hr;
  }
  public static void SalvarTom(string refe, string arquivo) {
    var hr = HistRef(refe); var linhas = new string[N];
    for (int i = 0; i < N; i++) linhas[i] = ((long)hr[i]).ToString();
    File.WriteAllLines(arquivo, linhas);
  }
  public static double[] LerTom(string arquivo) {
    var l = File.ReadAllLines(arquivo); var hr = new double[N];
    for (int i = 0; i < N && i < l.Length; i++) hr[i] = double.Parse(l[i].Trim());
    return hr;
  }
  public static void Run(string fonte, double[] hr, string destino) {
    using (var bf = new Bitmap(fonte)) {
      int sf; var pf = Ler(bf, out sf);
      int W = bf.Width, H = bf.Height;
      var hf = new double[N]; var tom = new float[W*H];
      for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { int o = y*sf + x*3;
        double v = TomFonte(pf[o], pf[o+1], pf[o+2]); tom[y*W+x] = (float)v; hf[Math.Min(N-1,(int)(v*N/256.0))]++; }
      var cf = Cdf(hf); var cr = Cdf(hr);
      // mapa: para cada nivel da fonte, o nivel da referencia com a mesma posicao acumulada
      var mapa = new double[N]; int j = 0;
      for (int i = 0; i < N; i++) { while (j < N-1 && cr[j] < cf[i]) j++; mapa[i] = (j + 0.5) * 256.0 / N; }
      var rnd = new Random(7);
      using (var outb = new Bitmap(W, H, PixelFormat.Format24bppRgb)) {
        var d = outb.LockBits(new Rectangle(0,0,W,H), ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);
        var po = new byte[d.Stride*H];
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
          double t = tom[y*W+x] * N / 256.0; int a = Math.Min(N-2, (int)t); double f = t - a;
          double v = mapa[a]*(1-f) + mapa[a+1]*f;
          v += (rnd.NextDouble() - rnd.NextDouble()) * 0.6;   // dither: evita faixas no degrade escuro
          byte g = (byte)Math.Max(0, Math.Min(255, Math.Round(v)));
          int o = y*d.Stride + x*3; po[o] = g; po[o+1] = g; po[o+2] = g;
        }
        Marshal.Copy(po, 0, d.Scan0, po.Length); outb.UnlockBits(d);
        var enc = Array.Find(ImageCodecInfo.GetImageEncoders(), e => e.MimeType == "image/jpeg");
        var ps = new EncoderParameters(1); ps.Param[0] = new EncoderParameter(Encoder.Quality, 97L);
        outb.Save(destino, enc, ps);
      }
    }
  }
}
'@ -ErrorAction SilentlyContinue

if ($Referencia -and (Test-Path $Referencia)) { $hr = [MacBloom]::HistRef($Referencia); $origemTom = $Referencia }
elseif (Test-Path $Tom) { $hr = [MacBloom]::LerTom($Tom); $origemTom = $Tom }
else { Write-MacLog "Tom de referencia nao encontrado ($Tom); papel de parede mantido" 'AVISO'; return }
[MacBloom]::Run($Fonte, $hr, $Destino)
Write-MacLog "Papel de parede escuro gerado: $Destino (a partir de $Fonte, tom de $origemTom)" 'OK'
