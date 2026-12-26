# Diagnostic only: the industry's harmless test file, to show this machine's
# protection does stop what it knows. Built from halves, so no file here holds it.
param([string]$Out)
$halves = @('X5O!P%@AP[4\PZX54(P^)7CC)7}$', 'EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*')
$file = Join-Path $env:RUNNER_TEMP 'protection-control.com'
$said = @()
try { [IO.File]::WriteAllText($file, ($halves -join '')); $said += 'written' } catch { $said += "write refused: $($_.Exception.Message)" }
foreach ($try in 1..20) {
  Start-Sleep -Seconds 2
  try { $null = [IO.File]::ReadAllText($file); $readable = $true } catch { $readable = $false; $why = $_.Exception.Message }
  if (-not $readable) { $said += "not readable after $($try * 2) s: $why"; break }
}
if ($readable) { $said += 'still readable after 40 s' }
$said | Tee-Object -FilePath $Out
exit 0
