# Claude Code Skills

Repositório de **skills para o Claude Code**. Uma skill é uma pasta com instruções, modelos e scripts que ensinam o Claude Code a executar uma tarefa específica sempre da mesma forma. Depois de instalada, ela pode ser chamada por um comando (`/nome-da-skill`) ou por um pedido em linguagem natural.

## Skills disponíveis

| Skill | O que faz | Documentação |
|---|---|---|
| `spec-tecnica` | Gera a documentação técnica (SPEC) de implantação Salesforce de um card, em HTML paginado em A4 e em PDF, a partir de um `package.xml` ou de uma lista de itens desenvolvidos | [Guia de uso](spec-tecnica/README.md) |

## Instalação

Cada skill deve ficar em uma pasta própria dentro de `%USERPROFILE%\.claude\skills\`. Com o Git instalado, rode no Windows PowerShell:

```powershell
git clone https://github.com/AndrielyssonBarbosa15/claude-code-skills.git "$env:TEMP\claude-code-skills"
New-Item -ItemType Directory -Force "$env:USERPROFILE\.claude\skills" | Out-Null
Copy-Item "$env:TEMP\claude-code-skills\<<skill-desejada>>" "$env:USERPROFILE\.claude\skills\" -Recurse -Force
```

Depois, abra uma **nova sessão** do Claude Code e digite `/` no chat para conferir se a skill aparece na lista.

Para atualizar uma skill já instalada:

```powershell
git -C "$env:TEMP\claude-code-skills" pull
Copy-Item "$env:TEMP\claude-code-skills\<<skill-desejada>>" "$env:USERPROFILE\.claude\skills\" -Recurse -Force
```

> Se a pasta temporária tiver sido limpa, repita o `git clone`. Para instalar por ZIP ou consultar os pré-requisitos, veja o guia da skill.

No gia de uso de cada Skill possui o comando exato para instalação e atualização.

## Estrutura do repositório

```
claude-code-skills/
├── README.md         ← este arquivo
├── CHANGELOG.md      ← histórico de manutenções de todas as skills
└── spec-tecnica/     ← uma pasta por skill
    ├── README.md     ← guia de uso da skill
    ├── SKILL.md      ← instruções que o Claude segue
    └── ...           ← modelos e scripts da skill
```

## Manutenções

As mudanças de cada skill estão no [CHANGELOG.md](CHANGELOG.md).
