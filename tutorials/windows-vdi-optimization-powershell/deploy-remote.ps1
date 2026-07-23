# Deploying optimize-windows.ps1 at scale via PowerShell Remoting (WinRM)

# --- Method 1: PowerShell Remoting ---

# Single VM
$cred = Get-Credential
Invoke-Command -ComputerName YOUR_SERVER_IP -FilePath .\optimize-windows.ps1 -Credential $cred

# Multiple VMs from a list
$vms = Get-Content .\vm-list.txt  # One IP per line
$cred = Get-Credential
$results = Invoke-Command -ComputerName $vms -FilePath .\optimize-windows.ps1 -Credential $cred -ThrottleLimit 10

# --- Method 3: Cloud Provider API + WinRM ---
# Example: Run on all powered-on VMs from your fleet
$vms = (Invoke-RestMethod -Uri "https://console.kamatera.com/svc/servers" `
    -Headers @{ "AuthClientId" = "YOUR_API_CLIENT_ID"; "AuthSecret" = "YOUR_API_SECRET" }) |
    Where-Object { $_.power -eq 'on' } |
    Select-Object -ExpandProperty networks |
    Select-Object -ExpandProperty ips

$cred = New-Object PSCredential("Administrator", (ConvertTo-SecureString "YOUR_PASSWORD" -AsPlainText -Force))
Invoke-Command -ComputerName $vms -FilePath .\optimize-windows.ps1 -Credential $cred -ThrottleLimit 20
