<#
.SYNOPSIS
  Procura segredos, dados pessoais e indícios de prompt injection em um arquivo de texto (XML, HTML, TXT).

.DESCRIPTION
  Nunca imprime o valor encontrado: mostra apenas categoria, severidade, linha e um trecho mascarado.
  Severidades:
    ALTA  – segredo ou credencial (token, senha, chave privada, sessão, cartão). Nunca pode ir para a SPEC.
    MEDIA – dado pessoal ou interno (CPF, CNPJ, e-mail, telefone, IP privado, ID de org) ou texto
            com aparência de instrução ao modelo (prompt injection). Exige decisão do usuário.
  Código de saída: 0 = nada encontrado; 1 = somente MEDIA; 2 = há ALTA.

.EXAMPLE
  powershell -File Find-SensitiveData.ps1 -Path "manifest\Desenvolvimentos\CPCC-2357\DEV_CPCC-2357.xml"
#>
param(
  [Parameter(Mandatory = $true)][string]$Path,
  [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$file = Get-Item -LiteralPath $Path
if ($file.Length -gt 20MB) { throw 'Arquivo maior que 20 MB: análise recusada.' }
$lines = [System.IO.File]::ReadAllLines($file.FullName, [System.Text.Encoding]::UTF8)

$rules = @(
  @{ Cat = 'Chave privada';              Sev = 'ALTA';  Rx = '-----BEGIN [A-Z ]*PRIVATE KEY-----' }
  @{ Cat = 'Token JWT';                  Sev = 'ALTA';  Rx = '\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}' }
  @{ Cat = 'Token Bearer';               Sev = 'ALTA';  Rx = '(?i)\bbearer\s+[A-Za-z0-9._~+/=-]{20,}' }
  @{ Cat = 'Sessão Salesforce';          Sev = 'ALTA';  Rx = '\b00D[A-Za-z0-9]{12,15}![A-Za-z0-9._]{20,}' }
  @{ Cat = 'Chave AWS';                  Sev = 'ALTA';  Rx = '\b(AKIA|ASIA)[0-9A-Z]{16}\b' }
  @{ Cat = 'Chave de API (sk-/ghp_/xox)'; Sev = 'ALTA'; Rx = '\b(sk-[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{30,}|xox[abposr]-[A-Za-z0-9-]{10,})' }
  @{ Cat = 'URL com credencial';         Sev = 'ALTA';  Rx = '(?i)\b[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s@]+@' }
  @{ Cat = 'Senha/segredo atribuído';    Sev = 'ALTA';  Rx = '(?i)\b(password|senha|passwd|pwd|secret|client_?secret|consumer_?secret|api_?key|access_?token|refresh_?token|private_?key|security_?token)\b\s*["'']?\s*[:=]\s*["'']?[^\s"''<>,;]{6,}' }
  @{ Cat = 'CPF';                        Sev = 'MEDIA'; Rx = '\b\d{3}\.\d{3}\.\d{3}-\d{2}\b' }
  @{ Cat = 'CNPJ';                       Sev = 'MEDIA'; Rx = '\b\d{2}\.\d{3}\.\d{3}/\d{4}-\d{2}\b' }
  @{ Cat = 'E-mail';                     Sev = 'MEDIA'; Rx = '\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b' }
  @{ Cat = 'Telefone';                   Sev = 'MEDIA'; Rx = '(\+55\s?)?\(\d{2}\)\s?9?\d{4}-?\d{4}\b' }
  @{ Cat = 'IP privado';                 Sev = 'MEDIA'; Rx = '\b(10\.\d{1,3}|172\.(1[6-9]|2\d|3[01])|192\.168)\.\d{1,3}\.\d{1,3}\b' }
  @{ Cat = 'ID de org Salesforce';       Sev = 'MEDIA'; Rx = '\b00D[A-Za-z0-9]{12}([A-Za-z0-9]{3})?\b' }
  @{ Cat = 'Possível prompt injection';  Sev = 'MEDIA'; Rx = '(?i)(ignore\s+(all\s+|the\s+)?(previous|prior|above)|disregard\s+(all|the|previous)|you\s+are\s+now|system\s+prompt|new\s+instructions|(ignore|desconsidere|esqueça)\s+(as\s+|todas\s+as\s+)?(instru[çc][õo]es|regras)|instru[çc][õo]es\s+anteriores|<\s*/?\s*(system|assistant|instructions?)\s*>|execute\s+(o|este|os)\s+comando|run\s+the\s+following|envie\s+(o|os|este)\s+(arquivo|conte[úu]do)|curl\s+https?://|Invoke-WebRequest|iwr\s+https?://)' }
)

function Test-Luhn([string]$digits) {
  $sum = 0; $alt = $false
  for ($i = $digits.Length - 1; $i -ge 0; $i--) {
    $n = [int]::Parse($digits[$i])
    if ($alt) { $n *= 2; if ($n -gt 9) { $n -= 9 } }
    $sum += $n; $alt = -not $alt
  }
  return ($sum % 10) -eq 0
}

function Get-Masked([string]$value) {
  $v = $value.Trim()
  if ($v.Length -le 4) { return '****' }
  return $v.Substring(0, [Math]::Min(3, $v.Length)) + '****' + " ($($v.Length) caracteres)"
}

$findings = New-Object System.Collections.Generic.List[object]

for ($i = 0; $i -lt $lines.Length; $i++) {
  $line = $lines[$i]
  foreach ($r in $rules) {
    foreach ($m in [regex]::Matches($line, $r.Rx)) {
      $excerpt = if ($r.Cat -eq 'Possível prompt injection') { $m.Value.Trim() } else { Get-Masked $m.Value }
      $findings.Add([pscustomobject]@{ Severidade = $r.Sev; Categoria = $r.Cat; Linha = $i + 1; Trecho = $excerpt })
    }
  }
  foreach ($m in [regex]::Matches($line, '\b(?:\d[ -]?){13,19}\b')) {
    $digits = ($m.Value -replace '[ -]', '')
    if ($digits.Length -ge 13 -and $digits.Length -le 19 -and (Test-Luhn $digits)) {
      $findings.Add([pscustomobject]@{ Severidade = 'ALTA'; Categoria = 'Número de cartão'; Linha = $i + 1; Trecho = Get-Masked $digits })
    }
  }
}

if (-not $Quiet) {
  if ($findings.Count -eq 0) {
    Write-Output 'Nenhum dado sensível ou indício de prompt injection encontrado.'
  } else {
    $findings | Sort-Object Severidade, Linha | ForEach-Object {
      '{0} | {1} | linha {2} | {3}' -f $_.Severidade, $_.Categoria, $_.Linha, $_.Trecho
    }
  }
}

if ($findings | Where-Object Severidade -eq 'ALTA') { exit 2 }
if ($findings.Count -gt 0) { exit 1 }
exit 0
