<#
.SYNOPSIS
  Lê um package.xml e devolve, em JSON, cada tipo (<name>) com seus membros, objeto pai e Label.

.DESCRIPTION
  A Label é obtida no arquivo de metadado correspondente em force-app/main/default.
  Membros comentados no XML são ignorados (não fazem parte do deploy).
  Quando o metadado não possui Label (ex.: ApexClass) ou o arquivo não existe, retorna "N/A"
  e preenche "source" com "sem-label" ou "nao-encontrado".

  Travas de segurança:
  • O XML é lido sem DTD e sem resolução de entidades externas (bloqueia XXE e "billion laughs").
  • O package.xml e a pasta de metadados precisam estar dentro do repositório Git.
  • Tipos e membros com caracteres de caminho, curingas ou "..", ou que resolvam para fora da
    pasta de metadados, são recusados (source = "recusado") e nenhum arquivo é lido para eles.
  • Labels são sanitizadas (sem caracteres de controle, até 255 caracteres) e entregues também
    já escapadas para HTML (labelHtml, apiNameHtml, objetoHtml).

.EXAMPLE
  powershell -File Get-PackageLabels.ps1 -PackageXml "manifest\Desenvolvimentos\CPCC-2357\DEV_CPCC-2357.xml"
#>
param(
  [Parameter(Mandatory = $true)][string]$PackageXml,
  [string]$MetadataRoot
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ─────────── Leitura segura de XML ───────────
function Read-SafeXml([string]$file) {
  $settings = New-Object System.Xml.XmlReaderSettings
  $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
  $settings.XmlResolver = $null
  $settings.MaxCharactersFromEntities = 0
  $settings.MaxCharactersInDocument = 50MB
  $reader = [System.Xml.XmlReader]::Create($file, $settings)
  try {
    $doc = New-Object System.Xml.XmlDocument
    $doc.XmlResolver = $null
    $doc.Load($reader)
    return $doc
  } finally { $reader.Dispose() }
}

function Test-Inside([string]$path, [string]$root) {
  $full = [System.IO.Path]::GetFullPath($path).TrimEnd('\', '/')
  $base = [System.IO.Path]::GetFullPath($root).TrimEnd('\', '/')
  return $full.Equals($base, [StringComparison]::OrdinalIgnoreCase) -or
         $full.StartsWith($base + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)
}

function Get-CleanText([string]$text) {
  if (-not $text) { return $text }
  $t = ($text -replace '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]', '') -replace '\s+', ' '
  $t = $t.Trim()
  if ($t.Length -gt 255) { $t = $t.Substring(0, 255) + '…' }
  return $t
}

function ConvertTo-Html([string]$text) { return [System.Net.WebUtility]::HtmlEncode($text) }

# ─────────── Validação das entradas ───────────
$pkgItem = Get-Item -LiteralPath $PackageXml
if ($pkgItem.Extension -ne '.xml') { throw 'O pacote precisa ser um arquivo .xml.' }
if ($pkgItem.Length -gt 2MB) { throw 'package.xml maior que 2 MB: leitura recusada.' }

$repo = $null; try { $repo = (& git -C $pkgItem.DirectoryName rev-parse --show-toplevel 2>$null) } catch { $repo = $null }
if (-not $repo) { throw 'O package.xml precisa estar dentro de um repositório Git.' }
$repo = [System.IO.Path]::GetFullPath($repo)

if (-not $MetadataRoot) { $MetadataRoot = Join-Path $repo 'force-app\main\default' }
$MetadataRoot = [System.IO.Path]::GetFullPath($MetadataRoot)
if (-not (Test-Inside $MetadataRoot $repo)) { throw 'MetadataRoot precisa estar dentro do repositório.' }
if (-not (Test-Path -LiteralPath $MetadataRoot -PathType Container)) { throw "Pasta de metadados não encontrada: $MetadataRoot" }

# Tipo => caminho relativo ({0} = membro inteiro, {1} = parte antes do ponto, {2} = parte depois do ponto) e tags de label
$map = @{
  'Flow'                     = @('flows\{0}.flow-meta.xml', 'label')
  'CustomObject'             = @('objects\{0}\{0}.object-meta.xml', 'label')
  'CustomField'              = @('objects\{1}\fields\{2}.field-meta.xml', 'label')
  'RecordType'               = @('objects\{1}\recordTypes\{2}.recordType-meta.xml', 'label')
  'ListView'                 = @('objects\{1}\listViews\{2}.listView-meta.xml', 'label')
  'WebLink'                  = @('objects\{1}\webLinks\{2}.webLink-meta.xml', 'masterLabel')
  'ValidationRule'           = @('objects\{1}\validationRules\{2}.validationRule-meta.xml', '')
  'FieldSet'                 = @('objects\{1}\fieldSets\{2}.fieldSet-meta.xml', 'label')
  'CustomMetadata'           = @('customMetadata\{0}.md-meta.xml', 'label')
  'Queue'                    = @('queues\{0}.queue-meta.xml', 'name')
  'Role'                     = @('roles\{0}.role-meta.xml', 'name')
  'Group'                    = @('groups\{0}.group-meta.xml', 'name')
  'Bot'                      = @('bots\{0}\{0}.bot-meta.xml', 'label')
  'BotVersion'               = @('bots\{1}\{1}.bot-meta.xml', 'label')
  'PermissionSet'            = @('permissionsets\{0}.permissionset-meta.xml', 'label')
  'PermissionSetGroup'       = @('permissionsetgroups\{0}.permissionsetgroup-meta.xml', 'label')
  'CustomPermission'         = @('customPermissions\{0}.customPermission-meta.xml', 'label')
  'LightningComponentBundle' = @('lwc\{0}\{0}.js-meta.xml', 'masterLabel')
  'FlexiPage'                = @('flexipages\{0}.flexipage-meta.xml', 'masterLabel')
  'QuickAction'              = @('quickActions\{0}.quickAction-meta.xml', 'label')
  'CustomTab'                = @('tabs\{0}.tab-meta.xml', 'label')
  'ApexPage'                 = @('pages\{0}.page-meta.xml', 'label')
  'ApexComponent'            = @('components\{0}.component-meta.xml', 'label')
  'EmailTemplate'            = @('email\{0}.email-meta.xml', 'name')
  'GlobalValueSet'           = @('globalValueSets\{0}.globalValueSet-meta.xml', 'masterLabel')
  'GenAiFunction'            = @('genAiFunctions\{0}\{0}.genAiFunction-meta.xml', 'masterLabel')
  'GenAiPlannerBundle'       = @('genAiPlannerBundles\{0}\{0}.genAiPlannerBundle', 'masterLabel')
  'GenAiPromptTemplate'      = @('genAiPromptTemplates\{0}.genAiPromptTemplate-meta.xml', 'masterLabel')
  'AiAuthoringBundle'        = @('aiAuthoringBundles\{0}\{0}.bundle-meta.xml', 'label|masterLabel')
  'ServiceChannel'           = @('serviceChannels\{0}.serviceChannel-meta.xml', 'label')
  'QueueRoutingConfig'       = @('queueRoutingConfigs\{0}.queueRoutingConfig-meta.xml', 'label')
  'ServicePresenceStatus'    = @('servicePresenceStatuses\{0}.servicePresenceStatus-meta.xml', 'label')
  'MessageChannel'           = @('messageChannels\{0}.messageChannel-meta.xml', 'masterLabel')
  'CustomNotificationType'   = @('notificationtypes\{0}.notiftype-meta.xml', 'customNotifTypeName|masterLabel')
  'CustomApplication'        = @('applications\{0}.app-meta.xml', 'label')
  'Report'                   = @('reports\{0}.report-meta.xml', 'name')
  'Dashboard'                = @('dashboards\{0}.dashboard-meta.xml', 'title')
  'ApexClass'                = @('classes\{0}.cls-meta.xml', '')
  'ApexTrigger'              = @('triggers\{0}.trigger-meta.xml', '')
  'AuraDefinitionBundle'     = @('aura\{0}', '')
  'StaticResource'           = @('staticresources\{0}.resource-meta.xml', '')
  'Layout'                   = @('layouts\{0}.layout-meta.xml', '')
}

# Tipos cujo membro "A.B" representa Objeto.Item
$childTypes = @('CustomField', 'RecordType', 'ListView', 'WebLink', 'ValidationRule', 'FieldSet', 'CustomMetadata')
# Tipos que usam pasta no nome do membro (Pasta/Item)
$folderTypes = @('EmailTemplate', 'Report', 'Dashboard', 'Document')

function Test-TypeName([string]$type) { return $type -match '^[A-Za-z][A-Za-z0-9]{0,79}$' }

function Test-MemberName([string]$type, [string]$member) {
  if ($member.Length -gt 255) { return $false }
  if ($member -match '[\x00-\x1F\x7F\\:*?"<>|\[\]]') { return $false }   # caminho, curinga, controle
  if ($member -match '(^|[/.])\.\.' -or $member -match '\.\.([/.]|$)') { return $false } # ".."
  if ($member.StartsWith('/') -or $member.StartsWith('.') -or $member.Trim() -ne $member) { return $false }
  if ($member.Contains('/') -and ($folderTypes -notcontains $type)) { return $false }
  return $true
}

function Read-RootTag([string]$file, [string]$tags) {
  if (-not $tags) { return $null }
  try { $doc = Read-SafeXml $file } catch { return $null }
  foreach ($t in $tags.Split('|')) {
    $node = $doc.DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq $t } | Select-Object -First 1
    if ($node -and $node.InnerText.Trim()) { return $node.InnerText.Trim() }
  }
  return $null
}

function Resolve-CustomLabel([string]$member) {
  $file = Join-Path $MetadataRoot 'labels\CustomLabels.labels-meta.xml'
  if (-not (Test-Path -LiteralPath $file)) { return $null }
  try { $doc = Read-SafeXml $file } catch { return $null }
  $node = $doc.DocumentElement.ChildNodes | Where-Object { $_.LocalName -eq 'labels' -and $_.fullName -eq $member } | Select-Object -First 1
  if ($node) { return $node.shortDescription }
  return $null
}

function New-Result([string]$type, [string]$member) {
  $dot = $member.IndexOf('.')
  $isChild = ($childTypes -contains $type) -and $dot -gt 0
  return [ordered]@{
    member  = $member
    objeto  = if ($isChild) { $member.Substring(0, $dot) } else { 'N/A' }
    apiName = if ($isChild) { $member.Substring($dot + 1) } else { $member }
    label   = 'N/A'
    source  = 'nao-encontrado'
  }
}

function Resolve-Member([string]$type, [string]$member) {
  $result = New-Result $type $member

  if ($member -eq '*') { $result.label = 'Todos'; $result.source = 'curinga'; return $result }

  if (-not (Test-TypeName $type) -or -not (Test-MemberName $type $member)) {
    $result.source = 'recusado'
    return $result
  }

  $dot = $member.IndexOf('.')
  $parent = if ($dot -gt 0) { $member.Substring(0, $dot) } else { $member }
  $child  = if ($dot -gt 0) { $member.Substring($dot + 1) } else { $member }

  if ($type -eq 'CustomLabel') {
    $l = Resolve-CustomLabel $member
    if ($l) { $result.label = $l; $result.source = 'labels\CustomLabels.labels-meta.xml' }
    return $result
  }

  if ($map.ContainsKey($type)) {
    $rel = $map[$type][0] -f $member, $parent, $child
    $file = Join-Path $MetadataRoot $rel
    if (-not (Test-Inside $file $MetadataRoot)) { $result.source = 'recusado'; return $result }
    if (Test-Path -LiteralPath $file) {
      $result.source = 'sem-label'
      $l = Read-RootTag $file $map[$type][1]
      if ($l) { $result.label = $l; $result.source = $rel }
      return $result
    }
  }

  # Busca genérica pelo nome do membro (nome já validado: sem curingas nem separadores)
  $leaf = if ($dot -gt 0) { $child } else { $member }
  if ($leaf.Contains('/')) { $leaf = $leaf.Substring($leaf.LastIndexOf('/') + 1) }
  $found = Get-ChildItem -LiteralPath $MetadataRoot -Recurse -File -Filter "$leaf.*-meta.xml" -ErrorAction SilentlyContinue |
    Select-Object -First 1
  if ($found -and (Test-Inside $found.FullName $MetadataRoot)) {
    $result.source = 'sem-label'
    $l = Read-RootTag $found.FullName 'label|masterLabel|name'
    if ($l) { $result.label = $l; $result.source = $found.FullName.Substring($MetadataRoot.Length + 1) }
  }
  return $result
}

function Add-HtmlFields($r) {
  $r.label = Get-CleanText $r.label
  $r['labelHtml']   = ConvertTo-Html $r.label
  $r['apiNameHtml'] = ConvertTo-Html $r.apiName
  $r['objetoHtml']  = ConvertTo-Html $r.objeto
  return $r
}

# ─────────── Processamento ───────────
$pkg = Read-SafeXml $pkgItem.FullName
$root = $pkg.DocumentElement

$types = @()
$refused = 0
foreach ($t in ($root.ChildNodes | Where-Object { $_.LocalName -eq 'types' })) {
  $nameNode = $t.ChildNodes | Where-Object { $_.LocalName -eq 'name' } | Select-Object -First 1
  $name = if ($nameNode) { Get-CleanText $nameNode.InnerText } else { '' }
  $members = @($t.ChildNodes | Where-Object { $_.LocalName -eq 'members' } | ForEach-Object { $_.InnerText.Trim() } | Where-Object { $_ })
  $resolved = @($members | ForEach-Object { Add-HtmlFields (Resolve-Member $name $_) })
  $refused += @($resolved | Where-Object { $_.source -eq 'recusado' }).Count
  $types += [ordered]@{
    name     = $name
    nameHtml = ConvertTo-Html $name
    members  = $resolved
  }
}

$titleNode   = $root.ChildNodes | Where-Object { $_.LocalName -eq 'title' } | Select-Object -First 1
$versionNode = $root.ChildNodes | Where-Object { $_.LocalName -eq 'version' } | Select-Object -First 1
$title = if ($titleNode) { Get-CleanText $titleNode.InnerText } else { $null }

$out = [ordered]@{
  title        = $title
  titleHtml    = ConvertTo-Html $title
  version      = if ($versionNode) { Get-CleanText $versionNode.InnerText } else { $null }
  metadataRoot = $MetadataRoot.Substring($repo.Length).TrimStart('\', '/')
  recusados    = $refused
  types        = $types
}

$out | ConvertTo-Json -Depth 6
