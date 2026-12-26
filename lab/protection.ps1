# Diagnostic only: what Windows' own protection says, read as this account.
param([string]$Out, [string]$Since)
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
$from = if ($Since) { [DateTime]::Parse($Since, $null, 'RoundtripKind').ToLocalTime() } else { (Get-Date).AddHours(-1) }
function Read-Part($name, $body) { try { $value = & $body; if ($null -eq $value) { 'none' } else { $value } } catch { "not readable: $($_.Exception.Message)" } }
function Read-Events($log, $ids) {
  $filter = @{ LogName = $log; StartTime = $from }
  if ($ids) { $filter.Id = $ids }
  try { @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop | Sort-Object TimeCreated | ForEach-Object { [ordered]@{ at = $_.TimeCreated.ToUniversalTime().ToString('o'); id = $_.Id; level = $_.LevelDisplayName; message = ("$($_.Message)" -replace '\s+', ' ').Substring(0, [Math]::Min(700, ("$($_.Message)" -replace '\s+', ' ').Length)) } }) }
  catch { "$($_.Exception.Message)" }
}
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$report = [ordered]@{
  readAt = [DateTime]::UtcNow.ToString('o')
  eventsSince = $from.ToUniversalTime().ToString('o')
  windows = Read-Part 'os' { (Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber, OSArchitecture) }
  administrator = (New-Object Security.Principal.WindowsPrincipal $identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  inAdministratorsGroup = [bool]($identity.Groups | Where-Object { $_.Value -eq 'S-1-5-32-544' })
  products = Read-Part 'products' { @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct | Select-Object displayName, productState) }
  status = Read-Part 'status' { Get-MpComputerStatus | Select-Object AMRunningMode, AMProductVersion, AMEngineVersion, AntivirusSignatureVersion, AntivirusSignatureLastUpdated, RealTimeProtectionEnabled, BehaviorMonitorEnabled, IoavProtectionEnabled, OnAccessProtectionEnabled, AntivirusEnabled, NISEnabled, IsTamperProtected, SmartAppControlState }
  preference = Read-Part 'preference' { Get-MpPreference | Select-Object MAPSReporting, SubmitSamplesConsent, PUAProtection, CloudBlockLevel, DisableRealtimeMonitoring, DisableBehaviorMonitoring, DisableScriptScanning, ExclusionPath, ExclusionProcess, AttackSurfaceReductionRules_Ids }
  detections = Read-Part 'detections' { @(Get-MpThreatDetection | Select-Object ThreatID, InitialDetectionTime, ProcessName, ActionSuccess, Resources) }
  threats = Read-Part 'threats' { @(Get-MpThreat | Select-Object ThreatID, ThreatName, SeverityID, IsActive, Resources) }
  defenderEvents = Read-Events 'Microsoft-Windows-Windows Defender/Operational' $null
  codeIntegrity = Read-Events 'Microsoft-Windows-CodeIntegrity/Operational' @(3033, 3034, 3076, 3077, 3089)
  scriptBlockWarnings = Read-Events 'Microsoft-Windows-PowerShell/Operational' @(4104)
  installed = Read-Part 'installed' { @(Get-ChildItem -Recurse -File (Join-Path $env:LOCALAPPDATA 'Programs\infinitary') -Include *.exe, *.node -ErrorAction SilentlyContinue | ForEach-Object { [ordered]@{ file = $_.FullName.Replace($env:LOCALAPPDATA, '%LOCALAPPDATA%'); bytes = $_.Length; signature = "$((Get-AuthenticodeSignature $_.FullName).Status)" } }) }
}
$json = $report | ConvertTo-Json -Depth 6
[IO.File]::WriteAllText($Out, $json, (New-Object System.Text.UTF8Encoding $false))
$report.status | Out-String | Write-Host
$report.products | Out-String | Write-Host
Write-Host "administrator: $($report.administrator), in Administrators: $($report.inAdministratorsGroup)"
Write-Host "detections: $($report.detections | ConvertTo-Json -Compress -Depth 4)"
