# Tobias City — Plano de Implementação da Versão Completa

> Documento de trabalho da branch `development/tobias-city-full-game`. A compilação 0.8.0 da branch `main` deve permanecer intocada.

## Decisões de produto confirmadas
- Nome oficial: **Cyberika: Tobias City**. “A Terra do Nunca” é slogan, não parte do nome.
- Tobias Barreto, Sergipe, é a inspiração geográfica e cultural para a cidade fictícia cyberpunk.
- RPG de ação isométrico, single-player e offline, com identidade visual, narrativa, personagens, mapas e conteúdo originais.
- **Não desenvolver modo Arcade separado.** O conceito anterior de Arcade foi substituído pelo **Jogo do Anjo**, integrado ao mundo.
- Preservar e evoluir o **Mod Menu existente**, tornando-o um painel flutuante acessível durante a jogabilidade.
- Economia inicial equilibrada: personagem começa com recursos básicos, sem riqueza artificial.

## Pilares de jogabilidade
1. Exploração de distritos conectados, ruas, becos, interiores e pontos de interesse.
2. Combate em tempo real contra inimigos de classes variadas, gangues e ameaças especiais.
3. Missões principais e secundárias, NPCs, diálogos e história original.
4. Loot, busca de contentores e lixeiras, recursos e equipamentos.
5. Progressão por XP, níveis, atributos, armas, armaduras e implantes.
6. Economia, lojas, apartamento, garagem e veículos dirigíveis.
7. Salvamento local confiável, backup e funcionamento offline.

## Jogo do Anjo — especificação funcional
O Anjo é personagem relevante da narrativa e proprietário de uma boate em Downtown. A boate será o ponto de acesso principal ao minigame.

### Atividades pontuáveis
- Encontrar e vasculhar contentores.
- Vasculhar lixeiras e pontos de descarte.
- Encontrar objetos, recursos e itens especiais.
- Eliminar inimigos de diferentes tipos.
- Concluir atividades e desafios temáticos adicionais no mundo.

### Estrutura de temporada/ciclo
- Meta Pessoal e Meta Compartilhada.
- Pontos obtidos por atividades válidas.
- Ranking local com rivais simulados, sem alegar competição online.
- Recompensas por colocação.
- Consulta de ciclos anterior, atual e próximo, com calendário coerente no modo offline.
- Histórico e resgate de recompensas.

### Moeda
- **Fichas do Arcanjo** são saldo independente, ganho no minigame e gasto em recompensas exclusivas.
- Não misturar com Créditos nem Hypercoins.
- Registrar progresso e resgates no save local, evitando duplicação de recompensas.

## Economia
- **Créditos:** compras e economia normal.
- **Hypercoins:** itens especiais.
- **Fichas do Arcanjo:** loja exclusiva do Jogo do Anjo.
- Saldo inicial modesto e progressão obtida jogando.
- Passe Premium com trilhas, recompensas reais e ação de resgate persistente.

## Mod Menu flutuante — requisito obrigatório
- Não remover o Mod Menu existente.
- Painel sobreposto à jogabilidade, com botão para abrir/fechar e opção de reativar.
- Opções individuais com estados claros de ligado/desligado.
- Recursos de assistência para momentos de escassez, sem tornar o menu necessário para progredir.
- Persistir apenas as preferências adequadas; validar alterações e manter o save consistente.
- O menu não deve conceder automaticamente riqueza exagerada no início.

## Arquitetura técnica proposta
Manter Godot 4.3 e GDScript, separando responsabilidades em sistemas pequenos e testáveis:
- `WorldManager`: distritos, transições, pontos de interesse e interiores.
- `PlayerController`: movimento, interação e estados do personagem.
- `CombatManager`: dano, inimigos, classes, loot e recompensas de combate.
- `QuestManager`: missões, objetivos e diálogos.
- `InventoryManager`: itens, equipamentos, armas, armaduras e implantes.
- `EconomyManager`: Créditos, Hypercoins, Fichas do Arcanjo e lojas.
- `AngelGameManager`: metas, pontuação, ranking offline, ciclos e resgates.
- `FloatingModMenu`: painel flutuante e opções de assistência.
- `PremiumPassManager`: progressão e reivindicação de recompensas.
- `SaveManager`: versão do save, migração, gravação e backup.

Os nomes são proposta de organização; antes de criar ou substituir scripts, conferir os arquivos reais do projeto e preservar os sistemas já existentes.

## Direção de implementação
1. Preservar a build 0.8.0 atualmente em execução na branch `main`.
2. Usar esta branch isolada para a próxima versão.
3. Inspecionar o conteúdo real do projeto Godot e mapear cenas, scripts, recursos e saves existentes.
4. Fazer mudanças incrementais, evitando reescrever sistemas funcionais sem necessidade.
5. Implementar e integrar o Jogo do Anjo e o Mod Menu flutuante sem criar modo Arcade separado.
6. Testar cada sistema e suas interações; não considerar telas estáticas como funcionalidades concluídas.
7. Gerar APK de desenvolvimento apenas depois de validar a compilação e os testes.

## Critérios mínimos de aceitação
- O jogo abre e funciona offline.
- O personagem começa com recursos básicos.
- O save mantém inventário, moedas, progresso, pontuação e resgates.
- Atividades do mundo geram pontuação do Jogo do Anjo uma única vez por evento válido.
- Ranking e ciclos funcionam localmente e são identificados como offline.
- Fichas do Arcanjo só são gastas na loja correspondente.
- Mod Menu pode ser aberto, fechado, reativado e usado durante a partida.
- Passe Premium permite reivindicar recompensas sem duplicação.
- Nenhuma funcionalidade depende de conexão permanente.