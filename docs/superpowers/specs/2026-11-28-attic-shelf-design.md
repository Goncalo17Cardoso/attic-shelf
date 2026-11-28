# Attic Shelf — Design

Data: 2026-11-28

## Intenção

O Attic Shelf é uma app de barra de menus para macOS, gratuita e do próprio autor, inspirada no OneMenu (app paga que junta monitorização do sistema, clipboard, gestão de janelas e limpeza de teclado). Acrescenta algo que o OneMenu não tem: o uso do plano Claude (sessão de 5 horas e semanal).

O objetivo é ter uma só app leve na barra de cima que substitui várias, com um visual Liquid Glass muito minimalista, só preto e branco, e que se usa sem pensar.

## Objetivos

- Um ícone na barra de menus. Clicar abre um painel de vidro com os módulos.
- Texto opcional ao lado do ícone, configurável (por exemplo a % da sessão Claude ou a % de CPU).
- Paridade com os módulos do OneMenu, mais o módulo Claude.
- Visual coerente: Liquid Glass nativo do macOS 26, monocromático (preto, branco e tons de cinza), tipografia do sistema, sem cor de destaque.
- Simples: cada módulo cabe num cartão compacto; detalhes só a um clique.

## Não-objetivos

- Não vai para a Mac App Store (as permissões necessárias não são compatíveis com o sandbox).
- Não suporta macOS anterior ao 26.
- Sem miniaturas de janelas no alternador (exigiria permissão de Gravação de Ecrã).
- Sem custo em dólares da API Anthropic; só os limites do plano.
- Sem contas, sincronização ou telemetria.

## Anti-objetivos (falhanço mesmo que funcione)

- Cor no UI (verde/vermelho para estados, ícones coloridos). Tudo monocromático; estados comunicam-se com opacidade, peso de letra e preenchimento.
- Painel cheio de números e gráficos densos. Se parece um painel de controlo de servidor, falhou.
- App pesada: o próprio Attic Shelf não deve aparecer no topo do monitor de CPU. Alvo: < 1% de CPU em repouso, < 80 MB de memória.
- Partir o Claude Code do utilizador (ver "Uso do Claude" — nunca renovar o token).
- Guardar passwords no histórico do clipboard.

## Restrições

- Swift 6, SwiftUI, alvo macOS 26 (Tahoe). Ambiente: Xcode 26.4, Swift 6.3, Apple Silicon.
- App de agente (`LSUIElement = true`): sem ícone na Dock nem menu de app.
- Distribuição fora da App Store, sem sandbox. Assinatura ad-hoc por agora.
- Interface em português de Portugal.

## Módulos

### 1. Uso do Claude

Mostra, para a sessão de 5 horas e para a semana:
- percentagem usada (barra fina + número);
- tempo até ao reset ("reinicia em 2 h 14 min"; para a semanal, "reinicia sex. 14:00" quando falta mais de 24 h).

Fonte de dados:
- Ler do Keychain o item genérico com serviço `Claude Code-credentials` (criado pelo Claude Code). O conteúdo é JSON; o token está em `claudeAiOauth.accessToken` e a expiração em `claudeAiOauth.expiresAt` (ms epoch).
- `GET https://api.anthropic.com/api/oauth/usage` com `Authorization: Bearer <token>` e `anthropic-beta: oauth-2025-04-20`.
- A resposta tem `five_hour` e `seven_day`, cada um com `utilization` (0–100) e `resets_at` (ISO 8601). Campos extra (ex. `seven_day_opus`) são ignorados; o parser tem de tolerar campos em falta ou `null`.
- Este endpoint não é documentado oficialmente. Isolar tudo num único tipo (`ClaudeUsageClient`) para ser fácil de corrigir.

Regras:
- Atualizar a cada 5 minutos e ao abrir o painel (no máximo uma vez por minuto).
- **Nunca** usar o refresh token. Renová-lo invalida o do Claude Code. Se o token expirou ou o pedido dá 401, mostrar "Sessão expirada — abre o Claude Code" e voltar a ler o Keychain na próxima atualização.
- Sem item no Keychain: "Inicia sessão no Claude Code para ver o uso".
- Falha de rede: mostrar os últimos valores com indicação discreta "desatualizado".
- O macOS vai pedir uma vez acesso ao Keychain; o utilizador escolhe "Permitir sempre".

### 2. Sistema

- CPU: % total (via `host_processor_info`, diferença entre amostras).
- Memória: usada / total (via `vm_statistics64`, contando app + wired + comprimida).
- Disco: livre / total do volume de arranque (`volumeAvailableCapacityForImportantUsage`).
- Rede: velocidade de upload e download (via `getifaddrs`, diferença entre amostras).
- Amostragem a cada 2 s só com o painel aberto ou se a barra mostra um valor do sistema; caso contrário, parado.

### 3. Bateria

- Percentagem, estado (a carregar / ligado / na bateria) e tempo restante, via IOKit (`IOPSCopyPowerSourcesInfo`), com atualização por notificação (`IOPSNotificationCreateRunLoopSource`), não por polling.
- Ciclos e saúde (capacidade máxima) se disponíveis no registo IOKit (`AppleSmartBattery`).
- Em Macs sem bateria, o módulo esconde-se.

### 4. Clipboard

- Observar `NSPasteboard.general.changeCount` a cada 0,5 s.
- Guardar texto e imagens. Últimos 50 itens, persistidos em disco (Application Support), itens fixados não são apagados.
- Ignorar itens marcados como sensíveis (`org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`) — é o que os gestores de passwords usam.
- No painel: lista com pesquisa; clicar copia de volta. Opção para limpar tudo.
- Imagens com mais de 5 MB não são guardadas em disco (só ficam na sessão).
- Atalho global (por omissão `⌃⌥V`; `⌘⇧V` evita-se porque muitas apps o usam para "colar sem formatação") abre o histórico perto do cursor; escolher um item copia e cola (simula `⌘V`, precisa de Acessibilidade).

### 5. Gestão de janelas

- Mover/redimensionar a janela ativa via Accessibility API (`AXUIElement`).
- Posições: metade esquerda/direita/cima/baixo, quatro quartos, maximizar, centrar.
- Atalhos globais por omissão: `⌃⌥` + setas (metades), `⌃⌥U/I/J/K` (quartos), `⌃⌥↩` (maximizar), `⌃⌥C` (centrar). Respeita o ecrã onde a janela está e a área útil (sem barra de menus nem Dock).
- No painel: grelha pequena de botões com as mesmas ações.

### 6. Alternador de janelas

- `⌥Tab` mostra uma janela flutuante de vidro com as janelas abertas (ícone da app + título), em todas as apps, não só por app.
- Manter `⌥` e carregar `Tab` avança; `⇧` recua; largar `⌥` ativa a janela escolhida; `Esc` cancela.
- Lista via Accessibility (títulos) e `NSWorkspace` (apps). Sem miniaturas.

### 7. Limpeza do teclado

- Botão no painel ativa o modo. Um `CGEventTap` bloqueia `keyDown`, `keyUp`, `flagsChanged` e teclas de sistema (média, brilho).
- Mostra uma camada de vidro em ecrã inteiro com "A limpar o teclado" e um botão "Terminar" (clicável com rato/trackpad).
- Termina sozinho ao fim de 60 s como segurança.

## Painel

- Abre do ícone da barra (`MenuBarExtra` com estilo `.window`), largura fixa ~340 pt.
- Fundo e cartões com `glassEffect`; monocromático.
- Ordem por omissão: Claude, Sistema, Bateria, Clipboard (3 itens mais recentes + "ver tudo"), Janelas (grelha), Limpar teclado (botão).
- "Ver tudo" e detalhes abrem uma subvista dentro do mesmo painel, com botão para voltar.
- Rodapé: engrenagem para Definições e botão para sair.

## Definições

- Ativar/desativar cada módulo e reordenar.
- O que aparece ao lado do ícone: nada, % sessão Claude, % CPU, % bateria.
- Abrir no arranque (`SMAppService.mainApp`).
- Editar os atalhos globais.
- Estado das permissões (Acessibilidade, Keychain) com botão para abrir a secção certa das Definições do Sistema.

## Permissões

- Acessibilidade: gestão de janelas, alternador, colar a partir do histórico, bloqueio de teclado. Pedir só quando o utilizador usa a funcionalidade pela primeira vez, com explicação.
- Keychain: pedido do sistema ao ler as credenciais do Claude Code.
- Nota: com assinatura ad-hoc, o macOS pode voltar a pedir permissões depois de cada build. Aceite por agora.

## Decisões deixadas ao construtor

- Estrutura do projeto: Swift Package com script que monta o `.app` (Info.plist, assinatura ad-hoc), ou projeto Xcode — o que for mais fácil de manter. Tem de compilar a partir da linha de comandos.
- Mecanismo dos atalhos globais (Carbon `RegisterEventHotKey` ou event tap).
- Ícone da barra: símbolo SF monocromático (sugestão: `books.vertical`) até haver ícone próprio.
- Formato de persistência do clipboard.
- Testes: pelo menos o parser da resposta do Claude, a formatação de "tempo até ao reset", a lógica do histórico do clipboard (limite, duplicados, itens fixados, tipos sensíveis) e o cálculo das posições das janelas.

## Decisões tomadas pelo Claude (não discutidas com o autor)

- Lista de módulos tirada do MacStories e AppCatalog; bateria acrescentada pelo autor.
- Fonte de dados do Claude via Keychain + endpoint OAuth não documentado.
- Interface em português de Portugal.
- Layout do painel, atalhos por omissão, limites (50 itens, 60 s, intervalos de atualização).
- Ignorar tipos sensíveis no clipboard.
