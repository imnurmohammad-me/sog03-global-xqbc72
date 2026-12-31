param(
    [string]$ToolsRoot = "C:\sog03-tools"
)
# Restores the EFS backup created by backup-efs.ps1.
$ErrorActionPreference = "Continue"
$dn = Join-Path $ToolsRoot "dotnet5\dotnet.exe"
$efsDir = Join-Path $ToolsRoot "EfsTools\EfsTools-0.14"
$efs = Join-Path $efsDir "EfsTools.dll"
$bk = Join-Path $ToolsRoot "efs_backup_original"

$ports = Get-PnpDevice -PresentOnly -Class Ports -ErrorAction SilentlyContinue | Select-Object Status,FriendlyName,InstanceId
$diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_9110&MI_00" } | Select-Object -First 1
if (-not $diagDev) { $diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_90F7&MI_01" } | Select-Object -First 1 }
if ($diagDev -and $diagDev.FriendlyName -match "(COM\d+)") {
    $comPort = $Matches[1]
    Write-Output "DETECTED_DIAG_PORT=$comPort ($($diagDev.FriendlyName))"
    $cfg = Join-Path $efsDir "EfsTools.dll.config"
    $xml = (Get-Content $cfg -Raw) -replace 'port="[^"]*"', "port=`"$comPort`""
    Set-Content -Path $cfg -Value $xml -NoNewline
}

Set-Location $efsDir
Write-Output "Restoring original EFS backup..."
$map = @(
    @("policyman", "/policyman"),
    @("ims", "/nv/item_files/ims"),
    @("mmode", "/nv/item_files/modem/mmode"),
    @("mcfg", "/nv/item_files/mcfg"),
    @("Data_Profiles", "/Data_Profiles"),
    @("efsprofiles", "/efsprofiles"),
    @("ims_root", "/ims"),
    @("lte_rrc", "/nv/item_files/modem/lte/rrc"),
    @("nas", "/nv/item_files/modem/nas")
)
foreach ($m in $map) {
    if (Test-Path (Join-Path $bk $m[0])) {
        & $dn $efs uploadDirectory -i (Join-Path $bk $m[0]) -o $m[1] 2>&1
    }
}
Write-Output "Restore complete. Reboot the phone to reload original EFS."
