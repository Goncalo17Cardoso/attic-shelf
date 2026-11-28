<p align="center">
  <img src="assets/logo.png" width="160" alt="Logo da Attic Shelf">
</p>

<h1 align="center">Attic Shelf</h1>

<p align="center">
  Uma app de barra de menus para macOS, gratuita, que junta numa só prateleira as pequenas ferramentas que se usam todos os dias — e mostra quanto já gastaste do teu plano Claude.
</p>

<p align="center">
  Visual Liquid Glass, minimalista, só a preto e branco. Feita em Swift e SwiftUI.
</p>

<p align="center">
  <a href="https://github.com/Goncalo17Cardoso/attic-shelf/releases/download/v0.1.0/Attic-Shelf-0.1.0.zip"><b>Descarregar a Attic Shelf 0.1.0</b></a>
  ·
  <a href="https://github.com/Goncalo17Cardoso/attic-shelf/releases/tag/v0.1.0">Notas da versão</a>
  ·
  <a href="https://github.com/Goncalo17Cardoso/attic-shelf/releases">Todas as versões</a>
</p>

## Aspeto

<p align="center">
  <img src="assets/screenshots/panel.png" width="340" alt="Painel principal com os cartões Claude, Sistema, Bateria, Clipboard, Janelas e Teclado">
</p>

<p align="center">
  <img src="assets/screenshots/switcher.png" width="420" alt="Alternador de janelas ⌥Tab">
  <img src="assets/screenshots/clipboard.png" width="380" alt="Histórico do clipboard aberto com ⌃⌥V">
</p>

<p align="center"><sub>Painel principal · alternador <code>⌥Tab</code> · histórico do clipboard <code>⌃⌥V</code></sub></p>

> As imagens são geradas a partir das vistas reais da app, com dados de exemplo no Claude, no clipboard e no alternador. O vidro aparece simplificado: o Liquid Glass verdadeiro só é desenhado no ecrã. Para as gerar de novo:
> `"build/Attic Shelf.app/Contents/MacOS/AtticShelf" --render-previews assets/screenshots`

## O que faz

| Módulo | O que mostra / faz |
| --- | --- |
| **Claude** | Percentagem usada da sessão de 5 horas e da semana, com o tempo até cada reset. |
| **Sistema** | CPU, memória, disco livre e velocidade da rede. |
| **Bateria** | Percentagem, estado (a carregar, carregada, na bateria), tempo restante, ciclos e saúde. |
| **Clipboard** | Histórico dos últimos 50 itens (texto e imagens), com pesquisa e itens fixados. |
| **Janelas** | Encaixar a janela ativa em metades, quartos, maximizar ou centrar. |
| **Alternador** | `⌥Tab` mostra todas as janelas abertas, de todas as apps. |
| **Limpar teclado** | Bloqueia o teclado durante até 60 segundos para o poderes limpar. |

Tudo vive num painel que abre ao clicar no ícone da barra de menus. Nas definições podes esconder ou reordenar módulos, escolher o texto ao lado do ícone (sessão Claude, CPU ou bateria), mudar os atalhos e abrir a app no arranque.

## Requisitos

- macOS 26 (Tahoe) ou mais recente
- Xcode 26 / Swift 6.2 ou mais recente, para compilar
- Para o módulo Claude: sessão iniciada no [Claude Code](https://claude.com/claude-code) neste Mac

## Instalar

1. Descarrega o [`Attic-Shelf-0.1.0.zip`](https://github.com/Goncalo17Cardoso/attic-shelf/releases/download/v0.1.0/Attic-Shelf-0.1.0.zip) (versão mais recente: [v0.1.0](https://github.com/Goncalo17Cardoso/attic-shelf/releases/tag/v0.1.0)).
2. Descomprime e arrasta a **Attic Shelf** para `/Applications`.
3. A app não está notarizada pela Apple, por isso o macOS bloqueia a primeira abertura. Abre-a uma vez com clique direito ▸ **Abrir**, ou corre:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/Attic Shelf.app"
   ```

Funciona em Macs com Apple Silicon e Intel.

## Compilar e abrir

```bash
git clone https://github.com/Goncalo17Cardoso/attic-shelf.git
cd attic-shelf
./scripts/bundle.sh
open "build/Attic Shelf.app"
```

O script compila em modo release (binário universal), monta `build/Attic Shelf.app` e assina-a localmente (assinatura ad-hoc). Com `./scripts/bundle.sh --zip` também cria o `.zip` para uma release. Para ter a app sempre à mão, copia-a para `/Applications`.

Correr os testes:

```bash
swift test
```

## Permissões

O macOS vai pedir algumas autorizações. A app só as pede quando precisa delas.

| Permissão | Para quê |
| --- | --- |
| **Keychain** | Ler a sessão do Claude Code (`Claude Code-credentials`). Escolhe "Permitir sempre". |
| **Acessibilidade** | Mover janelas, alternador `⌥Tab`, colar a partir do histórico e bloquear o teclado. Ativa em Definições do Sistema ▸ Privacidade e Segurança ▸ Acessibilidade. |

Como a app usa uma assinatura ad-hoc, o macOS pode voltar a pedir estas permissões depois de cada nova compilação.

## Atalhos

| Atalho | Ação |
| --- | --- |
| `⌃⌥←` `⌃⌥→` `⌃⌥↑` `⌃⌥↓` | Metade esquerda, direita, de cima, de baixo |
| `⌃⌥U` `⌃⌥I` `⌃⌥J` `⌃⌥K` | Quartos: superior esquerdo, superior direito, inferior esquerdo, inferior direito |
| `⌃⌥↩` | Maximizar |
| `⌃⌥C` | Centrar |
| `⌃⌥V` | Histórico do clipboard junto ao rato (`↑` `↓` para escolher, `↩` para colar, `⎋` para fechar) |
| `⌥Tab` | Alternar janelas (`⌥⇧Tab` abre já na última, `⇧` recua, largar `⌥` escolhe, `⎋` cancela) |

Todos os atalhos, exceto `⌥Tab`, podem ser mudados nas definições. Com o alternador ativo, `⌥Tab` fica sempre reservado para a Attic Shelf, mesmo quando não há janelas para mostrar.

## Como funciona o uso do Claude

A app lê o token de acesso que o Claude Code guarda no Keychain e pede à Anthropic os mesmos números que o comando `/usage` mostra. Atualiza a cada 5 minutos e sempre que abres o painel.

- O token de renovação **nunca** é lido nem usado, por isso a Attic Shelf não interfere com a sessão do Claude Code. Se a sessão expirar, o cartão pede-te para abrires o Claude Code.
- O endereço usado (`/api/oauth/usage`) não é documentado oficialmente e pode mudar sem aviso. Todo o código que depende dele está em `Sources/AtticShelfCore/Claude/ClaudeUsageClient.swift`.

## Privacidade

- Sem contas, sem telemetria, sem sincronização. A única ligação à internet é o pedido de uso do Claude à Anthropic.
- O histórico do clipboard fica em `~/Library/Application Support/Attic Shelf/`. Itens marcados como sensíveis por gestores de passwords (`org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`) não são guardados. Imagens acima de 5 MB e texto acima de 1 MB não vão para o disco.

## Estrutura do projeto

```
Sources/
  AtticShelfCore/   Lógica sem interface: Claude, sistema, bateria, clipboard,
                    janelas, atalhos, teclado e definições (testada)
  AtticShelf/       App SwiftUI: barra de menus, painel, cartões, janelas flutuantes
Tests/
  AtticShelfCoreTests/
Resources/          Info.plist e ícone da app (AppIcon.icns)
assets/             Logo (SVG e PNG) e imagens do README
scripts/bundle.sh   Monta e assina o .app
```

## Licença

Distribuída sob a licença MIT. Consulta o ficheiro [`LICENSE`](LICENSE).
