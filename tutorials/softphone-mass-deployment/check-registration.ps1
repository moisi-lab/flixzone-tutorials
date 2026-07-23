# check-registration.ps1
# Quick check which softphones are registered

$results = Import-Csv .\extensions.csv | ForEach-Object {
    $ip = $_.machine_ip
    $ext = $_.extension

    try {
        $status = Invoke-Command -ComputerName $ip -Credential $cred -ScriptBlock {
            $proc = Get-Process -Name "tSIP" -ErrorAction SilentlyContinue
            if ($proc) {
                # Read the most recent log line for registration status
                $logFile = "C:\ViciPhone\tSIP_log.txt"
                if (Test-Path $logFile) {
                    $lastReg = Select-String -Path $logFile -Pattern "registration" |
                        Select-Object -Last 1
                    return @{
                        Running = $true
                        PID = $proc.Id
                        Uptime = ((Get-Date) - $proc.StartTime).TotalHours
                        LastRegLine = $lastReg.Line
                    }
                }
                return @{ Running = $true; PID = $proc.Id; Uptime = 0; LastRegLine = "no log" }
            }
            return @{ Running = $false; PID = 0; Uptime = 0; LastRegLine = "not running" }
        } -ErrorAction Stop

        [PSCustomObject]@{
            Extension = $ext
            IP        = $ip
            Running   = $status.Running
            PID       = $status.PID
            UptimeHrs = [math]::Round($status.Uptime, 1)
            Status    = $status.LastRegLine
        }
    } catch {
        [PSCustomObject]@{
            Extension = $ext
            IP        = $ip
            Running   = "ERROR"
            PID       = 0
            UptimeHrs = 0
            Status    = $_.Exception.Message
        }
    }
}

$results | Format-Table -AutoSize
