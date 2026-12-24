# Pictures of an installed copy for the site and the guide: every main screen in Arabic and English, light and dark, with made-up files.
param([string]$Setup, [string]$Out)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
New-Item -ItemType Directory -Force $Out | Out-Null; $Out = (Resolve-Path $Out).Path
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { "resolution: $_" }
Start-Sleep 3; "screen: $([System.Windows.Forms.SystemInformation]::PrimaryMonitorSize)"
$env:QAMRA_SETUP = '0'
# (the typing page needs two keyboard languages)
$languages = New-WinUserLanguageList 'en-US'; $languages.Add('ar-EG'); Set-WinUserLanguageList $languages -Force
Start-Process $Setup -ArgumentList '/S', '/LANG=1025' -Wait
$app = "$env:LOCALAPPDATA\Programs\Qomra"; $rusty = "$env:APPDATA\Qomra\settings.toml"; $argus = "$env:APPDATA\app.qomra.taskmanager\settings.json"
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class W {
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Ri, B; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int t, bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out R r, int s);
}
"@
[void][W]::SetProcessDPIAware()
function Demo($lang) {
  $d = if ($lang -eq 'ar') { 'C:\قمرة\المشاريع' } else { 'C:\Qomra\Projects' }
  if (Test-Path $d) { return $d }
  $folders = if ($lang -eq 'ar') { 'الأرشيف', 'ملفات الهوية', 'فواتير 2026', 'الموقع' } else { 'Archive', 'Brand files', 'Invoices 2026', 'Website' }
  $k = 0; foreach ($f in $folders) { $k++; (New-Item -ItemType Directory -Force "$d\$f").LastWriteTime = (Get-Date).AddHours(-19 * $k * $k) }
  $names = if ($lang -eq 'ar') { 'ميزانية الربع الأخير.xlsx', 'عرض المبيعات.pptx', 'صورة الفريق.jpg', 'خطة الإطلاق.docx' } else { 'Q4 budget.xlsx', 'Sales deck.pptx', 'Team photo.jpg', 'Launch plan.docx' }
  $i = 0
  foreach ($n in $names + @('cover-art.psd', 'launch-trailer.mp4', 'pitch-deck.pdf', 'roadmap.md', 'fonts.zip')) {
    $i++; $s = [System.IO.File]::Create("$d\$n"); $s.SetLength((80, 5200, 5300, 240, 20600, 44000, 2900, 6, 3400)[$i - 1] * 1024); $s.Close()
    (Get-Item "$d\$n").LastWriteTime = (Get-Date).AddHours(-7 * $i * $i)
  }
  return $d
}
function Configure($lang, $mode) {
  $l = if ($lang -eq 'ar') { 'ar-SA' } else { 'en-US' }
  $t = (Get-Content $rusty -Raw) -replace '(?m)^language = .*$', "language = `"$lang`"" -replace '(?m)^theme = .*$', "theme = `"$mode`""
  [System.IO.File]::WriteAllText($rusty, $t)
  $t = (Get-Content $argus -Raw) -replace '"theme"\s*:\s*"\w+"', "`"theme`": `"$mode`"" -replace '"language"\s*:\s*"[\w-]+"', "`"language`": `"$l`""
  # (the pictures show the task manager's pages, not its welcome)
  if ($t -notmatch '"onboarding"') { $t = $t -replace '^\s*\{', '{ "onboarding": 2,' }
  [System.IO.File]::WriteAllText($argus, $t)
}
function Snap($process, $name, $w, $h) {
  $handle = [IntPtr]::Zero
  for ($i = 0; $i -lt 40 -and $handle -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 500; $p = Get-Process $process -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1; if ($p) { $handle = $p.MainWindowHandle } }
  if ($handle -eq [IntPtr]::Zero) { "NO WINDOW: $name"; return }
  [void][W]::ShowWindow($handle, 1); [void][W]::MoveWindow($handle, 60, 20, $w, $h, $true); [void][W]::SetForegroundWindow($handle); [void][W]::SetCursorPos(1915, 1000); Start-Sleep 6
  $r = New-Object W+R; [void][W]::DwmGetWindowAttribute($handle, 9, [ref]$r, 16)
  if ($r.Ri - $r.L -lt 50 -or $r.B - $r.T -lt 50) { "NO SIZE: $name"; return }
  $i = New-Object System.Drawing.Bitmap ($r.Ri - $r.L), ($r.B - $r.T); $g = [System.Drawing.Graphics]::FromImage($i)
  $g.CopyFromScreen($r.L, $r.T, 0, 0, $i.Size); $i.Save("$Out\$name.png"); "$name $($i.Width)x$($i.Height)"; $g.Dispose(); $i.Dispose()
}
function End-All { Get-Process rustyfiles, rustyfiles-shellguard, argus -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1 }
$pages = 'cleaning', 'apps', 'unlock', 'assistant', 'look', 'typing', 'editor', 'support'
foreach ($lang in 'ar', 'en') { $d = Demo $lang; foreach ($mode in 'light', 'dark') {
  End-All; Configure $lang $mode
  Start-Process "$app\rustyfiles.exe" -ArgumentList "`"$d`""; Snap 'rustyfiles' "files-$lang-$mode" 1500 860
  Start-Process "$app\argus.exe"; Snap 'argus' "tasks-$lang-$mode" 1600 960
  End-All
  foreach ($page in $pages) { if ($mode -eq 'light' -or $page -in 'cleaning', 'apps', 'look') {
    Start-Process "$app\rustyfiles.exe" -ArgumentList "rustyfiles:qamra-$page"; Snap 'rustyfiles' "$page-$lang-$mode" 1500 900; End-All } }
} }
