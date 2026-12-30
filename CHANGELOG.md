# Manutenções

Histórico de manutenções das skills do repositório, da mais recente para a mais antiga. Clique no nome da skill para ver as mudanças. Para recebê-las, atualize a skill conforme a [seção Instalação do README](README.md#instalação).

<details open>
<summary><strong>spec-tecnica</strong></summary>

| Data | Tipo | Descrição |
|---|---|---|
| 30/12/2026 | Adicionado | Histórico de manutenções, com link no README. |
| 30/12/2026 | Corrigido | A branch base usada para gerar o contexto pelo histórico Git agora é detectada automaticamente (`main`, `master` ou a branch padrão do remoto). Antes, a comparação era sempre com a `master` e falhava em repositórios sem essa branch. |
| 30/12/2026 | Corrigido | O `SKILL.md` e o README agora descrevem da mesma forma a leitura do código-fonte: a skill lê apenas os itens do pacote, para sugerir ações de pré e pós deploy, e não copia nenhum trecho para a SPEC. |
| 11/12/2026 | Alterado | README: o Git passou a constar como requisito da instalação por `git clone`. |
| 07/12/2026 | Adicionado | README: instruções de instalação e atualização por `git clone` ou ZIP, incluindo o desbloqueio de arquivos baixados da internet. |
| 07/12/2026 | Alterado | README: solução para o erro de scripts bloqueados pela política `RemoteSigned`. |
| 04/12/2026 | Adicionado | Primeira versão da skill: geração da SPEC em HTML paginado em A4 e em PDF, busca de Labels, detecção de dados sensíveis e validação do HTML. |

</details>

## Como registrar uma manutenção

1. Abra o bloco `<details>` da skill e adicione uma linha no topo da tabela, com a data no formato `DD/MM/AAAA`.
2. Use um dos tipos: **Adicionado**, **Alterado**, **Corrigido** ou **Removido**.
3. Descreva o efeito para quem usa a skill, em uma ou duas frases.
4. Não inclua dados de clientes, credenciais nem informações internas: o arquivo fica visível a todos que acessam o repositório.

Para uma skill nova, copie um bloco `<details>` inteiro, troque o nome em `<summary>` e mantenha as linhas em branco antes e depois da tabela; sem elas, o GitHub não formata a tabela.
