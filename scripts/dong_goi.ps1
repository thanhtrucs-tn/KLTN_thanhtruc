# Đóng gói mã nguồn để nộp hoặc bàn giao.
# Chạy ở thư mục gốc dự án:
#   powershell -ExecutionPolicy Bypass -File scripts\dong_goi.ps1
#
# File zip được tạo ở thư mục cha của dự án. Script loại bỏ file bí mật (mật khẩu, API key),
# thư viện tải về, file build và dữ liệu người dùng.

$ErrorActionPreference = 'Stop'
$goc = Split-Path -Parent $PSScriptRoot
$tenGoi = 'SOS_Care_ma_nguon_' + (Get-Date -Format 'yyyyMMdd_HHmm')
$tam = Join-Path $env:TEMP $tenGoi
$zip = Join-Path (Split-Path -Parent $goc) ($tenGoi + '.zip')

# Thư mục không đưa vào gói (tên thư mục ở bất kỳ cấp nào, hoặc đường dẫn đầy đủ)
$boThuMuc = @(
    '.git', '.idea', '.claude', 'node_modules', 'build', '.dart_tool', '.gradle', '.kotlin', 'ephemeral',
    (Join-Path $goc 'backend\mosquitto\data'),
    (Join-Path $goc 'backend\public\uploads')
)
# File không đưa vào gói
$boFile = @(
    '.env', '.env.dev', '.env.production', '.env.local', 'passwd',
    'local.properties', 'key.properties', '*.jks', '*.keystore',
    '.flutter-plugins-dependencies', '*.log', '*.iml', '*.docx', 'CLAUDE.md'
)

robocopy $goc $tam /E /XD $boThuMuc /XF $boFile /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Sao chép thất bại (robocopy mã $LASTEXITCODE)" }

# Kiểm tra lại lần nữa: còn file bí mật thì dừng, không tạo zip
$biMat = Get-ChildItem -LiteralPath $tam -Recurse -Force -File | Where-Object {
    ($_.Name -like '.env*' -and $_.Name -ne '.env.example') -or $_.Name -eq 'passwd'
}
if ($biMat) {
    $danhSach = ($biMat | ForEach-Object { $_.FullName }) -join "`n"
    Remove-Item -LiteralPath $tam -Recurse -Force
    throw "Phát hiện file bí mật, đã dừng:`n$danhSach"
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($tam, $zip)
Remove-Item -LiteralPath $tam -Recurse -Force

$dungLuong = [math]::Round((Get-Item -LiteralPath $zip).Length / 1MB, 1)
Write-Host "Đã tạo: $zip ($dungLuong MB)"
exit 0
