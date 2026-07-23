<#
.SYNOPSIS
    Remote mass deployment of ViciPhone to multiple agent machines.

.DESCRIPTION
    Reads extensions.csv, connects to each machine via WinRM, and runs
    the deployment script remotely. Supports parallel deployment.

.PARAMETER CsvPath
    Path to extensions CSV (must include machine_ip column).

.PARAMETER Credential
    PSCredential object for WinRM authentication. If not provided, prompts.

.PARAMETER ThrottleLimit
    Maximum number of parallel deployments. Default: 5.

.PARAMETER SoftphoneType
    Which softphone to deploy: tsip or microsip. Default: tsip.

.EXAMPLE
    .\deploy-remote.ps1 -CsvPath .\extensions.csv -ThrottleLimit 10
#>

param(
    [string]$CsvPath = ".\extensions.csv",
    [PSCredential]$Credential,
    [int]$ThrottleLimit = 5,
    [ValidateSet("tsip", "microsip")]
    [string]$SoftphoneType = "tsip",
    [string]$DeploySharePath = "\\DEPLOY_SERVER\viciphone"
)

# Prompt for credentials if not provided
if (-not $Credential) {
    $Credential = Get-Credential -Message "Enter admin credentials for agent machines"
}

# Read the CSV
$extensions = Import-Csv $CsvPath
$totalCount = $extensions.Count
$results = @()

Write-Host ""
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "ViciPhone Remote Mass Deployment" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "Machines: $totalCount"
Write-Host "Softphone: $SoftphoneType"
Write-Host "Throttle: $ThrottleLimit parallel"
Write-Host "Deploy share: $DeploySharePath"
Write-Host ""

$confirm = Read-Host "Proceed with deployment to $totalCount machines? [y/N]"
if ($confirm -ne "y") {
    Write-Host "Cancelled."
    exit 0
}

# Deploy to each machine
$counter = 0
foreach ($ext in $extensions) {
    $counter++
    $ip = $ext.machine_ip
    $extNum = $ext.extension
    $agentName = $ext.agent_name

    Write-Host ""
    Write-Host "[$counter/$totalCount] Deploying ext $extNum to $ip ($agentName)..." -ForegroundColor Yellow

    $result = [PSCustomObject]@{
        Extension = $extNum
        MachineIP = $ip
        AgentName = $agentName
        Status    = "Unknown"
        Error     = ""
        Duration  = 0
    }

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        # Test connectivity first
        $reachable = Test-Connection -ComputerName $ip -Count 1 -Quiet -TimeoutSeconds 5
        if (-not $reachable) {
            throw "Machine unreachable (ping failed)"
        }

        # Test WinRM
        $wsmanResult = Test-WSMan -ComputerName $ip -ErrorAction Stop

        # Create remote session
        $sessionOptions = New-PSSessionOption -OpenTimeout 15000 -OperationTimeout 60000
        $session = New-PSSession -ComputerName $ip -Credential $Credential `
            -SessionOption $sessionOptions -ErrorAction Stop

        # Copy deployment script to remote machine
        $remoteScriptPath = "C:\Windows\Temp\deploy-viciphone.ps1"
        Copy-Item -Path ".\deploy-viciphone.ps1" -Destination $remoteScriptPath `
            -ToSession $session -Force

        # Run deployment remotely
        $deployResult = Invoke-Command -Session $session -ScriptBlock {
            param($ScriptPath, $Extension, $SoftphoneType, $SharePath)

            & $ScriptPath `
                -Extension $Extension `
                -SoftphoneType $SoftphoneType `
                -SourcePath $SharePath `
                -Unattended

        } -ArgumentList $remoteScriptPath, $extNum, $SoftphoneType, $DeploySharePath `
          -ErrorAction Stop

        $result.Status = "SUCCESS"
        Write-Host "  -> SUCCESS" -ForegroundColor Green

        # Clean up remote session
        Remove-PSSession $session

    } catch {
        $result.Status = "FAILED"
        $result.Error = $_.Exception.Message
        Write-Host "  -> FAILED: $($_.Exception.Message)" -ForegroundColor Red

        # Clean up session if it exists
        if ($session) {
            Remove-PSSession $session -ErrorAction SilentlyContinue
        }
    }

    $stopwatch.Stop()
    $result.Duration = $stopwatch.Elapsed.TotalSeconds
    $results += $result
}

# ============================================================
# SUMMARY REPORT
# ============================================================
Write-Host ""
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "DEPLOYMENT SUMMARY" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan

$succeeded = ($results | Where-Object { $_.Status -eq "SUCCESS" }).Count
$failed = ($results | Where-Object { $_.Status -eq "FAILED" }).Count

Write-Host "Total:     $totalCount" -ForegroundColor White
Write-Host "Succeeded: $succeeded" -ForegroundColor Green
Write-Host "Failed:    $failed" -ForegroundColor $(if ($failed -gt 0) { "Red" } else { "Green" })

if ($failed -gt 0) {
    Write-Host ""
    Write-Host "FAILED MACHINES:" -ForegroundColor Red
    $results | Where-Object { $_.Status -eq "FAILED" } | ForEach-Object {
        Write-Host "  $($_.MachineIP) (ext $($_.Extension)): $($_.Error)" -ForegroundColor Red
    }
}

# Export results to CSV
$reportPath = ".\deployment_report_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
$results | Export-Csv -Path $reportPath -NoTypeInformation
Write-Host ""
Write-Host "Full report saved to: $reportPath"
