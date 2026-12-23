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
$env:QAMRA_TASK_MANAGER_ARGS = '--test --identifier dev.argus.taskmanager.test.qamra'
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class U {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  public static void Click(int x, int y) { SetCursorPos(x, y); System.Threading.Thread.Sleep(300); mouse_event(2,0,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(60); mouse_event(4,0,0,0,UIntPtr.Zero); }
  public static uint Front() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return p; }
}
"@
$env:RUST_LOG = 'warn'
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
  Click-Named $p $tasks; Start-Sleep 10; Shot "tasks-$mode"
  $a = @(Get-Process argus -ErrorAction SilentlyContinue)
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
# every page Qamra adds, opened by its saved name, in light and dark
foreach ($mode in 'light', 'dark') {
  Set-Mode $mode
  foreach ($page in 'assistant', 'apps', 'cleaning', 'unlock', 'editor', 'steps', 'typing', 'look') {
    $p = Start-Process "$here\rustyfiles.exe" -ArgumentList "rustyfiles:qamra-$page" -PassThru -RedirectStandardError "$Shots\page-$page-$mode.log"
    Start-Sleep 9; Shot "page-$page-$mode"
    "page $page ${mode}: running $(-not $p.HasExited)"
    if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
  }
}
