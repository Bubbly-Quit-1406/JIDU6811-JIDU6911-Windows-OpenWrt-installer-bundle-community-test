
# JIDU6811 OpenWrt installer for this Windows PC
# Uses the existing locally inspected idu-unlock project. Stock backup is skipped.
# This file does not change the JIDU LAN IP or the PC's permanent network settings.
# It contains no user passwords or private keys. The router admin password is requested only when needed.
$ErrorActionPreference = 'Stop'
$Model = '6811'
$RouterFamily = '6j11'
$PackageRoot = $PSScriptRoot
$Repo = Join-Path $PackageRoot 'idu-unlock'
$ExpectedRelease = 'fw-2026.10'
$KeyPath = Join-Path $PackageRoot 'keys\idu_rsa'

function Stop-Install([string]$Message) {
    Write-Host ''
    Write-Host "STOP: $Message" -ForegroundColor Red
    exit 1
}

Write-Host "JIDU$Model OpenWrt installer" -ForegroundColor Cyan
Write-Host "Package folder: $PackageRoot" -ForegroundColor DarkGray
Write-Host 'Stock backup is intentionally skipped, as requested.'
Write-Host 'If flashing fails, restoring stock may require UART repair. You said you do not have a UART adapter.'
Write-Host 'Keep the PC directly wired to this one JIDU and turn Wi-Fi off during the flash.'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $argList = "-NoProfile -NoExit -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList }
    catch { Stop-Install 'Windows did not grant administrator access. Right-click PowerShell and choose Run as administrator, then start this file again.' }
    exit 0
}
$WorkTemp = Join-Path $PackageRoot 'temp'
New-Item -ItemType Directory -Path $WorkTemp -Force | Out-Null
$env:TEMP = $WorkTemp
$env:TMP = $WorkTemp
# Do not inherit any credentials or target settings from Windows environment variables.
# These are process-only values for this installer and its child tools.
$env:PASSWORD = ''
$env:KEY = ''
$env:ROUTER = ''
$env:ADDRESS = ''
$OpenSshDir = Join-Path $PackageRoot 'tools\openssh'
foreach ($sshExe in @('ssh.exe','scp.exe','ssh-keygen.exe')) {
    $sshPath = Join-Path $OpenSshDir $sshExe
    $sig = Get-AuthenticodeSignature -FilePath $sshPath
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Microsoft Windows|Microsoft Corporation') {
        Stop-Install "Bundled Microsoft OpenSSH signature check failed: $sshExe"
    }
}
$env:PATH = "$OpenSshDir;$env:PATH"
if (-not [Environment]::Is64BitOperatingSystem) { Stop-Install 'This package needs 64-bit Windows.' }
$RuntimeDir = Join-Path $PackageRoot 'tools\python'
$RuntimePython = Join-Path $RuntimeDir 'python.exe'
if (-not (Test-Path -LiteralPath $RuntimePython)) {
    $downloadDir = Join-Path $PackageRoot 'tools\downloads'
    New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null
    $pythonSetup = Join-Path $downloadDir 'python-3.13.17-amd64.exe'
    if (-not (Test-Path -LiteralPath $pythonSetup)) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Write-Host 'Downloading official Python into this package folder...' -ForegroundColor Cyan
        try { Invoke-WebRequest -Uri 'https://www.python.org/ftp/python/3.13.17/python-3.13.17-amd64.exe' -OutFile $pythonSetup -UseBasicParsing }
        catch { Stop-Install "Python download failed: $($_.Exception.Message). No router changes were made." }
    }
    $signature = Get-AuthenticodeSignature -FilePath $pythonSetup
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'Python Software Foundation') {
        Stop-Install 'Python installer signature check failed; it will not be run.'
    }
    New-Item -ItemType Directory -Path $RuntimeDir -Force | Out-Null
    $setupArgs = "/quiet InstallAllUsers=0 TargetDir=`"$RuntimeDir`" Include_pip=1 Include_launcher=0 Include_test=0 Include_doc=0 Include_tcltk=0 PrependPath=0 Shortcuts=0 AssociateFiles=0"
    Write-Host 'Installing Python inside the package folder...' -ForegroundColor Cyan
    $setup = Start-Process -FilePath $pythonSetup -ArgumentList $setupArgs -Wait -PassThru
    if ($setup.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $RuntimePython)) { Stop-Install 'Python setup failed. No router was changed.' }
}
$env:PATH = "$RuntimeDir;$env:PATH"
$venvConfig = Join-Path $Repo '.venv\pyvenv.cfg'
if (Test-Path -LiteralPath $venvConfig) {
    $homeLine = Get-Content -LiteralPath $venvConfig | Where-Object { $_ -match '^home\s*=' } | Select-Object -First 1
    if ($homeLine -and $homeLine -notlike "*$(Split-Path $RuntimePython)*") { Remove-Item -LiteralPath (Join-Path $Repo '.venv') -Recurse -Force }
}
if (-not (Test-Path -LiteralPath $Repo)) {
    Stop-Install "Expected existing installer folder was not found: $Repo. No router changes were made."
}
$BackupTool = Join-Path $Repo 'flash.ps1'
$FirmwareTool = Join-Path $Repo 'firmware\fwflash.ps1'
$ManifestPath = Join-Path $Repo 'firmware\manifest.json'
$OnRouter = Join-Path $Repo 'firmware\onrouter\6j11.sh'
$PythonTool = Join-Path $Repo 'idu.py'
$Requirements = Join-Path $Repo 'requirements.txt'
foreach ($file in @($BackupTool,$FirmwareTool,$ManifestPath,$OnRouter,$PythonTool,$Requirements)) {
    if (-not (Test-Path -LiteralPath $file)) { Stop-Install "A required file is missing: $file" }
}
$Pinned = @{
    'flash.ps1' = '454B85FF6B8C1EFDDF320BCBEA97794540051DEB14FA3306018A58131DA6BAA4'
    'idu.py' = '0DCBAC034DFAAB163C69B7AE7E24B3AED034B5D1CB0300264A6C9D8E692F547C'
    'requirements.txt' = '2CB695FCB817E0184AD06DAFB0BDD3CB77262672F85D2717769EAF4CED6F25EE'
    'firmware\fwflash.ps1' = '84FDF02E8AF96E19AE73934193D88D4F0E047332EE619E008BE29D1FD2F51AA5'
    'firmware\manifest.json' = '7E62CD29A882FD4DEFD85F138EFA47492C13A37B832C29A199E8D156E58AF710'
    'firmware\onrouter\6j11.sh' = 'C6E66443908AE63BE288AF61771C57F7A8696D4EA41E1DDE280AC05C467AD398'
}
foreach ($relative in $Pinned.Keys) {
    $path = Join-Path $Repo $relative
    $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($actual -ne $Pinned[$relative]) { Stop-Install "Installer file changed since review: $relative. Refusing to flash." }
}
$Manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
if ($Manifest.release -ne $ExpectedRelease) { Stop-Install "Unexpected image manifest release. Expected $ExpectedRelease." }
$Aliases = @($Manifest.models.'6j11'.aliases | ForEach-Object { [string]$_ })
if ($Aliases -notcontains "JIDU$Model") { Stop-Install "The pinned manifest does not list JIDU$Model under 6J11." }
if (-not $Manifest.models.'6j11'.flasher) { Stop-Install 'The pinned manifest does not enable the automated 6J11 flasher.' }

foreach ($tool in @('ssh','scp','ssh-keygen','powershell.exe','ipconfig.exe')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { Stop-Install "Required Windows tool is missing: $tool" }
}
if (-not ((Get-Command py -ErrorAction SilentlyContinue) -or (Get-Command python -ErrorAction SilentlyContinue))) {
    Stop-Install 'Python 3 is required by the upstream unlocker. Install Python 3, reopen PowerShell, and run this file again.'
}
if (-not (Test-Path -LiteralPath $KeyPath)) {
    New-Item -ItemType Directory -Path (Split-Path $KeyPath -Parent) -Force | Out-Null
    Write-Host ''
    Write-Host 'Creating the RSA SSH key used by the upstream unlocker. If asked for a passphrase, press Enter twice for no passphrase.' -ForegroundColor Cyan
    & ssh-keygen -t rsa -b 2048 -f $KeyPath
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $KeyPath)) { Stop-Install 'Could not create the RSA SSH key.' }
}
if (-not (Test-Path -LiteralPath "$KeyPath.pub")) { Stop-Install "The public key is missing: $KeyPath.pub. Do not overwrite the private key; ask for help." }
$keyCheck = & ssh-keygen -y -P '' -f $KeyPath 2>$null
$keyExit = $LASTEXITCODE
if ($keyExit -ne 0 -or ([string]$keyCheck).Trim() -notmatch '^ssh-rsa\s') {
    Stop-Install 'The existing key is not an unencrypted RSA key. It was not changed. Ask for help before continuing.'
}

Write-Host ''
Write-Host 'Preparing Python helper files while internet is available; the router is not connected yet.' -ForegroundColor Cyan
$venvDir = Join-Path $Repo '.venv'
$venvPython = Join-Path $venvDir 'Scripts\python.exe'
if (-not (Test-Path -LiteralPath $venvPython)) {
    & $RuntimePython -m venv $venvDir
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $venvPython)) { Stop-Install 'Could not prepare the local Python helper. No router was changed.' }
}
& $venvPython -c 'import requests' 2>$null
if ($LASTEXITCODE -ne 0) {
    & $venvPython -m pip install requests
    if ($LASTEXITCODE -ne 0) { Stop-Install 'Could not download the Python helper dependency. Check internet and rerun. No router was changed.' }
}
$Router = (Read-Host 'Stock router management IP [192.168.31.1]').Trim()
if (-not $Router) { $Router = '192.168.31.1' }
if ($Router -notmatch '^(\d{1,3}\.){3}\d{1,3}$') { Stop-Install 'Enter the router management address as an IPv4 address.' }

Write-Host ''
Write-Host 'Step 1: cache and verify the firmware before connecting the JIDU. This step does not contact or change a router.' -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $FirmwareTool $RouterFamily -Router $Router -DownloadOnly
if ($LASTEXITCODE -ne 0) { Stop-Install 'Firmware download/hash verification failed. No router was changed.' }
$Cache = Join-Path $Repo 'firmware\downloads\6j11'
foreach ($role in @('factory','sysupgrade')) {
    $image = $Manifest.models.'6j11'.images.$role
    $imagePath = Join-Path $Cache $image.name
    if (-not (Test-Path -LiteralPath $imagePath)) { Stop-Install "Verified $role image is missing from cache." }
    $hash = (Get-FileHash -LiteralPath $imagePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -ne ([string]$image.sha256).ToLowerInvariant()) { Stop-Install "The cached $role image failed its SHA-256 check." }
}
Write-Host '[OK] Both required 6J11 images are cached and hash-verified.' -ForegroundColor Green
Write-Host ''
Write-Host 'Step 2: run the upstream dry check. It prints the intended flash steps but writes nothing to the router.' -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $FirmwareTool $RouterFamily -Router $Router -Key $KeyPath -DryRun
if ($LASTEXITCODE -ne 0) { Stop-Install 'The upstream dry check failed. No router was changed.' }

Write-Host ''
Write-Host 'Finish the stock setup wizard first if it appears, and make sure you know the router admin password.'
Write-Host 'Disconnect this JIDU from Airtel and every other router. Connect this PC directly to one yellow LAN port on the JIDU. Leave the blue port empty. Turn PC Wi-Fi off.'
$ready = (Read-Host "Check the label says JIDU$Model, then type WIRED-$Model").Trim()
if ($ready -cne "WIRED-$Model") { Stop-Install 'Stopped before changing the router.' }

try { $physical = @(Get-NetAdapter -Physical -ErrorAction Stop) }
catch { Stop-Install 'Windows could not verify network adapters. No router changes were made.' }
$wifi = @($physical | Where-Object {
    $_.Name -match '(?i)wi-?fi|wireless|wlan' -or $_.InterfaceDescription -match '(?i)wi-?fi|wireless|wlan|802\.11'
})
if (@($wifi | Where-Object { $_.Status -eq 'Up' }).Count -gt 0) {
    Stop-Install 'PC Wi-Fi is still active. Turn it off, keep only the direct Ethernet connection to this JIDU, and rerun.'
}
$activeWired = @($physical | Where-Object { $_.Status -eq 'Up' -and $wifi -notcontains $_ })
if ($activeWired.Count -ne 1) { Stop-Install 'Windows must show exactly one active physical non-Wi-Fi adapter: the direct Ethernet cable to this JIDU.' }
$nic = $activeWired[0]
$ipInterface = Get-NetIPInterface -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
if (-not $ipInterface -or $ipInterface.Dhcp -ne 'Enabled') {
    Stop-Install "Set the PC Ethernet IPv4 setting to obtain an address automatically, reconnect the cable, then rerun. This file will not change the PC's permanent network settings."
}
try { $route = Find-NetRoute -RemoteIPAddress $Router -ErrorAction Stop | Select-Object -First 1 }
catch { Stop-Install "Windows has no route to $Router on the wired connection. Check the cable/router address and rerun; no router change was made." }
if ($route.InterfaceIndex -ne $nic.ifIndex) { Stop-Install "Windows would reach $Router through a different adapter. No router changes were made." }

Write-Host ''
Write-Host "Stock starts at $Router; the new OpenWrt system is at 192.168.1.1. The PC must use Ethernet and DHCP so Windows can follow that transition. This installer changes neither router's LAN IP." -ForegroundColor Yellow
Write-Host 'The stock backup is skipped. If the install fails, do not power-cycle or change router IP settings; save the screen output and ask before retrying.'
$confirm = (Read-Host "To skip the stock backup and flash JIDU$Model, type FLASH-JIDU$Model").Trim()
if ($confirm -cne "FLASH-JIDU$Model") { Stop-Install 'Stopped before changing the router.' }

Write-Host ''
Write-Host 'Starting the upstream flasher. It unlocks if needed, checks that the unit belongs to the 6J11 family, verifies image hashes, and asks you to type 6j11 before writing.' -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $FirmwareTool $RouterFamily -Router $Router -Key $KeyPath
if ($LASTEXITCODE -ne 0) {
    Stop-Install 'The flasher did not report success. The router may be stock or in the temporary OpenWrt system. Do not change its LAN IP or retry the flash; keep Wi-Fi off and share the final screen output.'
}

Write-Host ''
Write-Host 'Refreshing the PC Ethernet address from the new OpenWrt router...' -ForegroundColor Cyan
& ipconfig.exe /renew $nic.Name | Out-Host
Start-Sleep -Seconds 5
$newLease = @(Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
    $_.IPAddress -like '192.168.1.*' -and $_.AddressState -eq 'Preferred'
})
if ($newLease.Count -gt 0) {
    Write-Host 'OpenWrt installation reported success and the PC renewed its connection. While directly wired, open http://192.168.1.1 and set a strong root password. Do not connect this JIDU to Airtel yet; set its management IP separately after verifying it works.' -ForegroundColor Green
}
else {
    Write-Host 'OpenWrt installation reported success, but the PC has not yet received a 192.168.1.x address. Keep Wi-Fi off. Run ipconfig /renew on this Ethernet connection, then open http://192.168.1.1. Do not change the router LAN IP yet.' -ForegroundColor Yellow
}




