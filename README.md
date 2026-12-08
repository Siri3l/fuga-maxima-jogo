# Fuga Máxima

Protótipo de furtividade em visão de cima para a Avaliação II de Inteligência Computacional Aplicada a Jogos I. O jogo utiliza uma janela de 160 × 144 pixels, com visual 1-bit inspirado no Game Boy. Cada setor mede 160 × 288 pixels e vai da ala inferior até um portão no topo, quase alinhado com a entrada. A câmera acompanha a subida e toda a largura cabe na janela. O puzzle de guardas de Ocarina of Time inspira o uso das rondas e dos pontos cegos.

## Como jogar

Importe `project.godot` no Godot 4.7 e pressione F6 na cena principal ou F5 para executar o projeto. Use **Enter** para começar, **WASD** ou **setas** para mover e segure **Shift** ou **Espaço** para agachar. **H** exibe o estado de cada inimigo, sua velocidade e o ponto previsto de perseguição ou fuga. **R** reinicia o setor e **Esc** volta ao menu.

- **Pátio de Triagem.** Observe o facho do guarda antes de cruzar a primeira abertura entre corredores.
- **Canil de Segurança.** O cão ronda a passagem central e detecta em todas as direções, com paredes bloqueando o faro.
- **Muralha Externa.** Guardas e cão cobrem os cruzamentos. O cassetete dá cinco segundos para passar pelos inimigos em fuga. Na saída, o sol nasce e o prisioneiro chega à liberdade.

Pegue o cartão de acesso de cada setor e suba até o portão. Os esconderijos são os quadrados contornados no chão. Entre no centro de um deles e segure **Shift** até aparecer **ESCONDIDO**. Nesse estado, os inimigos deixam de detectar você à distância. Fora do esconderijo, agachar reduz o alcance de detecção. O cassetete é ativado ao ser coletado. Uma captura devolve o jogador à ala inferior e restaura os itens do setor.

## IA e organização do código

| Comportamento | Uso |
| --- | --- |
| **Seek** | O cão segue a posição atual do prisioneiro quando o detecta. |
| **Flee** | O cão se afasta da posição atual do prisioneiro após a coleta. |
| **Arrive** | A patrulha e a busca desaceleram perto do ponto de ronda ou do último local visto. |
| **Pursuit** | O guarda tenta interceptar a posição futura do prisioneiro. |
| **Evade** | O guarda se afasta da posição futura do prisioneiro. |

`scripts/steering.gd` calcula a velocidade desejada e subtrai a velocidade atual. A predição usa distância e velocidade e limita o horizonte a 0,65 s. `scripts/enemy.gd` mantém uma FSM por agente com Ronda, Espera, Alerta, Caça, Busca e Fuga. A detecção dispara Alerta, perder contato durante a Caça dispara Busca e o fim do temporizador de Busca devolve o agente à Ronda. O cassetete interrompe qualquer estado com Fuga, que termina com a retomada da Ronda.

`scripts/level.gd` concentra mapas, colisão e linha de visão. Os mapas usam uma grade de caracteres para indicar paredes, entradas, portões, itens e esconderijos. O jogo usa A* em quatro direções com heurística Manhattan quando o trajeto direto de patrulha ou busca está bloqueado. `scripts/game.gd` coordena entrada, progressão e desenho. A separação permite testar os vetores de direção sem renderização e trocar uma patrulha sem mexer na lógica de detecção. Guardas e cães reutilizam a mesma FSM, com estratégias de direção e sensores próprios.

## Escolha de tecnologia

Godot facilita a execução local da cena 2D e já oferece vetores, grade A* e escalonamento inteiro para preservar os pixels. GDScript integra esses recursos com pouca infraestrutura e permite rodar os testes pela linha de comando. JavaScript e Canvas permitiriam disponibilizar o jogo pelo navegador, implementando o laço de atualização e os utilitários nessa plataforma. Unity e C# também seriam viáveis e oferecem tipagem estática e ferramentas 2D, com uma configuração de projeto diferente.

## Verificação

No Godot **4.7.2**, passaram **69 verificações**, incluindo vetores de direção, transições da FSM, dimensões dos mapas, limites da câmera, esconderijo, bloqueio do portão e travessia dos três setores com inimigos ativos. A simulação segue trajetos e tempos conhecidos a 60 Hz. Ela coleta os três cartões e usa o cassetete nas duas últimas fases.

```text
godot --headless --path . --script res://tests/run.gd
```

Também foram conferidas as telas renderizadas no Godot. O projeto executa em Godot com teclado. A resolução e a câmera fazem parte da adaptação visual para o estilo Game Boy.

## Organização do projeto

- scripts/ contém a lógica do jogo, dos inimigos, dos mapas e do steering.
- scenes/ contém a cena principal.
- tests/ contém as verificações automatizadas.
- docs/relatorio/ contém o relatório em Word e PDF.
- docs/apresentacao/ contém os slides.
- docs/imagens/ contém as capturas do jogo.

Abra project.godot na raiz para executar. O comando dos testes continua sendo:
godot --headless --path . --script res://tests/run.gd

## Repositório e documentação

Repositório público — https://github.com/Siri3l/fuga-maxima-jogo

- [Relatório em PDF](docs/relatorio/Relatorio.pdf)
- [Relatório editável em Word](docs/relatorio/Relatorio.docx)
- [Apresentação](docs/apresentacao/Apresentacao.pptx)

![Pátio de Triagem](docs/imagens/tela-1.png)
