# Diagnostic only: every program Windows starts, as a standard account can
# read it, one JSON line each. A program that ends within the poll is missed.
param([string]$Out)
$query = "SELECT * FROM __InstanceCreationEvent WITHIN 0.1 WHERE TargetInstance ISA 'Win32_Process'"
$watch = New-Object System.Management.ManagementEventWatcher $query
$utf8 = New-Object System.Text.UTF8Encoding $false
[IO.File]::AppendAllText($Out, "{`"at`":`"$([DateTime]::UtcNow.ToString('o'))`",`"name`":`"trace started`"}`n", $utf8)
while ($true) {
  try {
    $p = $watch.WaitForNextEvent().TargetInstance
    $line = [ordered]@{ at = [DateTime]::UtcNow.ToString('o'); pid = $p.ProcessId; parent = $p.ParentProcessId; name = $p.Name; path = $p.ExecutablePath; line = $p.CommandLine } | ConvertTo-Json -Compress
    [IO.File]::AppendAllText($Out, $line + "`n", $utf8)
  } catch { [IO.File]::AppendAllText($Out, "{`"name`":`"trace error`"}`n", $utf8); Start-Sleep -Milliseconds 200 }
}
