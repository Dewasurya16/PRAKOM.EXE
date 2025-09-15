# =========================================
# PRAKOM 625 Tools - Ultimate Final
# ASCII Logo Kejaksaan + Routing Otomatis + Speedtest + Tracert
# + Sistem Info + Export CSV + Image Compress/Resize + PDF->Word
# =========================================

# ------------------ LOGO ------------------
function Show-Logo {
    Clear-Host
    Write-Host "  __    ___  ____   __   ____  ____  __ _   __      ___  ____   ___ " -ForegroundColor Yellow
    Write-Host " / _\  / __)(  _ \ / _\ / ___)(  __)(  ( \ / _\    / __)(___ \ / __)" -ForegroundColor Yellow
    Write-Host "/    \( (_ \ )   //    \\___ \ ) _) /    //    \  (  _ \ / __/(___ \" -ForegroundColor Yellow
    Write-Host "\_/\_/ \___/(__\_)\_/\_/(____/(____)\_)__)\_/\_/   \___/(____)(____/" -ForegroundColor Yellow
    Write-Host "===================================================================" -ForegroundColor DarkGreen
    Write-Host "                   PRAKOM 625 TOOLS                                " -ForegroundColor Green
    Write-Host "               KEJAKSAAN REPUBLIK INDONESIA                         " -ForegroundColor Green
    Write-Host "===================================================================" -ForegroundColor DarkGreen
}

# --------- ADMIN CHECK ---------
$currUser = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $currUser.IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Show-Logo
    Write-Host "⚠️  Script ini membutuhkan hak Administrator!" -ForegroundColor Red
    Write-Host "Silakan klik kanan dan jalankan PowerShell sebagai Administrator." -ForegroundColor Yellow
    Read-Host "Tekan Enter untuk keluar"
    exit
}

# ------------------ FUNGSI JARINGAN -----------------
function Run-Speedtest {
    param([string]$url, [string]$srvName)
    $tempFile = "$env:TEMP\speedtest_$srvName.tmp"
    try {
        Write-Host "▶️ Download dari $srvName..." -ForegroundColor Cyan
        $wc = New-Object System.Net.WebClient
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $wc.DownloadFile($url, $tempFile)
        $sw.Stop()

        $sizeMB = [math]::Round((Get-Item $tempFile).Length / 1MB,2)
        $time   = [math]::Round($sw.Elapsed.TotalSeconds,2)
        if ($time -le 0) { $time = 0.001 }  # avoid div by zero
        $speed  = [math]::Round(($sizeMB*8)/$time,2)

        if (Test-Path $tempFile) { Remove-Item $tempFile -Force }

        Write-Host "✅ $srvName : $sizeMB MB dalam $time detik → $speed Mbps" -ForegroundColor Green
        return [PSCustomObject]@{ Server=$srvName; FileMB=$sizeMB; LamaDetik=$time; SpeedMbps=$speed }
    } catch {
        Write-Host "⚠️ Speedtest gagal ke $srvName ($($_.Exception.Message))" -ForegroundColor Red
        if (Test-Path $tempFile) { Remove-Item $tempFile -Force }
        return $null
    }
}

function Safe-DownloadInspect {
    param([string]$url)
    if ([string]::IsNullOrWhiteSpace($url)) { return }
    Write-Host "📥 Mengunduh dari: $url" -ForegroundColor Yellow
    try {
        $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -ErrorAction Stop
        $content = $resp.Content
        Write-Host "--- Preview (50 baris pertama) ---" -ForegroundColor Cyan
        $content -split "`n" | Select-Object -First 50 | ForEach-Object { Write-Host $_ }
        Write-Host "--- End Preview ---" -ForegroundColor Cyan
    } catch {
        Write-Host "⚠️ Gagal mengunduh: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# ------------------ FUNGSI IMAGE -----------------
function Compress-Image {
    param([string]$InputFile,[string]$OutputFile,[int]$Quality=50)
    Add-Type -AssemblyName System.Drawing
    try {
        $img = [System.Drawing.Image]::FromFile($InputFile)
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
        if (-not $codec) { throw "JPEG codec not found" }
        $params = New-Object System.Drawing.Imaging.EncoderParameters(1)
        $params.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [int]$Quality)
        $img.Save($OutputFile,$codec,$params)
        $img.Dispose()
        Write-Host "✅ Gambar berhasil dikompres ke $OutputFile" -ForegroundColor Green
    } catch {
        Write-Host "⚠️ Gagal kompres gambar: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Compress-ImageFolder {
    param([string]$InputFolder,[string]$OutputFolder,[int]$Quality=50)
    Add-Type -AssemblyName System.Drawing
    if (-not (Test-Path $InputFolder)) { Write-Host "⚠️ Folder input tidak ditemukan!" -ForegroundColor Red; return }
    if (-not (Test-Path $OutputFolder)) { New-Item -ItemType Directory -Path $OutputFolder | Out-Null }
    $files = Get-ChildItem -Path $InputFolder -Include *.jpg,*.jpeg,*.png -File
    if ($files.Count -eq 0) { Write-Host "⚠️ Tidak ada gambar JPG/PNG di folder ini." -ForegroundColor Yellow; return }
    foreach ($file in $files) {
        try {
            $output = Join-Path $OutputFolder ($file.BaseName + "-compressed.jpg")
            Compress-Image -InputFile $file.FullName -OutputFile $output -Quality $Quality
        } catch {
            Write-Host "⚠️ Gagal kompres $($file.Name): $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    Write-Host "🎉 Semua gambar selesai dikompres!" -ForegroundColor Cyan
}

function Resize-ImageFile {
    param([string]$InputFile,[string]$OutputFile,[int]$Width,[int]$Height)
    Add-Type -AssemblyName System.Drawing
    try {
        $img = [System.Drawing.Image]::FromFile($InputFile)
        $newImg = New-Object System.Drawing.Bitmap $Width, $Height
        $g = [System.Drawing.Graphics]::FromImage($newImg)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.DrawImage($img, 0, 0, $Width, $Height)
        $newImg.Save($OutputFile, [System.Drawing.Imaging.ImageFormat]::Jpeg)
        $g.Dispose(); $img.Dispose(); $newImg.Dispose()
        Write-Host "✅ Resize sukses: $OutputFile" -ForegroundColor Green
    } catch {
        Write-Host "⚠️ Gagal resize: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function Resize-ImageFolder {
    param([string]$InputFolder,[string]$OutputFolder,[int]$Width,[int]$Height)
    Add-Type -AssemblyName System.Drawing
    if (-not (Test-Path $InputFolder)) { Write-Host "⚠️ Folder input tidak ditemukan!" -ForegroundColor Red; return }
    if (-not (Test-Path $OutputFolder)) { New-Item -ItemType Directory -Path $OutputFolder | Out-Null }
    $files = Get-ChildItem -Path $InputFolder -Include *.jpg,*.jpeg,*.png -File
    if ($files.Count -eq 0) { Write-Host "⚠️ Tidak ada gambar JPG/PNG di folder ini." -ForegroundColor Yellow; return }
    foreach ($file in $files) {
        try {
            $outFile = Join-Path $OutputFolder ($file.BaseName + "-resized.jpg")
            Resize-ImageFile -InputFile $file.FullName -OutputFile $outFile -Width $Width -Height $Height
        } catch {
            Write-Host "⚠️ Gagal resize $($file.Name): $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    Write-Host "🎉 Semua gambar selesai di-resize!" -ForegroundColor Cyan
}

# ------------------ FUNGSI PDF->WORD -----------------
function Convert-PDFToWord {
    param([string]$pdfPath,[string]$wordPath)
    try {
        # Requires MS Word installed (COM automation)
        $word = New-Object -ComObject Word.Application
        $word.Visible = $false
        $doc = $word.Documents.Open($pdfPath, [ref]$false, [ref]$true) # open readonly
        $wdFormatDocumentDefault = 16
        $doc.SaveAs([ref] $wordPath, [ref] $wdFormatDocumentDefault)
        $doc.Close()
        $word.Quit()
        [System.Runtime.Interopservices.Marshal]::ReleaseComObject($doc) | Out-Null
        [System.Runtime.Interopservices.Marshal]::ReleaseComObject($word) | Out-Null
        Write-Host "✅ Berhasil convert $pdfPath -> $wordPath" -ForegroundColor Green
    } catch {
        Write-Host "⚠️ Gagal convert PDF ke Word: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "   Pastikan Microsoft Word terinstal." -ForegroundColor Yellow
    }
}

# ------------------ UTILITY -----------------
function Get-ActiveGateways {
    # Return VPN gateway (10.x) and Internet gateway (192.168.x)
    $cfgs = Get-NetIPConfiguration
    $vpnGW = ($cfgs | Where-Object { $_.IPv4DefaultGateway -and $_.IPv4Address.IPAddress -like '10.*' } | Select-Object -First 1).IPv4DefaultGateway.NextHop
    $inetGW = ($cfgs | Where-Object { $_.IPv4DefaultGateway -and $_.IPv4Address.IPAddress -like '192.168.*' } | Select-Object -First 1).IPv4DefaultGateway.NextHop
    return @{ VPN=$vpnGW; INTERNET=$inetGW }
}

# ------------------ MENU UTAMA -----------------
do {
    Clear-Host; Show-Logo
    Write-Host "========== MENU UTAMA ==========" -ForegroundColor Cyan
    Write-Host "1. Jaringan" -ForegroundColor Green
    Write-Host "2. Sistem" -ForegroundColor Green
    Write-Host "3. Data Tools" -ForegroundColor Green
    Write-Host "0. Keluar" -ForegroundColor Red
    Write-Host "===============================" -ForegroundColor Cyan
    $mainChoice = Read-Host "Pilih menu (0-3)"

    switch ($mainChoice) {
        "1" {
            do {
                Clear-Host; Show-Logo
                Write-Host "======= MENU JARINGAN =======" -ForegroundColor Cyan
                Write-Host "1. Atur Route Otomatis" -ForegroundColor Green
                Write-Host "2. Status Interface" -ForegroundColor Green
                Write-Host "3. Ping Server SIMKARI" -ForegroundColor Green
                Write-Host "4. Speedtest 10MB (simpel)" -ForegroundColor Green
                Write-Host "5. Safe Download & Inspect" -ForegroundColor Green
                Write-Host "6. Open Elevated PowerShell" -ForegroundColor Green
                Write-Host "7. Tracert ke Host" -ForegroundColor Green
                Write-Host "0. Kembali" -ForegroundColor Red
                $netChoice = Read-Host "Pilih menu jaringan"

                switch ($netChoice) {
                    "1" {
                        Write-Host "📌 Mengatur route otomatis..." -ForegroundColor Yellow
                        try {
                            $g = Get-ActiveGateways
                            $vpnGW = $g.VPN; $inetGW = $g.INTERNET
                            if ($vpnGW -and $inetGW) {
                                route -p add 10.0.0.0 mask 255.0.0.0 $vpnGW metric 1
                                route -p change 0.0.0.0 mask 0.0.0.0 $inetGW metric 20
                                netsh interface ipv4 set interface "Wi-Fi" metric=10
                                netsh interface ipv4 set interface "Ethernet" metric=30
                                Write-Host "✔ Routing berhasil diatur!" -ForegroundColor Green
                                Write-Host "   Gateway VPN      : $vpnGW"
                                Write-Host "   Gateway Internet : $inetGW"
                            } else {
                                Write-Host "⚠️ Tidak menemukan gateway VPN atau Internet otomatis." -ForegroundColor Red
                            }
                        } catch { Write-Host "⚠️ Gagal mengatur route: $($_.Exception.Message)" -ForegroundColor Red }
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "2" { Get-NetIPConfiguration | Format-Table InterfaceAlias,IPv4Address,IPv4DefaultGateway; Read-Host "Tekan Enter untuk kembali" }
                    "3" { Test-Connection 10.27.26.10 -Count 4; Read-Host "Tekan Enter untuk kembali" }
                    "4" {
                        # Simple speedtests
                        Run-Speedtest "http://speed.hetzner.de/10MB.bin" "Hetzner"
                        Run-Speedtest "http://speedtest.telkom.co.id:8080/download/10mb.zip" "Telkom"
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "5" { $url = Read-Host "Masukkan URL"; Safe-DownloadInspect -url $url; Read-Host "Tekan Enter untuk kembali" }
                    "6" { Open-ElevatedPowerShell; Read-Host "Tekan Enter untuk kembali" }
                    "7" { $host = Read-Host "Masukkan host atau IP tujuan"; tracert $host; Read-Host "Tekan Enter untuk kembali" }
                }
            } while ($netChoice -ne "0")
        }

        "2" {
            do {
                Clear-Host; Show-Logo
                Write-Host "======= MENU SISTEM =======" -ForegroundColor Cyan
                Write-Host "1. Info Sistem" -ForegroundColor Green
                Write-Host "2. Daftar Proses Aktif" -ForegroundColor Green
                Write-Host "0. Kembali" -ForegroundColor Red
                $sysChoice = Read-Host "Pilih menu sistem"

                switch ($sysChoice) {
                    "1" {
                        Get-CimInstance Win32_ComputerSystem | Format-List Name,Manufacturer,Model,TotalPhysicalMemory
                        Get-CimInstance Win32_OperatingSystem | Format-List Caption,Version,OSArchitecture,BuildNumber
                        Get-CimInstance Win32_Processor | Format-List Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed
                        Get-CimInstance Win32_VideoController | Format-Table Name,AdapterRAM
                        Get-CimInstance Win32_PhysicalMemory | Format-Table BankLabel,Capacity,Speed
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "2" {
                        Write-Host "📊 10 Proses dengan penggunaan CPU tertinggi:" -ForegroundColor Cyan
                        Get-Process | Sort-Object CPU -Descending | Select-Object -First 10 Id,ProcessName,CPU,PM | Format-Table -AutoSize
                        Read-Host "Tekan Enter untuk kembali"
                    }
                }
            } while ($sysChoice -ne "0")
        }

        "3" {
            do {
                Clear-Host; Show-Logo
                Write-Host "======= MENU DATA TOOLS =======" -ForegroundColor Cyan
                Write-Host "1. Export Info Sistem ke CSV" -ForegroundColor Green
                Write-Host "2. Kompres Gambar (1 file)" -ForegroundColor Green
                Write-Host "3. Batch Kompres Folder" -ForegroundColor Green
                Write-Host "4. Resize Gambar (Folder)" -ForegroundColor Green
                Write-Host "5. PDF -> Word (DOCX)" -ForegroundColor Green
                Write-Host "0. Kembali" -ForegroundColor Red
                $dataChoice = Read-Host "Pilih menu data tools"

                switch ($dataChoice) {
                    "1" {
                        $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
                        $outFile = Read-Host "Masukkan path file CSV hasil (contoh: C:\data\data_$timestamp.csv)"
                        try {
                            $sysInfo = [PSCustomObject]@{
                                Timestamp = Get-Date
                                Computer = $env:COMPUTERNAME
                                User     = $env:USERNAME
                                OS       = (Get-CimInstance Win32_OperatingSystem).Caption
                                Version  = (Get-CimInstance Win32_OperatingSystem).Version
                                CPU      = (Get-CimInstance Win32_Processor).Name
                                RAMGB    = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB,2)
                            }
                            $sysInfo | Export-Csv -Path $outFile -NoTypeInformation -Encoding UTF8
                            Write-Host "✅ Info sistem berhasil diexport ke $outFile" -ForegroundColor Green
                        } catch { Write-Host "⚠️ Gagal export CSV: $($_.Exception.Message)" -ForegroundColor Red }
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "2" {
                        $inFile  = Read-Host "Masukkan file gambar (full path JPG/PNG)"
                        if (-not (Test-Path $inFile)) { Write-Host "⚠️ File tidak ditemukan"; Read-Host "Enter"; break }
                        $outFile = Read-Host "Masukkan file output (full path contoh: C:\hasil.jpg)"
                        $quality = Read-Host "Masukkan kualitas (1-100, default 50)"
                        if (-not $quality) { $quality = 50 }
                        Compress-Image -InputFile $inFile -OutputFile $outFile -Quality $quality
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "3" {
                        $inFolder  = Read-Host "Masukkan folder input berisi gambar"
                        $outFolder = Read-Host "Masukkan folder output hasil kompres"
                        $quality   = Read-Host "Masukkan kualitas (1-100, default 50)"
                        if (-not $quality) { $quality = 50 }
                        Compress-ImageFolder -InputFolder $inFolder -OutputFolder $outFolder -Quality $quality
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "4" {
                        $inFolder  = Read-Host "Masukkan folder input berisi gambar"
                        $outFolder = Read-Host "Masukkan folder output hasil resize"
                        $width     = Read-Host "Masukkan lebar (px)"
                        $height    = Read-Host "Masukkan tinggi (px)"
                        if (-not [int]::TryParse($width,[ref]0) -or -not [int]::TryParse($height,[ref]0)) { Write-Host "⚠️ Lebar/tinggi harus angka!"; Read-Host "Enter"; break }
                        Resize-ImageFolder -InputFolder $inFolder -OutputFolder $outFolder -Width ([int]$width) -Height ([int]$height)
                        Read-Host "Tekan Enter untuk kembali"
                    }
                    "5" {
                        $pdfPath = Read-Host "Masukkan path file PDF"
                        if (-not (Test-Path $pdfPath)) { Write-Host "⚠️ File PDF tidak ditemukan"; Read-Host "Enter"; break }
                        $wordPath = Read-Host "Masukkan path output DOCX (contoh: C:\hasil.docx)"
                        Convert-PDFToWord -pdfPath $pdfPath -wordPath $wordPath
                        Read-Host "Tekan Enter untuk kembali"
                    }
                }
            } while ($dataChoice -ne "0")
        }
    }
} while ($mainChoice -ne "0")

Show-Logo
Write-Host "Terima kasih telah menggunakan PRAKOM 625 Tools!" -ForegroundColor Green
Read-Host "Tekan Enter untuk keluar"
