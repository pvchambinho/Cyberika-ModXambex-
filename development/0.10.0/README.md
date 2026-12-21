# Tobias City 0.10.0 — fundação 3D em integração

Projeto Godot 4.3 independente para a reconstrução 3D isométrica. Esta branch é a base de desenvolvimento da 0.10.0 e ainda não substitui a campanha funcional 0.9.3.

## O que já existe

- Fundação 3D com mapa graybox contínuo de 150 x 150, Centro no núcleo e quatro zonas cardeais ligadas por avenidas sem teleporte; oito patrulhas de gangues com arquétipos de combate e identidade visual inicial, módulos arquitetônicos, protagonista humanoide, combate e controles táteis.
- Residência explorável da Lagoa da Porta, transição rua/interior e armazenamento persistente.
- Boate do Anjo explorável em Downtown, com proprietário interativo, saída persistente e acesso ao Jogo do Anjo.
- HUD de vida, progressão, moedas e inventário; ModXambex Assist opcional.
- Jogo do Anjo offline, com 1 lixeira e 10 contentores de busca (dois por zona), pontos, metas locais, recompensas, ranking simulado e ciclo semanal.
- Migração inicial do save plano da 0.9.3, com backup legado e bloqueio de gravação em falhas de leitura.
- Sistema de contratos orientado a dados, com campanha introdutória e quatro contratos de facção; objetivos específicos por gangue, pré-requisitos, recompensas e prevenção de resgate duplicado.
- Serviços transacionais de mercado, fabricação e clínica, com validação de saldo/materiais e rollback em falha de gravação.
- HUD com painéis acessíveis para Mercado, Oficina, Clínica e contratos.
- Contatos graybox interativos de Maya (mercado), Dr. Ícaro (clínica) e Razor (quadro de contratos), recuperando os três contatos centrais da 0.9.3.
- Painel do Jogo do Anjo com pontuação, ranking local simulado, metas semanais, histórico e loja exclusiva; a boate de Downtown ainda precisa ser construída.
- CI para validação Godot e exportação Android de prévia visual.

## Limites conhecidos

- O mapa contínuo atual é um graybox territorial de 150 x 150; ainda não representa a cidade final em escala, densidade, navegação detalhada ou conteúdo completo de cada zona.
- A arte de fachadas, residência e contatos ainda requer acabamento; o layout residencial e os três NPCs estão em graybox.
- As quatro zonas e oito gangues já têm representação visual inicial, mas os bairros reais continuam sem atribuição territorial até validação cartográfica; o elenco ainda é draft pendente de aprovação criativa.
- As interfaces de serviço atuais são protótipos funcionais de HUD; ainda faltam interações diegéticas com NPCs/estações, economia completa, conteúdo e patrulhas por zona, missões narrativas, todos os interiores e integração integral dos sistemas da 0.9.3.
- O Jogo do Anjo usa ranking e progresso compartilhado simulados localmente; não há multiplayer/servidor.
- O APK atual é uma prévia visual debug, não o APK final de lançamento.

Abra esta pasta como projeto separado no Godot 4.3. O renderer Compatibility é mantido até benchmark comparativo em aparelhos Android reais. A branch `development/0.9.3-save-progression` deve permanecer preservada até a migração, regressão e aceitação final da 0.10.0.
