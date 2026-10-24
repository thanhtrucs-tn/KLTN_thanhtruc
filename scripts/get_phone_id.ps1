# In ra ID cua dien thoai Android dang cam cap (khong lay may ao)
$json = flutter devices --machine 2>$null | Out-String
$start = $json.IndexOf('[')
if ($start -lt 0) { return }
$devices = $json.Substring($start) | ConvertFrom-Json
$phone = $devices | Where-Object { $_.targetPlatform -like 'android*' -and -not $_.emulator } | Select-Object -First 1
if ($phone) { $phone.id }
