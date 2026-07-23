# Push an updated config to a deployed machine (stop softphone, replace read-only config, restart)
# Update config for a single extension
$session = New-PSSession -ComputerName 192.168.1.101 -Credential $cred

Invoke-Command -Session $session -ScriptBlock {
    Stop-Process -Name "tSIP" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

# Remove read-only flag, copy new config, re-apply read-only
Invoke-Command -Session $session -ScriptBlock {
    $configPath = "C:\ViciPhone\tSIP.json"
    Set-ItemProperty -Path $configPath -Name IsReadOnly -Value $false
}

Copy-Item -Path ".\configs\tsip\tSIP_1031.json" -Destination "C:\ViciPhone\tSIP.json" `
    -ToSession $session -Force

Invoke-Command -Session $session -ScriptBlock {
    $configPath = "C:\ViciPhone\tSIP.json"
    Set-ItemProperty -Path $configPath -Name IsReadOnly -Value $true
    Start-Process -FilePath "C:\ViciPhone\tSIP.exe" -WorkingDirectory "C:\ViciPhone"
}

Remove-PSSession $session
