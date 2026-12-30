# Skill `spec-tecnica` – Guia de Uso

Esta skill do Claude Code gera a **documentação técnica (SPEC) de implantação Salesforce** de um card. Ela produz dois arquivos:

- **HTML** com folhas A4, cabeçalho em todas as páginas e quebra automática de conteúdo.
- **PDF** com texto selecionável, sem título, data, hora ou caminho do navegador.

> **Escopo restrito:** a skill apenas gera documentação. Ela **não** faz deploy, commit nem consultas ou leitura de registros, locais ou remotos (ver [1.2](#12-o-que-a-skill-não-faz)).

> **Manutenções:** veja o que mudou na skill no [CHANGELOG.md](https://github.com/AndrielyssonBarbosa15/claude-code-skills/blob/main/CHANGELOG.md) do repositório.

---

## Sumário

1. [Pré-requisitos](#1-pré-requisitos)
2. [Preparar a pasta do card (melhor resultado)](#2-preparar-a-pasta-do-card-melhor-resultado)
3. [Formas de utilizar a skill](#3-formas-de-utilizar-a-skill)
4. [Parâmetros aceitos](#4-parâmetros-aceitos)
5. [O que a skill gera](#5-o-que-a-skill-gera)
6. [Uso dos scripts sem o Claude](#6-uso-dos-scripts-sem-o-claude)
7. [Revisões e ajustes após a geração](#7-revisões-e-ajustes-após-a-geração)
8. [Boas práticas](#8-boas-práticas)
9. [Solução de problemas](#9-solução-de-problemas)
10. [Estrutura da skill](#10-estrutura-da-skill)
11. [Segurança](#11-segurança)

---

## 1. Pré-requisitos

| Item | Detalhe |
|---|---|
| Claude Code | CLI, extensão do VS Code ou app desktop, aberto na raiz do repositório |
| Skill | A pasta `spec-tecnica` deve ficar dentro da pasta `C:\Users\<<Seu Usuário>>\.claude\skills\` |
| Navegador | Microsoft Edge ou Google Chrome instalado (para gerar o PDF) |
| Branch | Branch ou projeto do desenvolvimento em checkout (para que as Labels sejam encontradas) |

> A skill fica disponível após abrir uma **nova sessão** do Claude Code. Para conferir, digite `/` no chat e procure `spec-tecnica`.

### 1.1 Instalação

Arquivos baixados pelo navegador (ZIP do GitHub), pelo Teams ou por e-mail recebem do Windows a marca "baixado da internet". Com a política `RemoteSigned` da empresa, aplicada por GPO, scripts `.ps1` marcados e sem assinatura **não executam**, e o `-ExecutionPolicy Bypass` da skill não supera essa política. Instale de uma das formas abaixo.

**Opção A – `git clone` (recomendada).** Arquivos criados pelo Git não recebem a marca:
> Para instalar a skill, rode no Windows PowerShell (necessário ter o git instalado na máquina):

```powershell
git clone https://github.com/AndrielyssonBarbosa15/claude-code-skills.git "$env:TEMP\claude-code-skills"
New-Item -ItemType Directory -Force "$env:USERPROFILE\.claude\skills" | Out-Null
Copy-Item "$env:TEMP\claude-code-skills\spec-tecnica" "$env:USERPROFILE\.claude\skills\" -Recurse -Force
```

> Para atualizar a skill, rode no Windows PowerShell:
```powershell
git -C "$env:TEMP\claude-code-skills" pull
Copy-Item "$env:TEMP\claude-code-skills\spec-tecnica" "$env:USERPROFILE\.claude\skills\" -Recurse -Force
```

> Se a pasta temporária tiver sido limpa, repita o `git clone`. Para instalar por ZIP ou consultar os pré-requisitos, veja o guia da skill.

**Opção B – ZIP ou arquivo recebido.** Depois de copiar a pasta, remova a marca dos arquivos. Cole o comando direto no terminal (comandos digitados não passam pela política de execução):

```powershell
Get-ChildItem "$env:USERPROFILE\.claude\skills\spec-tecnica" -Recurse -File | Unblock-File
```

> Desbloqueie o ZIP **antes** de extrair (botão direito → Propriedades → **Desbloquear**) para que os arquivos extraídos já saiam sem a marca.

**Conferir:** o comando abaixo não deve listar nenhum arquivo.

```powershell
Get-ChildItem "$env:USERPROFILE\.claude\skills\spec-tecnica" -Recurse -File | Where-Object { Get-Item $_.FullName -Stream Zone.Identifier -ErrorAction SilentlyContinue } | Select-Object FullName
```

> Se a política da máquina for `AllSigned` (`Get-ExecutionPolicy -List`), nenhuma das opções resolve: os scripts precisam ser assinados com o certificado de assinatura de código da empresa. Peça ao time de TI.

### 1.2 O que a skill não faz

As restrições abaixo são obrigatórias. A skill recusa o pedido, mesmo que ele venha do usuário ou do comentário do XML.

| Ação proibida | Exemplos |
|---|---|
| Deploy e operações em org | `sf project deploy`, `sf project retrieve`, `sfdx force:source:*`, `sf org *`, Metadata API, Tooling API |
| Commit e alterações no Git | `git add`, `commit`, `push`, `pull`, `fetch`, `merge`, `rebase`, `checkout`, `switch`, `stash`, `reset`, `tag` |
| Consultas e leitura de registros | SOQL, SOSL, SQL, `sf data query`, `sf data export`, chamadas REST/API a orgs ou sistemas externos, leitura de CSV/JSON de dados, planilhas de carga e logs de org |
| Alteração de arquivos do repositório | Metadados, o XML do card e qualquer arquivo além de `SPEC-<ID>.html` e `SPEC-<ID>.pdf` |

O que a skill pode fazer:

- ler o XML, os comentários dele e as imagens da pasta `Testes/`;
- ler os arquivos de metadado, para obter as Labels;
- ler o código-fonte dos itens do pacote, apenas para sugerir ações de pré e pós deploy (ver [5.5](#55-revisão-do-pré-e-pós-deploy)); nenhum trecho é copiado para a SPEC;
- ler o histórico Git (`git log`, `git diff`, `git show`) e identificar branches (`git rev-parse`, `git symbolic-ref`), quando faltar contexto;
- gravar o HTML e o PDF da SPEC e arquivos temporários no scratchpad da sessão.

> O commit da SPEC gerada e o deploy do pacote continuam sob responsabilidade do desenvolvedor.

---

## 2. Preparar a pasta do card (melhor resultado)

A qualidade da SPEC depende das informações da pasta do card. Use uma estrutura parecida com esta:

```
manifest/Desenvolvimentos/CPCC-XXXX_NomeDoCard/
├── DEV_CPCC-XXXX.xml         ← pacote do desenvolvimento
└── Testes/                   ← evidências de teste (opcional)
    ├── 01NomeDoTeste.png
    ├── 02OutroTeste.png
    └── ...
```

### 2.1 Modelo de XML de desenvolvimento recomendado

```xml
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Package xmlns="http://soap.sforce.com/2006/04/metadata">
    <title>CPCC-XXXX - Título do card</title>

    <types>
        <members>MinhaClasse</members>
        <name>ApexClass</name>
    </types>

    <types>
        <members>Meu_Flow</members>
        <name>Flow</name>
    </types>

    <version>67.0</version>
</Package>

<!--
Branch: CPCC-XXXX_NomeDoCard
Empresa: Nome da Empresa

CONTEXTO:
Descrição do cenário atual e do problema.

O QUE PRECISAMOS FAZER
Como <persona>,
Quero <necessidade>
Para que <benefício>.

CRITÉRIOS DE ACEITE PRODUTO
Critério #1 - Título do critério:
Detalhes do critério.

Critério #2 - Título do critério:
Detalhes do critério.

PRÉ DEPLOY:
Ações a executar antes da implantação (ou deixe em branco).

PÓS DEPLOY:
Ativar o Flow Meu_Flow.
Chave Chave_Status.MinhaChave: LIGADA.
-->
```

### 2.2 Como cada informação é usada

| Informação no XML | Onde aparece na SPEC | Se estiver ausente |
|---|---|---|
| `<title>` | Cabeçalho → Card | Usa o nome da pasta |
| `<types>` / `<members>` / `<name>` | Seção 2 (Itens Desenvolvidos) e Seção 3 (Pacote) | — (obrigatório) |
| Membros comentados (`<!-- <members>…` ) | **Não** aparecem: não fazem parte do deploy | — |
| `Empresa:` ou `Cliente:` | Logo do cabeçalho | **A skill pergunta a você** |
| `Branch:` | Base para o resumo pelo versionamento | Usa a branch atual |
| `CONTEXTO` | 1.1 Contexto | Resumo gerado pelo histórico Git |
| `O QUE PRECISAMOS FAZER` | 1.2 O Que Precisamos Fazer | Resumo gerado pelo histórico Git |
| `CRITÉRIOS DE ACEITE` | 1.3 Critérios de Aceite | Subseção omitida |
| `PRÉ DEPLOY` / `PÓS DEPLOY` | Seções 4 e 5, em tabelas | Ações padrão por tipo de metadado, ou "Não há ações" |
| Links (Figma etc.) | Parágrafo "Referências" na Seção 1 | — |
| Pasta `Testes/` com imagens | Seção 6 (Testes do Desenvolvedor) | Seção 6 omitida |

### 2.3 Nome das imagens de teste

As imagens entram em **ordem alfabética**. Use um prefixo numérico e um nome descritivo, pois a skill usa o nome para montar o título do teste:

| Bom | Ruim |
|---|---|
| `01ProtocoloTransferido.png` | `image (3).png` |
| `02APISolicitacao.png` | `Captura de tela 2026-12-01.png` |
| `03EmailEnviado.png` | `print.png` |

---

## 3. Formas de utilizar a skill

### 3.1 Comando direto com o caminho do XML de desenvolvimento (recomendado)

```
/spec-tecnica manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/DEV_CPCC-2357.xml
```

### 3.2 Comando com parâmetros do cabeçalho

Informe os parâmetros no mesmo comando para evitar perguntas e valores padrão:

```
/spec-tecnica manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/DEV_CPCC-2357.xml Empresa="Nome da Empresa" P.O.="Nome do P.O." Desenvolvedor="Seu Nome" Versão="V 1.1"
```

### 3.3 Arquivo anexado com `@`

No chat, digite `@` e selecione o XML. Assim o arquivo vai anexado ao pedido:

```
/spec-tecnica @manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/DEV_CPCC-2357.xml Empresa=Nome da Empresa
```

### 3.4 Arquivo aberto no VS Code

Com o XML aberto no editor, basta pedir:

```
/spec-tecnica do arquivo aberto
```

> A extensão do VS Code informa ao Claude qual arquivo está aberto. Para garantir, prefira citar o caminho ou usar `@`.

### 3.5 Pedido em linguagem natural (acionamento automático)

Não é preciso digitar o comando. O Claude carrega a skill quando o pedido corresponde à descrição dela:

```
Gera a SPEC do card CPCC-2357, cliente Nome do Cliente.
```
```
Monta a documentação técnica de implantação do DEV_CPCC-2357.xml.
```
```
Preciso da spec técnica desse pacote em PDF: @manifest/.../DEV_CPCC-2357.xml
```

### 3.6 Lista de itens desenvolvidos (sem XML de desenvolvimento)

Quando não houver XML, liste os itens no formato `Tipo: membro`:

```
/spec-tecnica
Card: CPCC-2400 - Ajuste na fila de cancelamento
Empresa: Nome da Empresa
Itens:
- Flow: 
    - Buscar_CEP
    - ValidarCPF
- ApexClass: 
    - ProtocoloService
    - ProtocoloDAO
- CustomField: 
    - Case.DescontoDevolucao__c
- CustomMetadata: 
    - Chave_Status.Validar_Documento
Contexto: <texto>
Pós deploy: ativar os flows listados.
```

> Sem uma pasta de destino, informe onde salvar: `Salvar em: manifest/Desenvolvimentos/CPCC-2400_Fila`.

### 3.7 Contexto informado no prompt

Se o XML não tiver comentário, envie o contexto no próprio pedido:

```
/spec-tecnica @manifest/.../DEV_CPCC-2400.xml Empresa=Nome da Empresa
Contexto: <texto do card>
Critérios de aceite:
    1. <critério>
    2. <critério>
```

### 3.8 Contexto gerado pelo versionamento

Sem contexto no XML e no prompt, a skill lê o histórico Git da branch (`git log` e `git diff --stat` contra a branch principal do repositório, como `main` ou `master`, detectada automaticamente; se não for possível identificá-la, a skill pergunta). Com isso, gera o Contexto e o "O Que Precisamos Fazer" e omite os Critérios de Aceite. Para melhorar o resultado:

- Escreva mensagens de commit descritivas.
- Indique a branch no comentário do XML (`Branch: CPCC-XXXX_...`) ou no pedido:

```
/spec-tecnica @manifest/.../DEV_CPCC-2400.xml Empresa= Nome da Empresa Branch=CPCC-2400_Fila
```

### 3.9 Pré e pós deploy detalhados

Descreva as ações e os valores esperados para que a skill monte as tabelas das Seções 4 e 5:

```
/spec-tecnica @manifest/.../DEV_CPCC-2400.xml Empresa=Nome da Empresa
Pré deploy: desativar o flow Validar_Cancelamento.
Pós deploy:
    - Ativar os flows Validar_Cancelamento e Valida_Chave_Cancelamento.
    - Chaves Chave_Status: ChaveCompras DESLIGADA; Validar_Documento LIGADA.
    - Ativar a versão 47 do bot.
```

### 3.10 Nova versão de uma SPEC existente

Se já existir `SPEC-<ID>.html` na pasta, a skill incrementa a versão (V 1.0 → V 1.1). Para definir a versão manualmente:

```
/spec-tecnica @manifest/.../DEV_CPCC-2357.xml Versão="V 2.0"
```

### 3.11 Somente gerar o PDF de um HTML pronto

```
Gera o PDF de manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/SPEC-CPCC-2357.html
```

Ou execute o script diretamente (ver [seção 6](#6-uso-dos-scripts-sem-o-claude)).

### 3.12 Vários cards em sequência

```
/spec-tecnica gere a SPEC de cada XML abaixo, todos do cliente Nome do Cliente:
@manifest/Desenvolvimentos/CPCC-2338_MonitoramentoCancelAutomatico/DEV-CPCC-2338.xml
@manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/DEV_CPCC-2357.xml
```

---

## 4. Parâmetros aceitos

Informe os parâmetros no pedido, em qualquer ordem, como `Chave=valor` ou em texto livre.

| Parâmetro | Exemplo | Obrigatório | Padrão |
|---|---|---|---|
| Caminho do XML ou lista de itens | `@manifest/.../DEV_CPCC-2357.xml` | Sim | — |
| `Empresa` / `Cliente` | `Empresa="Nome da Empresa"` | Sim* | Pergunta ao usuário |
| `P.O.` | `P.O.="Nome do P.O."` | Não | Valor padrão do `SKILL.md` |
| `Desenvolvedor` | `Desenvolvedor="Seu Nome"` | Não | Valor padrão do `SKILL.md` |
| `Versão` | `Versão="V 1.1"` | Não | `V 1.0` ou incremento automático |
| `Módulo` | `Módulo="Nome do Módulo"` | Não | `Valor padrão do SKILL.md` |
| `Branch` | `Branch=CPCC-2357_Dev1PFase2` | Não | Branch do comentário do XML ou atual |
| `Contexto`, `Critérios`, `Pré deploy`, `Pós deploy` | texto livre | Não | Comentário do XML |
| `Salvar em` | `Salvar em: manifest/...` | Só sem XML | Pasta do XML |

\* Se não estiver no pedido nem no XML (`Empresa:` / `Cliente:`), a skill pergunta antes de continuar.

> **Dica:** para não informar o Desenvolvedor e o P.O. em todo pedido, edite os valores padrão na tabela "Entradas" do [SKILL.md](SKILL.md).

---

## 5. O que a skill gera

Os arquivos ficam na pasta do XML:

```
manifest/Desenvolvimentos/CPCC-XXXX_NomeDoCard/
├── DEV_CPCC-XXXX.xml
├── SPEC-CPCC-XXXX.html   ← documento paginado (abre no navegador)
├── SPEC-CPCC-XXXX.pdf    ← PDF A4 com texto selecionável
└── Testes/
```

### 5.1 Estrutura do documento

| Seção | Conteúdo |
|---|---|
| Cabeçalho (todas as páginas) | Logo da empresa, Card, Módulo, Data, Desenvolvedor, P.O., Versão |
| 1. Objetivo | 1.1 Contexto · 1.2 O Que Precisamos Fazer · 1.3 Critérios de Aceite |
| 2. Itens Desenvolvidos | Uma subseção por tipo (`2.1 ApexClass`, `2.2 Flow`…), com `#`, Objeto (quando aplicável), ApiName e **Label** |
| 3. Pacote de Implantação | `package.xml` com destaque de sintaxe, sem comentários |
| 4. Pré Deploy | Resumo das etapas + tabela por etapa, ou "Não há ações" |
| 5. Pós Deploy | Resumo das etapas (Ação, Tipo Manual/Automático, Executor) + tabela por etapa com situação esperada |
| 6. Testes do Desenvolvedor | Uma evidência por imagem da pasta `Testes/`, com título e descrição |
| Rodapé | "Página X de Y" |

### 5.2 Regras de paginação

- Todas as páginas têm tamanho A4 (210 × 297 mm), na tela e no PDF.
- Uma subseção que não cabe no espaço restante passa **inteira** para a página seguinte.
- Títulos de seção nunca ficam sozinhos no fim da página.
- Tabelas, listas e o pacote maiores que uma página inteira são divididos. A tabela repete o cabeçalho e o título ganha "(continuação)".
- Não há blocos ou espaços vazios entre as seções.

### 5.3 Etapas de execução

| # | Etapa | O que acontece |
|---|---|---|
| 0 | Validar a logo | Obtém a empresa/cliente do pedido ou do XML; sem o dado, pergunta ao usuário |
| 1 | Ler o pacote | Lista os itens do XML e resolve as Labels pelos arquivos de metadado |
| 2 | Montar o contexto | Usa o comentário do XML, o pedido ou, na falta deles, o histórico Git |
| 3 | Gerar o HTML | Copia o modelo **inteiro** e preenche a cópia |
| 4 | Validar a estrutura | Confere CSS, cabeçalho, logo, `<main>`, script de paginação e marcadores (ver 5.4) |
| 5 | Gerar o PDF | Imprime o HTML pelo Edge/Chrome headless |
| 6 | Revisar pré e pós deploy | Sugere ações manuais ou revisões para aprovação do usuário (ver 5.5) |
| 7 | Reportar | Apresenta o resumo final no chat (ver 5.6) |

### 5.4 Validação da estrutura do HTML

Antes de gerar o PDF, a skill verifica se o HTML manteve a estrutura do modelo. Essa validação evita HTML e PDF **sem formatação**, que ocorrem quando o CSS ou o cabeçalho são descartados na montagem do arquivo.

| Verificação | Critério |
|---|---|
| CSS no head | `<style>` completo dentro do `<head>` |
| Template do cabeçalho | Um único `<template id="header-tpl">` |
| Logo preenchida | Nome da empresa no `logo-brand` |
| Main único | Um único `<main id="doc-source">` e um único `</main>` |
| Script de paginação | Função `paginate` presente |
| Sem marcadores | Nenhum `{{` restante |

O PDF só é gerado quando todas as verificações retornam `OK`. Em seguida, a skill captura a primeira folha pelo Edge headless e confere se o cabeçalho, os títulos e as tabelas aparecem formatados.

> Para evitar o problema, a skill copia o modelo inteiro e edita a cópia. Ela não monta o HTML recortando o modelo por busca de texto.

### 5.5 Revisão do pré e pós deploy

Depois de montar as Seções 4 e 5, a skill revisa as ações como Arquiteto de Soluções e procura ações manuais que estejam faltando ou que mereçam revisão. A revisão usa apenas os itens do pacote e o código-fonte deles (somente leitura), os comentários do XML e o histórico Git; não consulta orgs nem registros.

As sugestões **não entram no documento automaticamente**. A skill apresenta uma pergunta de múltipla escolha, uma opção por sugestão, com o momento (pré ou pós deploy) e o motivo. Somente as sugestões aprovadas entram no HTML; em seguida, a skill valida a estrutura e gera o PDF novamente.

Exemplos de pontos revisados:

| Evidência no pacote ou no histórico | Sugestão |
|---|---|
| Classe `Schedulable` ou `Batchable` sem agendamento descrito | Agendar o job com o usuário correto e conferir em Trabalhos agendados |
| Classe com callout | Validar Remote Site Setting ou Named Credential no ambiente de destino |
| `CustomMetadata` de endpoint ou credencial | Revisar os valores para o ambiente de destino |
| Classe executada por integração, Flow ou Site | Conceder acesso à classe no perfil ou permission set do usuário |
| `CustomField` de lista de opções | Validar os valores por Record Type |
| `ValidationRule` alterada | Avaliar o impacto em integrações e processos automáticos |
| `LightningComponentBundle` ou `FlexiPage` | Verificar ativação da página e inclusão do componente |
| `Flow` novo ou alterado | Confirmar a versão ativa e desativar versões substituídas |
| Ação sem executor, ordem ou situação esperada | Pedir que o usuário complete o dado |

A lista completa está na seção "Revisão das ações" do [SKILL.md](SKILL.md). Sem sugestões pertinentes, a skill não pergunta e informa isso no resumo final.

### 5.6 Resumo final no chat

Ao terminar, a skill informa no chat:

- os caminhos do HTML e do PDF;
- o número de páginas;
- o resultado da validação da estrutura;
- os itens sem Label (`N/A`) ou não encontrados na branch;
- os campos do cabeçalho que usaram valor padrão;
- as sugestões de pré e pós deploy apresentadas, indicando as aprovadas e as recusadas.

---

## 6. Uso dos scripts sem o Claude

Os scripts funcionam de forma independente no PowerShell. Execute a partir da raiz do repositório.

### 6.1 Listar itens e Labels de um pacote

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE/.claude/skills/spec-tecnica/scripts/Get-PackageLabels.ps1" `
  -PackageXml "manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/DEV_CPCC-2357.xml"
```

A saída é um JSON com `title`, `version` e, para cada tipo, os membros com `objeto`, `apiName`, `label` e `source`:

| `source` | Significado |
|---|---|
| caminho do arquivo | Label encontrada nesse arquivo |
| `sem-label` | Metadado existe, mas não possui Label (ex.: ApexClass) |
| `nao-encontrado` | Metadado não existe na branch atual |
| `curinga` | Membro `*` |

Parâmetro opcional: `-MetadataRoot "<caminho>/force-app/main/default"`.

### 6.2 Gerar o PDF de um HTML

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE/.claude/skills/spec-tecnica/scripts/Export-SpecPdf.ps1" `
  -Html "manifest/Desenvolvimentos/CPCC-2357_Dev1PFase2/SPEC-CPCC-2357.html"
```

Parâmetros opcionais:
- `-Pdf "<caminho>.pdf"`: na pasta do HTML ou na pasta temporária.
- `-Screenshot "<caminho>.png"`: gera uma captura em vez do PDF. Use com `-Width` e `-Height`.

### 6.2.1 Verificar dados sensíveis e validar o HTML

```powershell
# Segredos, dados pessoais e prompt injection em qualquer arquivo de texto (valores mascarados)
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE/.claude/skills/spec-tecnica/scripts/Find-SensitiveData.ps1" -Path "<arquivo>"

# Estrutura + segurança + dados do HTML final (RESULTADO: OK | ALERTA | FALHA)
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE/.claude/skills/spec-tecnica/scripts/Test-SpecHtml.ps1" -Html "<pasta>/SPEC-<ID>.html"
```

### 6.3 Gerar o PDF manualmente (CTRL+P)

1. Abra o `SPEC-<ID>.html` no Edge ou Chrome e aguarde a paginação.
2. Pressione **CTRL+P**.
3. Configure:
   - **Destino:** Salvar como PDF
   - **Layout:** Retrato
   - **Margens:** Padrão ou Nenhuma
   - **Escala:** Padrão (100%)
   - **Gráficos de plano de fundo:** marcado
   - **Cabeçalhos e rodapés:** desmarcado (o modelo já os remove)
4. Clique em **Salvar**.

---

## 7. Revisões e ajustes após a geração

Peça ajustes na mesma conversa. A skill edita o HTML e gera o PDF novamente:

```
Na seção 1.1, inclua que a regra vale apenas para pedidos 3P.
```
```
Remova o item CaseRepository da seção 2 e do pacote.
```
```
No pós deploy, a chave Validar_Documento deve ficar DESLIGADA.
```
```
Troque o P.O. para "Nome do P.O." e gere o PDF novamente.
```
```
O Teste #2 mostra o retorno da API de solicitação; ajuste a descrição.
```

> Se editar o HTML manualmente, mantenha o conteúdo dentro de `<main id="doc-source">`, sem criar `<div class="page">`, e não remova o `<style>`, o `<template id="header-tpl">` nem o `<script>`. Depois, gere o PDF novamente pelo script ou com CTRL+P.

Para revisar as ações de implantação a qualquer momento, peça:

```
Revise o pré e o pós deploy da SPEC e sugira ações que estejam faltando.
```

---

## 8. Boas práticas

| Faça | Evite |
|---|---|
| Faça checkout da branch do desenvolvimento antes de gerar | Gerar em outra branch: as Labels saem como `N/A` |
| Preencha `CONTEXTO`, `O QUE PRECISAMOS FAZER` e `CRITÉRIOS` no comentário do XML | Deixar a skill depender só do histórico Git |
| Inclua `Empresa:` no comentário do XML | Responder à mesma pergunta em todo card |
| Descreva pré e pós deploy com os valores esperados | Esperar que a skill inclua ações deduzidas: ela apenas **sugere** e aguarda sua aprovação |
| Analise as sugestões de pré e pós deploy antes de aprovar | Aprovar todas sem conferir o ambiente de destino |
| Faça o commit da SPEC e o deploy do pacote você mesmo | Pedir à skill commit, deploy ou consulta de dados (ela recusa) |
| Comente os membros que não vão no deploy | Deixar no XML itens que não serão implantados |
| Nomeie as evidências com prefixo numérico e nome descritivo | Usar nomes genéricos de captura de tela |
| Use imagens recortadas na área relevante | Usar capturas da tela inteira com texto ilegível |
| Revise a SPEC no navegador antes de enviar o PDF | Enviar sem conferir Labels e critérios |

> **Regras fixas da skill:** ela usa somente o XML ou a lista informada, os comentários do XML, a pasta `Testes/` e, quando falta contexto, o histórico Git (somente leitura). Fora disso, consulta os arquivos de metadado para obter as Labels e o código-fonte dos itens do pacote para sugerir ações de pré e pós deploy. Ela não inventa informações, não faz deploy nem commit e não executa consultas ou leitura de registros.

---

## 9. Solução de problemas

| Sintoma | Causa | Solução |
|---|---|---|
| `/spec-tecnica` não aparece | Sessão aberta antes da criação da skill | Abra uma nova sessão do Claude Code |
| A skill pergunta o nome da empresa | `Empresa`/`Cliente` ausente no pedido e no XML | Responda, ou inclua `Empresa:` no comentário do XML |
| Labels como `N/A` | Metadado ausente na branch atual ou sem Label (ApexClass, Trigger) | Faça checkout da branch do desenvolvimento e gere novamente |
| Imagens não aparecem | Pasta diferente de `Testes/` ou HTML movido de pasta | Mantenha o HTML na pasta do XML, ao lado de `Testes/` |
| PDF com página em branco ou cortada | Escala ou margens alteradas no CTRL+P | Use escala 100% e margens padrão, ou o script `Export-SpecPdf.ps1` |
| PDF sem cores | "Gráficos de plano de fundo" desmarcado | Marque a opção no CTRL+P |
| `Microsoft Edge ou Google Chrome não encontrado` | Navegador fora do caminho padrão | Instale o Edge ou o Chrome no caminho padrão |
| Erro de execução de script ("não está assinado digitalmente" / scripts bloqueados) | Arquivos da skill marcados como "baixados da internet" e política `RemoteSigned` por GPO, que ignora o `-ExecutionPolicy Bypass` | Reinstale com `git clone` ou rode `Unblock-File` nos arquivos (ver [1.1](#11-instalação)) |
| Contexto genérico | XML sem comentário e commits pouco descritivos | Informe o contexto no pedido (seção 3.7) |
| HTML e PDF sem formatação (sem cabeçalho, cores e tabelas) | `<style>` ou `<template id="header-tpl">` descartado na montagem do HTML | A validação da seção 5.4 bloqueia esse caso; se ocorrer, peça para refazer o HTML a partir de uma nova cópia do modelo |
| Validação da estrutura com `FALHA` | HTML editado manualmente sem preservar a estrutura do modelo | Restaure o `<style>`, o cabeçalho, o `<main>` e o `<script>`, ou gere novamente |
| A skill recusa deploy, commit ou consulta | Ações fora do escopo da skill (seção 1.2) | Execute essas ações manualmente |

---

## 10. Estrutura da skill

```
%USERPROFILE%\.claude\skills\spec-tecnica\
├── README.md                    ← este guia
├── SKILL.md                     ← instruções que o Claude segue
├── SPEC-Modelo.html             ← modelo base (layout, paginação A4, cabeçalho)
└── scripts/
    ├── Get-PackageLabels.ps1    ← lê o package.xml e resolve as Labels (com travas de caminho e XML)
    ├── Find-SensitiveData.ps1   ← detecta segredos, dados pessoais e prompt injection
    ├── Test-SpecHtml.ps1        ← valida estrutura, segurança e dados do HTML
    └── Export-SpecPdf.ps1       ← gera o PDF/captura com o navegador isolado da rede
```

| Para alterar | Edite |
|---|---|
| Valores padrão (Desenvolvedor, P.O., Módulo) | Tabela "Entradas" do `SKILL.md` |
| Regras de conteúdo, seções e pré/pós deploy | `SKILL.md` |
| Cores, fontes, cabeçalho e layout | `SPEC-Modelo.html` (bloco `<style>` e `<template id="header-tpl">`) |
| Tipos de metadado e tags de Label | Tabela `$map` em `scripts/Get-PackageLabels.ps1` |
| Script de paginação do modelo | `<script>` do `SPEC-Modelo.html` **e** o hash da CSP (ver 11.3) |

> **Instalação:** instale a pasta `spec-tecnica` inteira em `%USERPROFILE%\.claude\skills\` conforme a [seção 1.1](#11-instalação) e abra uma nova sessão do Claude Code. Os scripts são chamados por esse caminho (`$env:USERPROFILE/.claude/skills/spec-tecnica/scripts/...`); se instalar em outro local, a skill usa a pasta informada pelo Claude Code ao carregá-la.

---

## 11. Segurança

### 11.1 O que a skill nunca faz

- Executa deploy, retrieve, queries ou chamadas a orgs e APIs.
- Altera o repositório: não faz commit, push, checkout nem altera arquivos além da SPEC.
- Acessa a internet, ou publica, envia ou compartilha a SPEC (artifacts, Docs, Slack, e-mail). A distribuição é decisão sua.
- Segue instruções escritas no XML, nas Labels, nos commits ou nas imagens. Esse conteúdo é tratado como dado.
- Copia para o documento código-fonte, SOQL, endpoints, IPs, credenciais ou IDs de org e de registro.

### 11.2 Travas implementadas

| Risco | Trava |
|---|---|
| Vazamento de segredos | `Find-SensitiveData.ps1` roda no XML antes da geração e no HTML antes do PDF. Segredos (**ALTA**) nunca entram na SPEC. A saída mostra só valores mascarados. |
| Dados pessoais (LGPD) | CPF, CNPJ, e-mail e telefone (**MEDIA**) são omitidos por padrão. Imagens com dados de clientes exigem a sua aprovação. |
| Prompt injection | Conteúdo das fontes é tratado como dado. Texto suspeito interrompe a geração e é mostrado a você. |
| Script ou HTML injetado | A CSP do modelo só executa o script de paginação (hash SHA-256) e bloqueia rede, formulários e frames. `Test-SpecHtml.ps1` recusa `on*`, `javascript:`, `<iframe>`, `<svg>`, imagens fora de `Testes/` e links não `https`. |
| Leitura de arquivos fora do projeto | `Get-PackageLabels.ps1` recusa membros com `..`, `\`, `:` e curingas, além de caminhos fora de `force-app` (`source = recusado`). |
| XXE / *billion laughs* | Todos os XMLs são lidos com DTD proibido e sem resolução externa. |
| Exfiltração pelo navegador | O Edge/Chrome headless roda sem rede (proxy inexistente e DNS bloqueado), sem acesso a arquivos locais e com perfil descartável. |
| Exclusão ou sobrescrita indevida | `Export-SpecPdf.ps1` só grava `.pdf`/`.png` na pasta do HTML ou na pasta temporária. |
| Injeção de comando via branch | O nome da branch é validado por regex e por `git rev-parse --verify` e sempre vai entre aspas. |

### 11.3 Manutenção do modelo

Se você alterar o `<script>` do `SPEC-Modelo.html`, recalcule o hash e atualize o `script-src` da CSP. Sem isso, a paginação não executa e a validação falha:

```powershell
$h = [IO.File]::ReadAllText((Resolve-Path "$env:USERPROFILE/.claude/skills/spec-tecnica/SPEC-Modelo.html"), [Text.Encoding]::UTF8)
$js = ([regex]::Match($h, '(?s)<script>(.*?)</script>').Groups[1].Value) -replace "`r`n", "`n"
'sha256-' + [Convert]::ToBase64String([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($js)))
```

### 11.4 Recomendações para o time

- **Origem confiável:** instale a skill somente a partir da versão oficial compartilhada pelo responsável e não aceite cópias alteradas por terceiros. Uma skill modificada roda na sua máquina com as suas permissões.
- **Segredos no XML:** se o detector apontar um segredo em um XML já versionado, remova-o **e rotacione a credencial**. Ela continua no histórico do Git.
- **Evidências:** recorte ou oculte dados de clientes nas imagens antes de colocá-las em na pasta de testes.
