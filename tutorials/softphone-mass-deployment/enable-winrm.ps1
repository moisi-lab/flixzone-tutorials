# Run on each agent machine (elevated prompt)
Enable-PSRemoting -Force -SkipNetworkProfileCheck

# If machines are not domain-joined, allow connections by IP
Set-Item WSMan:\localhost\Client\TrustedHosts -Value "*" -Force

# Verify
Test-WSMan -ComputerName localhost
