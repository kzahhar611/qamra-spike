# Starts the test copy on the build machine, in light and dark, and saves pictures of the screen.
param([string]$Folder, [string]$Shots)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
$here = (Resolve-Path $Folder).Path
New-Item -ItemType Directory -Force $Shots | Out-Null
$Shots = (Resolve-Path $Shots).Path
$env:RUSTYFILES_CONFIG_DIR = "$env:RUNNER_TEMP\rusty"
Copy-Item "$here\data\rusty" $env:RUSTYFILES_CONFIG_DIR -Recurse
$env:RUSTYFILES_MULTI_INSTANCE = '1'
$env:ARGUS_TEST_DATA_ROOT = "$env:RUNNER_TEMP\argus"
Copy-Item "$here\data\argus" $env:ARGUS_TEST_DATA_ROOT -Recurse
$env:QAMRA_TASK_MANAGER = "$here\argus.exe"
$env:QAMRA_TASK_MANAGER_ARGS = '--identifier dev.argus.taskmanager.test.qamra'
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class U {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  public static void Click(int x, int y) { SetCursorPos(x, y); System.Threading.Thread.Sleep(300); mouse_event(2,0,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(4,0,0,0,UIntPtr.Zero); }
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  public struct R { public int L, T, Ri, B; }
  // what the window says is under the pointer: 0 everywhere means that it ignores the mouse
  public static string Hits(IntPtr h) { R r; GetWindowRect(h, out r); int cx = (r.L + r.Ri) / 2, cy = (r.T + r.B) / 2;
    Func<int, int, long> at = (x, y) => (long)SendMessage(h, 0x84, IntPtr.Zero, (IntPtr)((y << 16) | (x & 0xffff)));
    return String.Format("{0}x{1}, title {2}, middle {3}, left edge {4}, bottom edge {5}", r.Ri - r.L, r.B - r.T, at(cx, r.T + 14), at(cx, cy), at(r.L + 3, cy), at(cx, r.B - 3)); }
  public static uint Front() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return p; }
}
"@
$env:RUST_LOG = 'warn'
$env:QAMRA_SETUP = '0'
$files = "$env:RUNNER_TEMP\files"
New-Item -ItemType Directory -Force "$files\صور", "$files\Projects" | Out-Null
'a' | Set-Content "$files\تقرير.txt"; 'b' | Set-Content "$files\report.docx"
function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $i = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($i); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $i.Save("$Shots\$name.png"); $g.Dispose(); $i.Dispose()
}
function Set-Mode($mode) {
  $f = "$env:RUSTYFILES_CONFIG_DIR\settings.toml"
  (Get-Content $f -Raw) -replace '(?m)^theme = .*$', "theme = `"$mode`"" | Set-Content $f
  $f = Get-ChildItem $env:ARGUS_TEST_DATA_ROOT -Recurse -Filter settings.json | Select-Object -First 1 -ExpandProperty FullName
  (Get-Content $f -Raw) -replace '"theme"\s*:\s*"\w+"', "`"theme`": `"$mode`"" | Set-Content $f
}
# Finds a control by its accessible name in a program's windows and clicks its middle.
function Find-Named($process, $name) {
  $root = [System.Windows.Automation.AutomationElement]::RootElement
  $mine = New-Object System.Windows.Automation.PropertyCondition ([System.Windows.Automation.AutomationElement]::ProcessIdProperty), $process.Id
  $named = New-Object System.Windows.Automation.PropertyCondition ([System.Windows.Automation.AutomationElement]::NameProperty), $name
  for ($t = 0; $t -lt 8; $t++) {
    foreach ($w in $root.FindAll('Children', $mine)) { $e = $w.FindFirst('Descendants', $named); if ($e) { return $e } }
    Start-Sleep 1
  }
}
function Find-Now($process, $name) {
  $root = [System.Windows.Automation.AutomationElement]::RootElement
  $mine = New-Object System.Windows.Automation.PropertyCondition ([System.Windows.Automation.AutomationElement]::ProcessIdProperty), $process.Id
  $named = New-Object System.Windows.Automation.PropertyCondition ([System.Windows.Automation.AutomationElement]::NameProperty), $name
  foreach ($w in $root.FindAll('Children', $mine)) { $e = $w.FindFirst('Descendants', $named); if ($e) { return $e } }
}
function Click-Named($process, $name) {
  $e = Find-Named $process $name
  if (-not $e) { "NOT FOUND: $name"; return }
  $r = $e.Current.BoundingRectangle
  [U]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
}
$tasks = 'مدير المهام'; $tools = 'أدوات قمرة'
foreach ($mode in 'light', 'dark') {
  Set-Mode $mode
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$files`"" -PassThru -RedirectStandardError "$Shots\rustyfiles-$mode.log"
  Start-Sleep 10; Shot "files-$mode"
  "rustyfiles $mode running: $(-not $p.HasExited)"
  Click-Named $p $tools; Start-Sleep 2; Shot "tools-$mode"; [System.Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 1
  # the menu of a file: Share and Properties are rows
  [U]::SetCursorPos(690, 243) | Out-Null; Start-Sleep -Milliseconds 300; [U]::mouse_event(8, 0, 0, 0, [UIntPtr]::Zero); [U]::mouse_event(16, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 4; Shot "menu-$mode"
  [System.Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 1
  Click-Named $p $tasks; Start-Sleep 10; Shot "tasks-$mode"
  $a = @(Get-Process argus -ErrorAction SilentlyContinue)
  foreach ($w in $a) { if ($w.MainWindowHandle -ne 0) { "task manager ${mode} under the mouse: $([U]::Hits($w.MainWindowHandle))" } }
  foreach ($tab in @{ n = 'الأداء'; f = 'performance' }, @{ n = 'حول'; f = 'about' }) {
    $e = $null; foreach ($w in $a) { if (-not $e) { $e = Find-Now $w $tab.n } }
    if ($e) { $r = $e.Current.BoundingRectangle; [U]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)) } elseif ($tab.f -eq 'about') { [U]::Click(644, 80) } else { "NOT FOUND: $($tab.n)" }
    Start-Sleep 4; Shot "tasks-$($tab.f)-$mode"
  }
  "first click ${mode}: argus processes $($a.Count), in front: $($a.Id -contains [U]::Front())"
  # a second click with the window minimized: the same window comes back, no second one
  foreach ($w in $a) { if ($w.MainWindowHandle -ne 0) { [void][U]::ShowWindow($w.MainWindowHandle, 6) } }
  Start-Sleep 2; Click-Named $p $tasks; Start-Sleep 5
  $b = @(Get-Process argus -ErrorAction SilentlyContinue)
  "second click ${mode}: argus processes $($b.Count), same: $(($a.Id -join ',') -eq ($b.Id -join ',')), in front: $($b.Id -contains [U]::Front())"
  $b | Stop-Process -Force
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
  Start-Sleep 1
}
# every tool, opened from the files window the way a person does, in light and dark: a tab of it (the recorder has its own window)
function Titles { Get-Process rustyfiles, argus -ErrorAction SilentlyContinue | Out-Null
  $root = [System.Windows.Automation.AutomationElement]::RootElement
  @($root.FindAll('Children', [System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match 'قمرة|Qomra' }) -join ' | ' }
$pages = [ordered]@{ apps = 'البرامج'; cleaning = 'تنظيف المساحة'; unlock = 'فك ملف مقفول'; editor = 'محرر اللقطات'; steps = 'تسجيل الخطوات'; typing = 'تصحيح لغة الكتابة'; look = 'الأيقونات والثيمات' }
$rows = @{ cleaning = 484; apps = 516; unlock = 580; editor = 644; steps = 677; typing = 708; look = 740 }
foreach ($mode in 'light', 'dark') {
  Set-Mode $mode
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$files`"" -PassThru -RedirectStandardError "$Shots\tools-$mode.log"
  Start-Sleep 9
  $edge = Start-Process 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe' -ArgumentList '--headless=new', '--no-first-run', '--remote-debugging-port=0', "--user-data-dir=$env:RUNNER_TEMP\edge-$mode", 'about:blank' -PassThru
  Click-Named $p 'المساعد'; Start-Sleep 5; Shot "page-assistant-$mode"; "assistant ${mode}: $(Titles)"
  [U]::Click(634, 157); Start-Sleep 7; Shot "page-check-$mode"
  [U]::SetCursorPos(600, 500) | Out-Null; [U]::mouse_event(0x800, 0, 0, [uint32]4294966696, [UIntPtr]::Zero); Start-Sleep 2; Shot "page-check-down-$mode"
  if (-not $edge.HasExited) { taskkill /PID $edge.Id /T /F | Out-Null }
  [System.Windows.Forms.SendKeys]::SendWait('^w'); Start-Sleep 1
  foreach ($page in $pages.Keys) {
    Click-Named $p $tools; Start-Sleep 2
    # (the menu's rows have no accessible names: they are clicked where they are drawn on this machine's 1024x768 screen)
    [U]::Click(830, $rows[$page]); Start-Sleep 6; Shot "page-$page-$mode"
    "$page ${mode}: running $(-not $p.HasExited), windows: $(Titles)"
    if ($page -eq 'steps') { [System.Windows.Forms.SendKeys]::SendWait('%{F4}') } else { [System.Windows.Forms.SendKeys]::SendWait('^w') }
    Start-Sleep 1
  }
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
}
# the setup window: its first step, then one step further each time
$env:QAMRA_SETUP = '1'
Set-Mode 'light'
$p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$files`"" -PassThru -RedirectStandardError "$Shots\setup.log"
Start-Sleep 10; Shot 'setup-1'; "setup: $(Titles)"
for ($i = 2; $i -le 7; $i++) {
  $e = Find-Now $p 'كمّل'
  if ($e) { $r = $e.Current.BoundingRectangle; [U]::Click([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)) } else { [U]::Click(960, 666) }
  Start-Sleep 5; Shot "setup-$i"
  # the look step goes on under the edge of the window: the taskbar or the Dock
  if ($i -eq 2) { [U]::SetCursorPos(500, 400) | Out-Null; [U]::mouse_event(0x800, 0, 0, [uint32]4294961296, [UIntPtr]::Zero); Start-Sleep 2; Shot 'setup-2-down' }
}
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
# send an idea or a problem, and support: every state, with a made-up server
$env:QAMRA_SETUP = '0'
function Down { [U]::SetCursorPos(330, 450) | Out-Null; [U]::mouse_event(0x800, 0, 0, [uint32]4294961296, [UIntPtr]::Zero); Start-Sleep 2 }
function Up { [U]::SetCursorPos(330, 450) | Out-Null; [U]::mouse_event(0x800, 0, 0, [uint32]6000, [UIntPtr]::Zero); Start-Sleep 2 }
foreach ($case in @(@('light', 'sent'), @('dark', 'offline'))) {
  $mode = $case[0]; $env:QAMRA_FAKE_REQUESTS = $case[1]; Set-Mode $mode
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList 'rustyfiles:qamra-support' -PassThru -RedirectStandardError "$Shots\support-$mode.log"
  Start-Sleep 9; Shot "page-support-$mode"; Down; Shot "page-support-down-$mode"; "support ${mode}: $(Titles)"
  Stop-Process -Id $p.Id -Force; Start-Sleep 1
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList 'rustyfiles:qamra-feedback' -PassThru -RedirectStandardError "$Shots\feedback-$mode.log"
  Start-Sleep 9; Shot "page-feedback-$mode"; Down; Click-Named $p 'ابعت'; Start-Sleep 2; Shot "page-feedback-empty-$mode"; Up
  Click-Named $p 'مشكلة'; Start-Sleep 2; Shot "page-feedback-problem-$mode"
  # the text box itself: its label has the same name
  [U]::Click(400, 470); Start-Sleep 1; [System.Windows.Forms.SendKeys]::SendWait('The preview stays empty for this file.'); Start-Sleep 1
  Down; Click-Named $p 'ابعت'; Start-Sleep 4; Up; Shot "page-feedback-$($case[1])-$mode"; Down; Shot "page-feedback-down-$mode"
  Stop-Process -Id $p.Id -Force; Start-Sleep 1
}
$env:QAMRA_FAKE_REQUESTS = $null
# advanced search, the update notice and About
$env:QAMRA_SETUP = '0'
'budget 2026: total 1250' | Set-Content "$files\Projects\budget.txt"
$p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$files`"" -PassThru -RedirectStandardError "$Shots\search.log"
Start-Sleep 9; [System.Windows.Forms.SendKeys]::SendWait('^f'); Start-Sleep 1
[System.Windows.Forms.SendKeys]::SendWait('budget{ENTER}'); Start-Sleep 5; Shot 'search-name'
[U]::Click(656, 157); Start-Sleep 6; Shot 'search-inside'
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
$env:RUSTYFILES_FAKE_UPDATE = '1'
$p = Start-Process "$here\rustyfiles.exe" -ArgumentList 'rustyfiles:settings' -PassThru -RedirectStandardError "$Shots\about.log"
Start-Sleep 12; Shot 'update-notice'
[U]::Click(720, 636); Start-Sleep 3; Shot 'about'
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
$env:RUSTYFILES_FAKE_UPDATE = $null
# the file manager's icon: Qomra's folder, and the folder of the icon pack in use, on the taskbar and in the notification area
$set = "$env:RUSTYFILES_CONFIG_DIR\settings.toml"; $keep = Get-Content $set -Raw
Copy-Item "$PSScriptRoot\..\theme\test-packs" "$env:RUSTYFILES_CONFIG_DIR\icon-themes" -Recurse
foreach ($pack in '', 'Qomra Kids', 'Qomra Pharaonic', 'Qomra Business') {
  $name = if ($pack) { ($pack -split ' ')[1].ToLower() } else { 'own' }
  if ($pack) { "icon_theme = `"freedesktop`"`nicon_theme_pack = `"$pack`"`n" + ($keep -replace '(?m)^icon_theme(_pack)? = .*\r?\n', '') | Set-Content $set }
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$files`"" -PassThru -RedirectStandardError "$Shots\icon-$name.log"
  Start-Sleep 8; Shot "icon-$name"
  "icon ${name}: files made: $(@(Get-ChildItem "$env:RUSTYFILES_CONFIG_DIR\app-icon" -Filter *.ico -ErrorAction SilentlyContinue).Count)"
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }; Start-Sleep 1
}
# deleting a file that another program holds: the window names it, closes it, and the delete goes on by itself
$held = "$env:RUNNER_TEMP\held"; New-Item -ItemType Directory -Force $held | Out-Null; 'x' | Set-Content "$held\locked.txt"
$holder = Start-Process pwsh -ArgumentList '-NoProfile', '-Command', "`$f = [IO.File]::Open('$held\locked.txt', 'Open', 'Read', 'None'); Start-Sleep 300" -WindowStyle Hidden -PassThru
$p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$held`"" -PassThru -RedirectStandardError "$Shots\held.log"
Start-Sleep 9; [U]::SetCursorPos(690, 243) | Out-Null
[System.Windows.Forms.SendKeys]::SendWait('^a'); Start-Sleep 1
[System.Windows.Forms.SendKeys]::SendWait('+{F10}'); Start-Sleep 3; Shot 'held-menu'; [System.Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep 1
[System.Windows.Forms.SendKeys]::SendWait('{DEL}'); Start-Sleep 8; Shot 'held-1'
# (its buttons have no accessible names: clicked where they are drawn on this machine's 1024x768 screen)
[U]::Click(458, 485); Start-Sleep 8; Shot 'held-2'
if (-not $holder.HasExited) { [U]::Click(458, 485); Start-Sleep 5 }; Shot 'held-3'
"held file: holder ended $($holder.HasExited), file deleted $(-not (Test-Path "$held\locked.txt"))"
if (-not $holder.HasExited) { Stop-Process -Id $holder.Id -Force }; if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
# a program with a window that refuses to close: Qomra says that it is waiting, then offers to force it
'x' | Set-Content "$held\open.txt"
$form = "Add-Type -AssemblyName System.Windows.Forms; `$h = [IO.File]::Open('$held\open.txt', 'Open', 'Read', 'None'); `$w = New-Object System.Windows.Forms.Form; `$w.Text = 'Holder'; `$w.StartPosition = 'Manual'; `$w.Location = '0,560'; `$w.Size = '260,120'; `$w.Add_FormClosing({ `$_.Cancel = `$true }); [System.Windows.Forms.Application]::Run(`$w)"
$holder = Start-Process pwsh -ArgumentList '-NoProfile', '-WindowStyle', 'Hidden', '-EncodedCommand', ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($form))) -PassThru
Start-Sleep 5
$p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$held`"" -PassThru -RedirectStandardError "$Shots\waiting.log"
Start-Sleep 9; [U]::SetCursorPos(690, 243) | Out-Null
[System.Windows.Forms.SendKeys]::SendWait('^a'); Start-Sleep 1; [System.Windows.Forms.SendKeys]::SendWait('{DEL}'); Start-Sleep 8; Shot 'waiting-1'
[U]::Click(458, 485); Start-Sleep 2; Shot 'waiting-2'; Start-Sleep 7; Shot 'waiting-3'
"waiting: holder still open $(-not $holder.HasExited)"
if (-not $holder.HasExited) { Stop-Process -Id $holder.Id -Force }; if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
# the Dock's settings, in English and in Arabic
foreach ($l in 'en', 'ar') {
  $keep -replace '(?m)^language = .*$', "language = `"$l`"" | Set-Content $set
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList '--settings=dock' -PassThru -RedirectStandardError "$Shots\dock-settings-$l.log"
  Start-Sleep 9; Shot "dock-settings-$l"
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }; Start-Sleep 1
}
Set-Content $set $keep
# the Dock on, and then its program killed the hard way: Windows' taskbar must come back by itself
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class T {
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string n);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  public static string Bars() { string s = ""; IntPtr h = IntPtr.Zero;
    while ((h = FindWindowEx(IntPtr.Zero, h, "Shell_TrayWnd", null)) != IntPtr.Zero) { uint p; GetWindowThreadProcessId(h, out p);
      s += System.Diagnostics.Process.GetProcessById((int)p).ProcessName + (IsWindowVisible(h) ? ":visible " : ":hidden "); }
    return s; }
}
"@
Set-Mode 'light'
# (the Dock: scripts/install-test.ps1)
