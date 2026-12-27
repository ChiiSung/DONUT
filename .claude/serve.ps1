# A tiny web server for trying out DONUT RUN. Only this computer can reach it.
# It runs on Windows' own PowerShell, so nothing has to be installed.
param([int]$Port = 8123)

$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..")).TrimEnd('\') + '\'
$start = "donut-run.html"        # the page you get at http://localhost:8123/
$types = @{
  ".html" = "text/html; charset=utf-8"; ".js" = "text/javascript; charset=utf-8"; ".css" = "text/css; charset=utf-8"
  ".json" = "application/json; charset=utf-8"; ".txt" = "text/plain; charset=utf-8"
  ".png" = "image/png"; ".jpg" = "image/jpeg"; ".webp" = "image/webp"; ".webmanifest" = "application/manifest+json; charset=utf-8"; ".svg" = "image/svg+xml"; ".ico" = "image/x-icon"
}

$server = New-Object System.Net.HttpListener
$server.Prefixes.Add("http://localhost:$Port/")
$server.Start()
Write-Output "DONUT RUN is at http://localhost:$Port/"

try {
  while ($true) {
    $next = $server.GetContextAsync()
    while (-not $next.Wait(250)) { }                       # waits in short steps, so that Ctrl + C works
    $c = $next.Result
    if (-not [Net.IPAddress]::IsLoopback($c.Request.RemoteEndPoint.Address)) {     # somebody else on the network
      try { $c.Response.StatusCode = 403; $c.Response.Close() } catch { }
      continue
    }
    try {
      $name = [Uri]::UnescapeDataString($c.Request.Url.AbsolutePath).TrimStart('/')
      if (-not $name) { $name = $start }
      $file = [IO.Path]::GetFullPath($root + $name)
      # Only files inside the project, and nothing hidden such as .git
      if ($file.StartsWith($root) -and $name -notmatch '(^|[\\/])\.' -and [IO.File]::Exists($file)) {
        $bytes = [IO.File]::ReadAllBytes($file)
        $type = $types[[IO.Path]::GetExtension($file).ToLower()]
        if ($type) { $c.Response.ContentType = $type }
        $c.Response.Headers.Add("Cache-Control", "no-store")     # a reload always shows your latest change
        $c.Response.ContentLength64 = $bytes.Length
        if ($c.Request.HttpMethod -ne "HEAD") { $c.Response.OutputStream.Write($bytes, 0, $bytes.Length) }
      } else { $c.Response.StatusCode = 404 }
    } catch {
      Write-Output "Problem with $($c.Request.Url.AbsolutePath): $($_.Exception.Message)"
      try { $c.Response.StatusCode = 400 } catch { }
    }
    try { $c.Response.Close() } catch { }
  }
} finally { $server.Stop() }
