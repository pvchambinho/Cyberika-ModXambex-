# Street environment

All assets in this folder are original procedural models generated with Blender or assembled from original scene geometry.

## Street furniture
- `street_bin.glb` — municipal waste container with lid, service ribs, wheels and reflective strips.
- `street_bench.glb` — public bench with composite slats and metal supports.
- `public_terminal.glb` — public information / transit terminal with illuminated display and service panel.
- `pedestrian_signal.glb` — modular pedestrian crossing signal with three illuminated aspects, tactile request button, service hatch and rear ventilation.
- `StreetMarketStall_Lagus` — original in-scene feira stall with striped canopy, timber counter, produce crates, warm sign lighting and its own collision volume.
- `TransitShelter_South` — open-sided passenger shelter with rear smoked-glass panel, slatted bench, route display, cyan roof accent, four framed canopy/glass details, soft lighting and four post collision shapes. Its passenger-facing departure board displays the local Line 04 route (`CENTRO → LAGUS`) and service label; a separate `ACESSO LIVRE` sign communicates free access. A photovoltaic roof strip with four visible cell marks adds a small renewable-energy detail. The scene validator checks the shelter structure, route and departure displays, accessibility sign, solar detail and collision bodies.
- Four original in-scene sidewalk planters add low, heat-tolerant greenery, mineral-colored containers and metal trim at the outer sidewalk edges; each planter has its own collision volume.

- `CivicPlaza_Centro` — praça cívica coberta no Centro, com pérgola aberta, lâminas de sombra, quiosque de serviços iluminado e dois bancos; circulação permanece desobstruída.
- `TextileCraftStall_Centro` — banca de feira dedicada à renda e ao Richelieu, com cobertura listrada, amostras de tecido, peças dobradas, balcão, letreiro e luz quente; colisão própria mantém a banca sólida sem fechar o eixo da praça.
- `ClinicFront_Centro` — fachada aberta da clínica do Dr. Ícaro, com cobertura teal, painel de triagem, balcão, banco de espera, letreiros de serviço, molduras do visor, cruz clínica e iluminação; a posição acompanha o contato existente e mantém a entrada livre.
- `LagoaResidential` — a fachada residencial recebe marquise sombreada na entrada, placa legível `LAGOA DA PORTA`, dois vasos de baixa manutenção, caixa de medição de energia e seis módulos fotovoltaicos no telhado; o tanque d'água existente é preservado. Os novos elementos são integrados ao GLB da residência e permanecem como decoração arquitetônica, sem criar novos pontos de interação. A fachada também inclui tubulação externa de águas pluviais, placas discretas de identificação dos pavimentos e floreiras lineares nas varandas; os detalhes permanecem dentro do volume visual existente e não alteram a circulação.

- Um terminal público de informação em cada zona territorial, com identificação luminosa própria e volume de colisão independente; os quatro terminais reutilizam o GLB modular `public_terminal.glb`.
- Dois postes urbanos `street_lamp.glb` por zona territorial, com iluminação OmniLight3D calibrada por identidade cromática e colisores físicos independentes; a validação confere oito instâncias distribuídas entre as quatro zonas.
- Duas fachadas comerciais por zona, com toldos, vitrines, painéis e letreiros iluminados com identidade de cada facção; os elementos são decorativos e não inventam serviços ou pontos de interação.

- Os 16 módulos arquitetônicos das quatro zonas recebem marquises sobre as entradas, suportes metálicos e duas unidades externas de climatização com grelhas por fachada; a validação da cena verifica esses componentes em cada quadra.

- `ClinicFacadeModule_Centro` — acabamento modular da fachada da clínica do Dr. Ícaro, com molduras de vitrine, grelhas técnicas, marquise de entrada e faixas de identificação; mantém a passagem aberta e reutiliza a colisão original.
- `TextileFacadeModule_Centro` — testeira, iluminação e painéis de amostras da feira de renda e Richelieu; módulo visual sem colisores adicionais.
- `CenterPavingModules` — 16 placas de pavimentação com juntas visuais no núcleo comercial; a colisão contínua original do mundo é preservada.

- `centro_commercial.glb` — Galeria Centro, edifício comercial original que substitui o antigo módulo de mercado graybox no corredor da avenida central. Inclui três vitrines, entrada dupla, letreiro, marquise, pavimento superior com varandas, floreiras, climatização e infraestrutura de cobertura. Mantém envelope de 10 × 8,5 × 6,2 m para preservar a implantação e a caixa de colisão existentes.
- `centro_civic_hub.glb` — edifício público de serviços do Centro, com acesso duplo, fachada envidraçada em dois níveis, marquise acessível, letreiro, iluminação vertical, grelhas de climatização e exaustores. Substitui a oficina repetida no corredor norte, mantendo a implantação e o volume físico de 10,5 × 9,2 × 6,4 m.
- `centro_residential_gallery.glb` — edifício de uso misto com três lojas no térreo, acesso residencial independente, dois pavimentos com varandas, floreiras, climatização e infraestrutura de cobertura. Substitui a oficina repetida no corredor sul, mantendo a implantação e o volume físico de 10,5 × 9,2 × 6,4 m.

## Generation and validation
Run `build_street_assets.py` with Blender in background mode. The `build-street-assets.yml` workflow validates GLB headers and file sizes before committing generated files. The Godot validation workflow imports every GLB, checks mesh bounds and material surfaces, then instantiates the street scene and verifies prop collision bodies.

The models and procedural streetscape props are production assets for the current visual slice, not final high-detail art. Further passes will add authored texture maps, decals, weathering, varied building facades, props and optimized lighting after in-device performance checks.


## Poste urbano modular

O asset original `street_lamp.glb` foi acrescentado ao pipeline. O modelo contém base ancorada, mastro modular com acoplamentos, porta de manutenção, braço de sustentação e luminária LED protegida. A geração é feita por Blender no mesmo workflow dos módulos de rua; a validação Godot verifica importação, malha, dimensões e superfícies com materiais. As oito instâncias estão distribuídas nas quatro zonas e são verificadas pela validação da cena; a intensidade visual ainda depende de avaliação em aparelho Android físico.
