# MacLook

Visual inspirado no macOS para o Windows: dock com ampliação, barra superior fina, busca estilo Spotlight (Alt+Espaço), vidro nas janelas, cursores e fonte no estilo Mac, papel de parede escuro e a [Dynamic Island](https://github.com/Rochazz/dynamic-island). Tudo gratuito, baixado de fontes oficiais e reversível.

> Projeto independente, sem afiliação com a Apple.

## Requisitos

- Windows 10 (2004 ou mais novo) ou Windows 11. No Windows 10 o vidro e os cantos arredondados das janelas não aparecem.
- `winget` (vem com o "Instalador de Aplicativo" da Microsoft Store).
- Internet durante a instalação e permissão de administrador uma vez (ponto de restauração).

## Como instalar

1. Baixe o `MacLook.zip` na [última release](https://github.com/Rochazz/maclook/releases/latest) e extraia.
2. Dê dois cliques em `instalar.bat`.

O instalador copia o MacLook para `%USERPROFILE%\MacLook`, faz backup do estado atual, cria o ponto de restauração **"Antes do MacLook"**, instala os apps pelo winget e baixa cursores, fonte e ExplorerBlurMica do GitHub oficial de cada projeto (com conferência de SHA256).

Para só simular, sem mudar nada: `instalar.bat -WhatIf`. Sem a Dynamic Island: `instalar.bat -SemDynamicIsland`.

## Como voltar ao Windows original

- Atalho **"Voltar ao Windows original"** (Área de Trabalho ou Menu Iniciar > MacLook), ou `scripts\restaurar.ps1`.
- Desfaz registro, cursores, fonte, papel de parede, inicializações e desinstala os apps que o MacLook instalou. As notas da Dynamic Island são exportadas para `Documentos\Notas Dynamic Island` antes.
- Simulação: `scripts\restaurar.ps1 -WhatIf`. Plano B: ponto de restauração "Antes do MacLook".
- Para ligar de novo: atalho **"Ativar visual Mac"**.

## Atalhos

| Atalho | O que faz |
|---|---|
| Alt+Espaço | Busca (Spotlight, Flow Launcher) |
| Alt+Shift+Espaço | Abre e fecha a Dynamic Island |
| Ctrl+Shift+T | Traduz o texto selecionado na ilha |
| Ctrl+Shift+N | Abre as notas da ilha |
| Ctrl+Shift+X | Modo quadrado: lê o texto de uma área da tela (OCR do Windows) |

Os atalhos da ilha podem ser trocados nas configurações dela.

## Avisos

- **SmartScreen:** o instalador da Dynamic Island (`.exe`) não é assinado. O Windows pode mostrar "O Windows protegeu o computador". Clique em "Mais informações" > "Executar assim mesmo". Se o Smart App Control bloquear, o MacLook usa a versão portátil (ZIP).
- **Tradução online:** a tradução da Dynamic Island envia o texto para serviços de tradução na internet (MyMemory e Google Tradutor). O resto funciona offline.

## Créditos

Apps de terceiros, baixados na instalação, cada um com a sua licença:

- [Seelen UI](https://github.com/eythaann/Seelen-UI) (dock e barra superior)
- [Flow Launcher](https://github.com/Flow-Launcher/Flow.Launcher) (busca)
- [Mica For Everyone](https://github.com/MicaForEveryone/MicaForEveryone) (vidro e cantos nas janelas)
- [TranslucentTB](https://github.com/TranslucentTB/TranslucentTB) (barra transparente)
- [ExplorerBlurMica](https://github.com/Maplespe/ExplorerBlurMica) (vidro no Explorador)
- [apple_cursor](https://github.com/ful1e5/apple_cursor) (cursores)
- [Inter](https://github.com/rsms/inter) (fonte)

O papel de parede é gerado no seu PC a partir da imagem que já vem no Windows.

## Licença

[MIT](LICENSE) para os scripts e configurações deste repositório.
