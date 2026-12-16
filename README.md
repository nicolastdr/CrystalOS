# Crystal OS — projeto novo

Crystal OS está sendo reconstruído do zero para CC:Tweaked. O cliente e o servidor são programas distintos: o cliente tem uma interface de aplicativos; o servidor é somente um painel de administração da rede.

## Instalação
No computador CC:Tweaked com HTTP habilitado, execute:
`wget run https://raw.githubusercontent.com/nicolastdr/CrystalOS/main/installer.lua`

O instalador pergunta se este computador será CLIENTE ou SERVIDOR e baixa somente os arquivos daquele perfil.

## Controles
A navegação da interface é feita por botões clicáveis com mouse/touch. O teclado é usado apenas para campos de texto e números.

## Primeira etapa
- Interface gráfica baseada em botões.
- Cliente e servidor com telas diferentes.
- Solicitação de acesso, autorização e negação.
- Registro persistente de computadores conhecidos.
- Configuração do modo de cobrança: tempo, uso ou plano.
- Configurações editáveis pelo painel do servidor.

## Limitações desta etapa
O protocolo de rede e o controle de créditos são uma primeira implementação. Ainda precisam de endurecimento de segurança, testes com vários computadores reais e validação de cenários de queda de energia/rede. Não use esta versão para cobrar créditos reais ou armazenar dados sensíveis.
