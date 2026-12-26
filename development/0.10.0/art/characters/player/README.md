# Protagonista — pipeline de arte 3D

Este diretório recebe o modelo original do protagonista de Tobias City. O modelo humanoide original `player.glb` já está integrado à cena `player.tscn`. Ele substituiu o placeholder de cápsula usado na fundação inicial. O modelo atual é uma primeira versão estilizada low-poly, válida para a fatia jogável, mas ainda não representa o acabamento visual final pretendido.

## Entrega de arte

- Arquivo fonte Blender `.blend` e exportação Godot `.glb`.
- Personagem humanoide original, silhueta legível em câmera isométrica e proporções consistentes.
- Malha otimizada para Android, sem detalhes microscópicos que desapareçam na câmera.
- Materiais PBR com texturas compactas; atlas quando fizer sentido.
- Rig humano deformável, pesos revisados em ombros, cotovelos, quadris e joelhos.
- Rosto, cabelo, roupa, calçado, acessórios e equipamento separados quando isso facilitar personalização.
- Origem do modelo no chão, eixo vertical +Y, escala em metros; frente do personagem alinhada ao eixo -Z no arquivo de arte. O nó VisualRoot pode corrigir a orientação sem alterar a física.
- Colisões continuam na cena `player.tscn`; não exportar colisores do Blender como substitutos da cápsula de gameplay.

## Esqueleto e animações

Usar nomes estáveis e sem espaços para facilitar retargeting:

`Root`, `Hips`, `Spine`, `Chest`, `Neck`, `Head`, `UpperArm_L`, `LowerArm_L`, `Hand_L`, `UpperArm_R`, `LowerArm_R`, `Hand_R`, `UpperLeg_L`, `LowerLeg_L`, `Foot_L`, `UpperLeg_R`, `LowerLeg_R`, `Foot_R`.

Clips mínimos:
- `idle` — integrado ao controlador.
- `walk` — integrado ao controlador.
- `run` — seleção integrada quando a velocidade supera o limite de caminhada.
- `attack` — presente no GLB; seleção visual integrada ao controlador.
- `hit` — reação integrada ao receber dano não fatal.
- `death` — reação integrada ao entrar em estado de derrota; `idle` retorna ao reviver.

Adicionar `interact`, `dodge` e animações específicas de armas em iterações posteriores. Importar os clips no AnimationPlayer/AnimationTree; evitar lógica de animação baseada em deslocar vértices por script.

## Integração no Godot

1. `player.glb` está em `art/characters/player/player.glb` e é carregado em `scenes/player.tscn` sob `VisualRoot`.
2. `CharacterBody3D`, cápsula de colisão e `player_controller.gd` permanecem independentes da malha.
3. `player_animation_controller.gd` seleciona `idle`, `walk` e `run` conforme a velocidade; `attack`, `hit` e `death` são tratados como ações de execução única. A corrida também possui entrada por teclado e controle tátil no Android.
4. A validação automatizada confirma a presença de rig e dos seis clips; os workflows da integração de corrida/animações precisam concluir, e a inspeção visual em dispositivo Android continua pendente.
5. Conferir escala, pivô, orientação, sombras, materiais e legibilidade em resolução real de celular.

## Estado atual e próximos passos

- GLB original integrado; modelo com 27 partes de malha, rig humano e seis clips de animação conforme validação automatizada.
- A primeira versão é low-poly estilizada e ainda precisa de mais detalhe de rosto, cabelo, roupas, materiais e acessórios para alcançar a meta de acabamento.\n- A integração de corrida e os estados de animação está implementada no controlador; falta conferir a leitura visual das transições e deformações em execução real.
- Validar a aparência e a performance em Android antes de considerar o modelo final.

## Critérios de aceite

- Não pode parecer uma cápsula, boneco de blocos ou silhueta geométrica.
- Deve ler como personagem humano vestido, com volume, rosto/silhueta, roupa e equipamento.
- Deformações sem torções severas; pés apoiados no chão; sem tremor de root motion.
- Animações devem funcionar com o controlador atual e não alterar a posição física do CharacterBody.
- Meta inicial de performance: personagem principal e NPCs com malha/material compatíveis com o orçamento móvel; medir no dispositivo antes de fixar limites numéricos.

## Licenciamento e originalidade

Criar design, malha, texturas e animações originais para Tobias City. Cyberika é referência de nível de acabamento e leitura visual, nunca fonte para copiar modelos, personagens, roupas distintivas, texturas ou arquivos de jogo.


## NPCs principais da campanha 0.10.1

- `art/characters/contacts/build_contact.py` gera três modelos GLB originais — Maya, Dr. Ícaro e Razor — reutilizando a base humanoide rigada e os seis clips de gameplay do projeto, mas com paletas, vestuário e acessórios próprios por personagem.
- `build-contact-models.yml` executa o pipeline Blender e versiona os três GLBs na branch de produção.
- `street_contact.gd` instancia o modelo GLB de cada contato e toca `idle`; a área de interação, o corpo de colisão, os prompts, o diálogo, a progressão de missão e a recuperação procedural permanecem independentes como fallback.
- A validação de conteúdo confere rig, malhas, acessórios de identidade e seis clips em cada GLB; a regressão da cena exige que os três modelos estejam realmente instanciados e com animação ativa.
- A inspeção visual e a medição de desempenho em Android físico continuam pendentes antes de aceitar o acabamento final.
