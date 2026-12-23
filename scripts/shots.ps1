# Starts the test copy on the build machine, in light and dark, and saves pictures of the screen.
param([string]$Folder, [string]$Shots)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$here = (Resolve-Path $Folder).Path
New-Item -ItemType Directory -Force $Shots | Out-Null
$Shots = (Resolve-Path $Shots).Path
$env:RUSTYFILES_CONFIG_DIR = "$env:RUNNER_TEMP\rusty"
Copy-Item "$here\data\rusty" $env:RUSTYFILES_CONFIG_DIR -Recurse
$env:RUSTYFILES_MULTI_INSTANCE = '1'
$env:ARGUS_TEST_DATA_ROOT = "$env:RUNNER_TEMP\argus"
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
foreach ($mode in 'light', 'dark') {
  $f = "$env:RUSTYFILES_CONFIG_DIR\settings.toml"
  (Get-Content $f -Raw) -replace '(?m)^theme = .*$', "theme = `"$mode`"" | Set-Content $f
  $p = Start-Process "$here\rustyfiles.exe" -ArgumentList "`"$files`"" -PassThru -RedirectStandardError "$Shots\rustyfiles-$mode.log"
  Start-Sleep 12; Shot "files-$mode"
  "rustyfiles $mode running: $(-not $p.HasExited)"
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
}
$p = Start-Process "$here\argus.exe" -ArgumentList '--test --identifier dev.argus.taskmanager.test.qamra' -PassThru -RedirectStandardError "$Shots\argus.log"
Start-Sleep 15; Shot 'tasks'
"argus running: $(-not $p.HasExited)"
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Get-ChildItem "$env:RUNNER_TEMP\argus" -Recurse -File -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName
