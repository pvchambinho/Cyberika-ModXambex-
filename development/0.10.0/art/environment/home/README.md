# Residência da Lagoa da Porta — arte 3D

O conjunto `home_furniture.glb` é arte original gerada pelo script `build_home_furniture.py` com Blender e importada pelo projeto Godot 4.3.

Inclui mobiliário para os quatro cômodos: sofá, almofadas, mesa de centro, rack e televisão; cama, colchão, roupa de cama, mesas laterais e guarda-roupa; bancada, pia, torneira, cooktop, forno, geladeira, mesa e cadeiras; box/chuveiro, vaso sanitário, gabinete, cuba e espelho; além de luminária de piso e planta decorativa. A camada de ambientação inclui agora tapete de algodão com trama geométrica, quadro têxtil de composição abstrata, livros e luminária de cabeceira, potes de mantimentos, fruteira e toalha de banho.

## Pipeline

O workflow `.github/workflows/build-home-assets.yml` instala Blender e NumPy, gera o GLB, verifica cabeçalho e integridade mínima e publica o artefato na branch de produção visual.

## Convenções de coordenadas

As medidas e posições do script são escritas na convenção Y-up do jogo. Antes da exportação, a cena é convertida para Blender Z-up; o exportador glTF converte novamente para Y-up. A validação Godot verifica a altura vertical, a extensão pelos cômodos e as malhas importadas.

## Colisões e interação

As malhas visuais são independentes das colisões físicas. `home_interior.gd` cria colisores estáveis para os móveis principais e associa o armazenamento persistente ao guarda-roupa do quarto. Isso evita colisões triangulares pesadas em dispositivos móveis.

Os modelos são low-poly originais e constituem a primeira camada de decoração. A iluminação residencial agora combina um foco geral suavizado com quatro luminárias localizadas — sala e quarto em tons quentes, cozinha e banheiro em tons neutros frios. As luminárias possuem painéis emissivos simples e alcance limitado para equilibrar leitura dos ambientes e custo de renderização em dispositivos móveis. A validação headless confirma a presença dos quatro focos e seus limites de alcance. Esta atualização acrescenta objetos cotidianos e variações de materiais sem alterar os pontos de interação nem os colisores principais. A validação Godot verifica a presença de cinco peças representativas dessa camada. Texturas PBR mais refinadas, decals e desgaste localizado permanecem como próximas camadas de acabamento.

## Current residential visual validation

The residential scene validator checks the four room lights and their mobile-oriented range, the imported furniture mesh bounds and upright Y-up orientation, and the main furniture collision layer. It also checks the room finishings by node identity: woven rugs and mats, kitchen backsplash, bathroom mirror frame and surface, framed living-room art, indoor plant components, and bathroom towel rail and folded towel. The imported furniture set is checked for representative everyday objects including the living-room rug and textile picture, bedside lamp, kitchen pantry jar and hanging bathroom towel. These checks cover scene presence and basic spatial integrity; they do not certify final PBR texture quality or real-device lighting performance.

The home data intentionally retains `art_status: graybox_layout_only`: the four-room layout and current furniture/decor pass are in place, but the residence is not being labeled as final high-detail art. Further texture maps, surface wear and decal work remain separate finishing tasks.
