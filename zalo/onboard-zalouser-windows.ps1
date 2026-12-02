[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$Root,
  [Parameter(Mandatory=$true)][string]$TelegramAccount,
  [Parameter(Mandatory=$true)][string]$OwnerId,
  [Parameter(Mandatory=$true)][string]$ConfigureScript,
  [Parameter(Mandatory=$true)][string]$QrScript
)
$ErrorActionPreference = 'Stop'
$env:OPENCLAW_STATE_DIR = $Root
$env:OPENCLAW_CONFIG_PATH = Join-Path $Root 'openclaw.json'
if (Test-Path -LiteralPath (Join-Path $Root 'installer-instance.json')) {
  $instance = Get-Content -LiteralPath (Join-Path $Root 'installer-instance.json') -Raw | ConvertFrom-Json
  . (Join-Path $Root 'windows-instance.ps1')
  Set-OpenClawInstanceEnvironment -Root $Root -InstanceProfile $instance.profile -CliEntry $instance.cli_entry
}
if (-not $env:OPENCLAW_CLI_ENTRY) {
  $npmRoot = (& npm root --global | Out-String).Trim()
  if ($LASTEXITCODE -ne 0) { throw 'Unable to locate the OpenClaw CLI.' }
  $env:OPENCLAW_CLI_ENTRY = Join-Path $npmRoot 'openclaw\openclaw.mjs'
}
if (-not (Test-Path $env:OPENCLAW_CLI_ENTRY)) { throw 'OpenClaw CLI entrypoint was not found.' }
function openclaw { & node $env:OPENCLAW_CLI_ENTRY @args; $global:LASTEXITCODE = $LASTEXITCODE }
if (Test-Path (Join-Path $Root 'user-gateway.ps1')) {
  . (Join-Path $Root 'user-gateway.ps1')
  function openclaw { Invoke-InstanceCli -Root $Root -CliEntry $env:OPENCLAW_CLI_ENTRY @args; $global:LASTEXITCODE = $LASTEXITCODE }
}
if (-not (Test-Path (Join-Path $Root 'openclaw.json'))) { throw 'OpenClaw config was not found.' }
if ($OwnerId -notmatch '^[1-9][0-9]*$') { throw 'QR owner ID must be numeric.' }
$configPath = Join-Path $Root 'openclaw.json'
$backupPath = "$configPath.before-zalo-$(Get-Date -Format yyyyMMddHHmmss)"
Copy-Item $configPath $backupPath
$coreVersion = (& openclaw --version | Select-String -Pattern '([0-9]+\.[0-9]+\.[0-9]+)' | ForEach-Object { $_.Matches[0].Value } | Select-Object -First 1)
if (-not $coreVersion) { throw 'Unable to determine OpenClaw version.' }
$pluginInfo = $null
try { $pluginInfo = (& openclaw plugins info zalouser --json 2>$null | ConvertFrom-Json) } catch { $pluginInfo = $null }
$installed = $pluginInfo -and $pluginInfo.plugin -and $pluginInfo.plugin.status -eq 'loaded'
if (-not $installed) {
  & openclaw plugins install --pin "@openclaw/zalouser@$coreVersion"
  if ($LASTEXITCODE -ne 0) { throw 'Zalo plugin installation failed.' }
}
& openclaw plugins enable zalouser
if ($LASTEXITCODE -ne 0) { throw 'Zalo plugin enable failed.' }
& openclaw plugins doctor | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Zalo plugin doctor failed.' }
& openclaw gateway stop *> $null
$env:OPENCLAW_CONFIG_PATH = $configPath
& python $ConfigureScript --root $Root --open-groups 1
if ($LASTEXITCODE -ne 0) { throw 'Zalo configuration validation failed.' }
& openclaw gateway start *> $null
if ($LASTEXITCODE -ne 0) { throw 'OpenClaw gateway start failed.' }
Start-Sleep -Seconds 5
& openclaw config validate --json | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'OpenClaw configuration is invalid after Zalo setup.' }
& openclaw channels status --probe
if ($LASTEXITCODE -ne 0) { throw 'Zalo channel health check failed.' }
$env:OPENCLAW_STATE_DIR = $Root
& node $QrScript --target $OwnerId --account default --telegram-account $TelegramAccount --apply
if ($LASTEXITCODE -ne 0) { throw 'Zalo QR delivery or login failed.' }
Write-Host "WINDOWS ZALO INSTALL COMPLETE: QR sent to Telegram owner $OwnerId"
