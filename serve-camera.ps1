$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)

try {
    $listener.Start()
    $port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
    $url = "http://127.0.0.1:$port/"
    Write-Host "即時影像頁面已啟動：$url" -ForegroundColor Green
    Write-Host '請保持此視窗開啟。停止時按 Ctrl+C。' -ForegroundColor Yellow
    Start-Process $url

    $allowedFiles = @('index.html', 'hls.min.js', 'vehicle-detection.js', 'README.txt')
    while ($true) {
        $client = $listener.AcceptTcpClient()
        try {
            $stream = $client.GetStream()
            $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII, $false, 1024, $true)
            $requestLine = $reader.ReadLine()
            while ($null -ne ($headerLine = $reader.ReadLine()) -and $headerLine.Length -gt 0) { }

            $status = '200 OK'
            $body = [byte[]]@()
            $contentType = 'text/plain; charset=utf-8'
            $method = 'GET'
            if ($requestLine) {
                $parts = $requestLine.Split(' ')
                if ($parts.Length -ge 2) {
                    $method = $parts[0].ToUpperInvariant()
                    $relativePath = [Uri]::UnescapeDataString(($parts[1] -split '\?', 2)[0]).TrimStart('/')
                    if ([string]::IsNullOrWhiteSpace($relativePath)) { $relativePath = 'index.html' }

                    if ($method -notin @('GET', 'HEAD')) {
                        $status = '405 Method Not Allowed'
                        $body = [System.Text.Encoding]::UTF8.GetBytes('Method not allowed')
                    } elseif ($allowedFiles -notcontains $relativePath) {
                        $status = '404 Not Found'
                        $body = [System.Text.Encoding]::UTF8.GetBytes('Not found')
                    } else {
                        $filePath = Join-Path $root $relativePath
                        $body = [System.IO.File]::ReadAllBytes($filePath)
                        $extension = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
                        switch ($extension) {
                            '.html' { $contentType = 'text/html; charset=utf-8' }
                            '.js'   { $contentType = 'text/javascript; charset=utf-8' }
                            '.txt'  { $contentType = 'text/plain; charset=utf-8' }
                        }
                    }
                } else {
                    $status = '400 Bad Request'
                    $body = [System.Text.Encoding]::UTF8.GetBytes('Bad request')
                }
            } else {
                $status = '400 Bad Request'
                $body = [System.Text.Encoding]::UTF8.GetBytes('Bad request')
            }

            $headers = "HTTP/1.1 $status`r`nContent-Type: $contentType`r`nContent-Length: $($body.Length)`r`nCache-Control: no-store`r`nX-Content-Type-Options: nosniff`r`nConnection: close`r`n`r`n"
            $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($headers)
            $stream.Write($headerBytes, 0, $headerBytes.Length)
            if ($method -ne 'HEAD' -and $body.Length -gt 0) {
                $stream.Write($body, 0, $body.Length)
            }
            $stream.Flush()
            $reader.Dispose()
        } catch {
            Write-Host "無法處理本機頁面要求：$($_.Exception.Message)" -ForegroundColor Red
        } finally {
            $client.Close()
        }
    }
} finally {
    $listener.Stop()
}
