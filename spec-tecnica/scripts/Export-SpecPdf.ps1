<#
.SYNOPSIS
  Gera o PDF (ou uma captura PNG) da SPEC a partir do HTML, com texto selecionável e sem
  cabeçalho/rodapé do navegador.

.DESCRIPTION
  Usa o Microsoft Edge (ou Google Chrome) em modo headless. O tempo virtual permite que o script
  de paginação A4 do HTML termine antes da impressão. O PDF é salvo ao lado do HTML, com o mesmo nome.

  Travas de segurança:
  • Navegador sem rede: proxy inexistente e resolução de nomes bloqueada (nenhum dado sai da máquina).
  • Sem --allow-file-access-from-files: scripts do HTML não leem outros arquivos locais.
  • Perfil temporário e descartável; extensões, sincronização e serviços em segundo plano desativados.
  • HTML de entrada: extensão .html, dentro do repositório Git ou da pasta temporária do usuário.
  • Saída: somente .pdf (ou .png com -Screenshot), na mesma pasta do HTML ou na pasta temporária.
    Apenas arquivos com essas extensões são sobrescritos.

.EXAMPLE
  powershell -File Export-SpecPdf.ps1 -Html "manifest\Desenvolvimentos\CPCC-2357\SPEC-CPCC-2357.html"
.EXAMPLE
  powershell -File Export-SpecPdf.ps1 -Html "...\SPEC-CPCC-2357.html" -Screenshot "$env:TEMP\spec-check.png"
#>
param(
  [Parameter(Mandatory = $true)][string]$Html,
  [string]$Pdf,
  [string]$Screenshot,
  [ValidateRange(400, 3000)][int]$Width = 900,
  [ValidateRange(400, 20000)][int]$Height = 1200
)

$ErrorActionPreference = 'Stop'

function Test-Inside([string]$path, [string]$root) {
  if (-not $root) { return $false }
  $full = [System.IO.Path]::GetFullPath($path).TrimEnd('\', '/')
  $base = [System.IO.Path]::GetFullPath($root).TrimEnd('\', '/')
  return $full.StartsWith($base + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)
}

# ─────────── Validação do HTML ───────────
$htmlItem = Get-Item -LiteralPath $Html
if ($htmlItem.Extension -notin @('.html', '.htm')) { throw 'A entrada precisa ser um arquivo .html.' }
if ($htmlItem.Length -gt 50MB) { throw 'HTML maior que 50 MB: impressão recusada.' }
$htmlPath = $htmlItem.FullName

$repo = $null; try { $repo = (& git -C $htmlItem.DirectoryName rev-parse --show-toplevel 2>$null) } catch { $repo = $null }
$tempRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
$allowedRoots = @($tempRoot)
if ($repo) { $allowedRoots += [System.IO.Path]::GetFullPath($repo) }
if (-not ($allowedRoots | Where-Object { Test-Inside $htmlPath $_ })) {
  throw 'O HTML precisa estar dentro do repositório Git ou da pasta temporária do usuário.'
}

# ─────────── Validação da saída ───────────
if ($Screenshot) {
  $outPath = [System.IO.Path]::GetFullPath($Screenshot)
  $ext = '.png'
} else {
  if (-not $Pdf) { $Pdf = [System.IO.Path]::ChangeExtension($htmlPath, '.pdf') }
  $outPath = [System.IO.Path]::GetFullPath($Pdf)
  $ext = '.pdf'
}
if ([System.IO.Path]::GetExtension($outPath) -ne $ext) { throw "A saída precisa ter a extensão $ext." }

$outDir = [System.IO.Path]::GetDirectoryName($outPath)
$sameDir = $outDir.Equals($htmlItem.DirectoryName, [StringComparison]::OrdinalIgnoreCase)
if (-not $sameDir -and -not (Test-Inside $outPath $tempRoot)) {
  throw 'A saída precisa ficar na pasta do HTML ou na pasta temporária do usuário.'
}
if (-not (Test-Path -LiteralPath $outDir -PathType Container)) { throw "Pasta de saída inexistente: $outDir" }

# ─────────── Navegador ───────────
$candidates = @(
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
  "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
)
$browser = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
if (-not $browser) { throw 'Microsoft Edge ou Google Chrome não encontrado.' }

if (Test-Path -LiteralPath $outPath) {
  if ([System.IO.Path]::GetExtension($outPath) -ne $ext) { throw 'Arquivo existente com extensão inesperada: não será removido.' }
  Remove-Item -LiteralPath $outPath -Force
}

$profileDir = Join-Path $tempRoot ("spec-pdf-" + [guid]::NewGuid().ToString('N'))
$url = ([System.Uri]$htmlPath).AbsoluteUri

$browserArgs = @(
  '--headless=new',
  '--disable-gpu',
  '--no-first-run',
  '--no-default-browser-check',
  '--disable-extensions',
  '--disable-sync',
  '--disable-background-networking',
  '--disable-component-update',
  '--disable-default-apps',
  '--disable-client-side-phishing-detection',
  '--proxy-server=http://127.0.0.1:9',
  '--proxy-bypass-list=<-loopback>',
  '--host-resolver-rules="MAP * ~NOTFOUND"',
  "--user-data-dir=`"$profileDir`"",
  '--virtual-time-budget=15000'
)

if ($Screenshot) {
  $browserArgs += @('--hide-scrollbars', "--window-size=$Width,$Height", "--screenshot=`"$outPath`"")
} else {
  $browserArgs += @('--no-pdf-header-footer', "--print-to-pdf=`"$outPath`"")
}
$browserArgs += "`"$url`""

try {
  $proc = Start-Process -FilePath $browser -ArgumentList $browserArgs -Wait -PassThru -WindowStyle Hidden
} finally {
  if ($profileDir.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase)) {
    Remove-Item -LiteralPath $profileDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}

if (-not (Test-Path -LiteralPath $outPath)) { throw "Falha ao gerar o arquivo (codigo de saida $($proc.ExitCode))." }

if ($Screenshot) {
  Write-Output "Captura gerada: $outPath"
} else {
  $bytes = [System.IO.File]::ReadAllBytes($outPath)
  $text = [System.Text.Encoding]::ASCII.GetString($bytes)
  $pages = ([regex]::Matches($text, '/Type\s*/Page[^s]')).Count
  Write-Output "PDF gerado: $outPath"
  Write-Output "Paginas: $pages"
}
