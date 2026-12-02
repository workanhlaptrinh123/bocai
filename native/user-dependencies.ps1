function Initialize-UserDependencies {
  $dependencies = Join-Path $env:LOCALAPPDATA 'MemberInstaller\dependencies'
  New-Item -ItemType Directory -Path $dependencies -Force | Out-Null
  $nodeReady = $false
  if (Get-Command node -ErrorAction SilentlyContinue) {
    & node -e 'const parts=process.versions.node.split(".").map(Number); process.exit((parts[0]===24 && parts[1]>=16) || parts[0]>26 || (parts[0]===26 && parts[1]>=1) ? 0 : 1)' *> $null
    $nodeReady = $LASTEXITCODE -eq 0
  }
  if (-not $nodeReady) {
    $architecture = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } elseif ($env:PROCESSOR_ARCHITECTURE -eq 'AMD64') { 'x64' } else { throw 'Only Windows x64/ARM64 is supported.' }
    $archiveName = "node-v24.21.0-win-$architecture.zip"
    $nodeDirectory = Join-Path $dependencies "node-v24.21.0-win-$architecture"
    if (-not (Test-Path (Join-Path $nodeDirectory 'node.exe'))) {
      $archive = Join-Path $dependencies $archiveName
      Invoke-WebRequest -UseBasicParsing -Uri "https://nodejs.org/dist/v24.21.0/$archiveName" -OutFile $archive
      $sums = (Invoke-WebRequest -UseBasicParsing -Uri 'https://nodejs.org/dist/v24.21.0/SHASUMS256.txt').Content
      $expected = [regex]::Match($sums, "(?m)^([a-f0-9]{64})\s+$([regex]::Escape($archiveName))\r?$")
      if (-not $expected.Success -or (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected.Groups[1].Value) { throw 'Portable Node checksum verification failed.' }
      Expand-Archive -LiteralPath $archive -DestinationPath $dependencies -Force
      Remove-Item -LiteralPath $archive
    }
    $env:Path = $nodeDirectory + ';' + $env:Path
  }
  $pythonCandidates = @()
  $pythonCommand = Get-Command python -ErrorAction SilentlyContinue
  if ($pythonCommand -and $pythonCommand.Source -notlike '*\WindowsApps\*') { $pythonCandidates += $pythonCommand.Source }
  $pythonCandidates += @(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Programs\Python\*\python.exe') -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)
  $pythonCandidates += Join-Path $dependencies 'python313\python.exe'
  $pythonExecutable = $null
  foreach ($candidate in $pythonCandidates) {
    if (-not (Test-Path -LiteralPath $candidate)) { continue }
    & $candidate -c 'import json,sqlite3,sys; sys.exit(0 if sys.version_info >= (3,10) else 1)' *> $null
    if ($LASTEXITCODE -eq 0) { $pythonExecutable = $candidate; break }
  }
  if (-not $pythonExecutable) {
    $installer = Join-Path $dependencies 'python-3.13.16-amd64.exe'
    Invoke-WebRequest -UseBasicParsing -Uri 'https://www.python.org/ftp/python/3.13.16/python-3.13.16-amd64.exe' -OutFile $installer
    $signature = Get-AuthenticodeSignature -FilePath $installer
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notlike '*Python Software Foundation*') { throw 'Python installer signature verification failed.' }
    $pythonDirectory = Join-Path $dependencies 'python313'
    $process = Start-Process -FilePath $installer -ArgumentList @('/quiet','InstallAllUsers=0','PrependPath=0','Include_test=0',"TargetDir=`"$pythonDirectory`"") -Wait -PassThru
    if ($process.ExitCode -notin @(0,3010)) { throw 'Python user installation failed.' }
    $pythonExecutable = Join-Path $pythonDirectory 'python.exe'
    Remove-Item -LiteralPath $installer
  }
  $env:Path = (Split-Path -Parent $pythonExecutable) + ';' + $env:Path
  & python -c 'import json,sqlite3' *> $null
  if ($LASTEXITCODE -ne 0) { throw 'Python dependency verification failed.' }
  if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue) -and (Get-Command winget -ErrorAction SilentlyContinue)) {
    & winget install --id Gyan.FFmpeg.Shared --exact --scope user --source winget --silent --accept-package-agreements --accept-source-agreements *> $null
    $env:Path += ';' + [Environment]::GetEnvironmentVariable('Path','User')
  }
}
