param(
    [string]$ToolsRoot = "C:\sog03-tools"
)
# Sends EFS2_DIAG_SYNC_NO_WAIT on the Qualcomm diag COM port so the modem flushes RAM EFS to modemst1/modemst2.
$ports = Get-PnpDevice -PresentOnly -Class Ports -ErrorAction SilentlyContinue | Select-Object Status,FriendlyName,InstanceId
$diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_9110&MI_00" } | Select-Object -First 1
if (-not $diagDev) { $diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_90F7&MI_01" } | Select-Object -First 1 }
$comPort = if ($diagDev -and $diagDev.FriendlyName -match "(COM\d+)") { $Matches[1] } else { "COM5" }
Write-Output "Using port $comPort"
$sp = New-Object System.IO.Ports.SerialPort($comPort, 115200, [System.IO.Ports.Parity]::None, 8, [System.IO.Ports.StopBits]::One)
$sp.ReadTimeout = 3000; $sp.WriteTimeout = 3000
$sp.Open()
# EFS2_DIAG_SYNC_NO_WAIT (0x0030): subsys=0x4B, efs2=0x13, cmd=0x0030, seq=1, path="/"
[byte[]]$data = @(0x4B, 0x13, 0x30, 0x00, 0x01, 0x00, 0x2F, 0x00)
[uint16]$crc = 0xFFFF
foreach ($b in $data) {
    $crc = $crc -bxor $b
    for ($i = 0; $i -lt 8; $i++) {
        if (($crc -band 1) -ne 0) { $crc = ($crc -shr 1) -bxor 0x8408 } else { $crc = $crc -shr 1 }
    }
}
$crc = ($crc -bxor 0xFFFF) -band 0xFFFF
[byte[]]$frame = @($data) + @([byte]($crc -band 0xFF), [byte](($crc -shr 8) -band 0xFF), 0x7E)
$sp.Write($frame, 0, $frame.Length)
Start-Sleep -Milliseconds 600
$buf = New-Object byte[] 64
$n = $sp.Read($buf, 0, 64)
Write-Output ("EFS2_SYNC_NO_WAIT_RESP (" + $n + " bytes): " + ([BitConverter]::ToString($buf, 0, $n)))
$sp.Close()
