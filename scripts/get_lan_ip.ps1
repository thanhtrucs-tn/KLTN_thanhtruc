# In ra IPv4 Wi-Fi/LAN cua laptop (card dang co default gateway)
$cfg = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' } | Select-Object -First 1
if ($cfg) { $cfg.IPv4Address.IPAddress }
