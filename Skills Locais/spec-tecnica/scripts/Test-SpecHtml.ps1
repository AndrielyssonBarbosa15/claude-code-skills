<#
.SYNOPSIS
  Valida a estrutura e a segurança do HTML da SPEC antes da geração do PDF.

.DESCRIPTION
  Estrutura: CSS no <head>, cabeçalho único, logo preenchida, <main> único, script de paginação,
             nenhum marcador {{...}} fora de comentários.
  Segurança: CSP idêntica à do modelo; um único <script>, idêntico ao do modelo (hash SHA-256);
             sem atributos de evento (onload, onerror…), sem javascript:/vbscript:/data:text/html,
             sem iframe/object/embed/form/svg/base/link/meta refresh; imagens apenas em Testes/
             (caminho relativo, extensão de imagem); links apenas https; nenhum recurso externo no CSS.
  Dados:     executa Find-SensitiveData.ps1 sobre o HTML (segredo = FALHA; dado pessoal/injection = ALERTA).

  Resultado final: OK, ALERTA (exige decisão do usuário) ou FALHA (não gere o PDF).
  Código de saída: 0 = OK; 1 = ALERTA; 2 = FALHA.

.EXAMPLE
  powershell -File Test-SpecHtml.ps1 -Html "manifest\Desenvolvimentos\CPCC-2357\SPEC-CPCC-2357.html"
#>
param(
  [Parameter(Mandatory = $true)][string]$Html,
  [string]$Template
)

$ErrorActionPreference = 'Stop'
if (-not $Template) { $Template = Join-Path (Split-Path -Parent $PSCommandPath) '..\SPEC-Modelo.html' }
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Get-ScriptBlocks([string]$text) { [regex]::Matches($text, '(?is)<script\b[^>]*>(.*?)</script\s*>') }
function Get-Hash([string]$js) {
  $norm = $js -replace "`r`n", "`n"
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($norm)
  return 'sha256-' + [Convert]::ToBase64String([System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes))
}
function Get-Csp([string]$text) {
  $m = [regex]::Match($text, '(?is)<meta\s+http-equiv="Content-Security-Policy"\s+content="([^"]*)"')
  if ($m.Success) { return $m.Groups[1].Value } else { return $null }
}

$h = [System.IO.File]::ReadAllText((Get-Item -LiteralPath $Html).FullName, [System.Text.Encoding]::UTF8)
$t = [System.IO.File]::ReadAllText((Get-Item -LiteralPath $Template).FullName, [System.Text.Encoding]::UTF8)

# Conteúdo sem comentários e sem o corpo dos scripts (o script é validado à parte, pelo hash)
$noComments = [regex]::Replace($h, '(?s)<!--.*?-->', '')
$noComments = [regex]::Replace($noComments, '(?is)(<script\b[^>]*>).*?(</script\s*>)', '$1$2')
$templateScript = (Get-ScriptBlocks $t)[0].Groups[1].Value
$htmlScripts = Get-ScriptBlocks $h

$results = New-Object System.Collections.Generic.List[object]
function Add-Check([string]$group, [string]$name, [bool]$ok, [string]$level = 'FALHA') {
  $results.Add([pscustomobject]@{ Grupo = $group; Item = $name; Status = $(if ($ok) { 'OK' } else { $level }) })
}

# ─────────── Estrutura ───────────
Add-Check 'Estrutura' 'CSS no head'             ($h -match '(?s)<head>.*<style>.*\.page\s*\{.*</style>.*</head>')
Add-Check 'Estrutura' 'Template do cabecalho'   (([regex]::Matches($h, '<template id="header-tpl">')).Count -eq 1)
Add-Check 'Estrutura' 'Logo preenchida'         ($noComments -match 'class="logo-brand">[^<{]+<')
Add-Check 'Estrutura' 'Main unico'              ((([regex]::Matches($h, '<main id="doc-source">')).Count -eq 1) -and (([regex]::Matches($h, '</main>')).Count -eq 1))
Add-Check 'Estrutura' 'Script de paginacao'     ($h -match 'function paginate\(')
Add-Check 'Estrutura' 'Sem marcadores {{'       ($noComments -notmatch '\{\{')

# ─────────── Segurança ───────────
Add-Check 'Seguranca' 'CSP identica ao modelo'  ((Get-Csp $h) -and ((Get-Csp $h) -eq (Get-Csp $t)))
Add-Check 'Seguranca' 'Script unico'            ($htmlScripts.Count -eq 1)
Add-Check 'Seguranca' 'Script identico ao modelo' (($htmlScripts.Count -ge 1) -and ((Get-Hash $htmlScripts[0].Groups[1].Value) -eq (Get-Hash $templateScript)))
Add-Check 'Seguranca' 'Sem atributos de evento' ($noComments -notmatch '(?i)<[^>]+\son[a-z]+\s*=')
Add-Check 'Seguranca' 'Sem URL executavel'      ($noComments -notmatch '(?i)(javascript|vbscript)\s*:|data\s*:\s*text/html')
Add-Check 'Seguranca' 'Sem tags proibidas'      ($noComments -notmatch '(?i)<\s*(iframe|frame|frameset|object|embed|applet|form|input|button|textarea|select|svg|math|base|link|audio|video|source|track|portal)\b')
Add-Check 'Seguranca' 'Sem meta refresh'        ($noComments -notmatch '(?i)<meta[^>]+http-equiv\s*=\s*["'']?refresh')
Add-Check 'Seguranca' 'Sem recurso externo no CSS' ($noComments -notmatch '(?i)(url\(\s*[''"]?\s*(https?:|//|file:)|@import)')

$imgOk = $true
foreach ($m in [regex]::Matches($noComments, '(?i)<img\b[^>]*\bsrc\s*=\s*["'']([^"'']*)["'']')) {
  $src = $m.Groups[1].Value
  if ($src -notmatch '^Testes/[A-Za-z0-9 _().-]+\.(png|jpe?g|gif|webp|bmp)$' -or $src -match '\.\.') { $imgOk = $false }
}
Add-Check 'Seguranca' 'Imagens apenas em Testes/' $imgOk

$linkOk = $true
foreach ($m in [regex]::Matches($noComments, '(?i)<a\b[^>]*\bhref\s*=\s*["'']([^"'']*)["'']')) {
  if ($m.Groups[1].Value -notmatch '^https://[^\s<>"'']+$') { $linkOk = $false }
}
Add-Check 'Seguranca' 'Links apenas https'      $linkOk

# ─────────── Dados sensíveis ───────────
$scanner = Join-Path $PSScriptRoot 'Find-SensitiveData.ps1'
$scan = & powershell -NoProfile -ExecutionPolicy Bypass -File $scanner -Path (Get-Item -LiteralPath $Html).FullName
$scanCode = $LASTEXITCODE
Add-Check 'Dados' 'Sem segredos/credenciais'    ($scanCode -ne 2)
Add-Check 'Dados' 'Sem dados pessoais/injection' ($scanCode -eq 0) 'ALERTA'

# ─────────── Saída ───────────
$results | ForEach-Object { '{0} | {1}: {2}' -f $_.Grupo, $_.Item, $_.Status }
if ($scanCode -ne 0) {
  ''
  'Ocorrencias (valores mascarados):'
  $scan | Where-Object { $_ -match '^(ALTA|MEDIA) \|' }
}

$final = if ($results.Status -contains 'FALHA') { 'FALHA' } elseif ($results.Status -contains 'ALERTA') { 'ALERTA' } else { 'OK' }
''
"RESULTADO: $final"
switch ($final) { 'FALHA' { exit 2 } 'ALERTA' { exit 1 } default { exit 0 } }
