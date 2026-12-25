# Tobias City — A Terra do Nunca 0.10.0

Projeto Godot 4.3 independente para a reconstrução 3D isométrica. Esta branch é a base de desenvolvimento da 0.10.0 e O foco de produção desta branch é concluir a 0.10.0; versões anteriores concluídas não fazem parte do escopo de implementação desta etapa.

## O que já existe

- Fundação 3D com mapa graybox contínuo de 150 x 150, Centro no núcleo e quatro zonas cardeais ligadas por avenidas sem teleporte; oito patrulhas de gangues com arquétipos de combate e identidade visual inicial, módulos arquitetônicos, protagonista humanoide, combate e controles táteis.
- Residência explorável da Lagoa da Porta, transição rua/interior e armazenamento persistente.
- Cozinha residencial com bancada interativa ligada às mesmas receitas, custos e transações da Oficina global.
- Boate do Anjo explorável em Downtown, com proprietário interativo, saída persistente e acesso ao Jogo do Anjo.
- HUD de vida, progressão, moedas e inventário; ModXambex Assist opcional.
- Jogo do Anjo offline, com 1 lixeira e 10 contentores de busca, pontos, metas locais, recompensas, ranking simulado e ciclo semanal.
- Migração inicial do save plano da 0.9.3, com backup legado, backups locais verificáveis e bloqueio de gravação em falhas de leitura.
- Sistema de contratos orientado a dados, com campanha introdutória, quatro contratos de facção e cinco etapas de história em Downtown (incluindo encontros com Maya, Dr. Ícaro e Razor), totalizando 11 missões; objetivos específicos, pré-requisitos, recompensas e prevenção de resgate duplicado.
- Serviços transacionais de mercado, fabricação, clínica, consumíveis e equipamento, com validação de saldo/materiais e rollback em falha de gravação.
- HUD com painéis acessíveis para Mercado, Oficina, Clínica, inventário, contratos e backups.
- Contatos graybox interativos de Maya (mercado), Dr. Ícaro (clínica) e Razor (quadro de contratos).
- Painel do Jogo do Anjo com pontuação, ranking local simulado, metas semanais, histórico e loja exclusiva.
- Gerenciador de áudio com buses Master/Music/SFX/UI, volumes independentes persistidos, mute global, trilha ambiente original procedural estéreo de 12 segundos em loop com fade-in, pool polifônico de efeitos e feedback original sintetizado para a interface; coberto por regressão automatizada.
- CI para validação Godot e exportação Android de prévia visual.

## Limites conhecidos

- O mapa contínuo atual é um graybox territorial de 150 x 150; ainda não representa a cidade final em escala, densidade, navegação detalhada ou conteúdo completo de cada zona.
- A arte de fachadas, residência, boate e contatos ainda requer acabamento; personagens e parte dos ambientes permanecem em graybox/protótipo.
- As quatro zonas e oito gangues já têm representação inicial, mas os 15 bairros reais continuam sem atribuição territorial até validação cartográfica; o elenco das facções permanece draft.
- As interfaces de serviço atuais são protótipos funcionais de HUD; ainda faltam interações diegéticas completas, economia final, conteúdo e patrulhas definitivas por zona, campanha narrativa ampliada, interiores restantes e conclusão da integração e regressão dos sistemas planejados para a 0.10.0.
- O Jogo do Anjo usa ranking e progresso compartilhado simulados localmente; não há multiplayer/servidor.
- O APK atual é uma prévia visual debug, não o APK final de lançamento.

Abra esta pasta como projeto separado no Godot 4.3. O renderer Compatibility é mantido até benchmark comparativo em aparelhos Android reais. A branch `development/0.9.3-save-progression` deve permanecer preservada até a migração, regressão e aceitação final da 0.10.0.

## Critérios de conclusão 0.10.1

A aprovação dos workflows automatizados não substitui testes em aparelho Android físico, revisão de áudio/licenças, validação cartográfica nem aceitação visual. Os portões e evidências exigidos para o acabamento final estão registrados em [`docs/0.10.1-finalization-gates.md`](../../docs/0.10.1-finalization-gates.md). A prévia Android debug não é build release e não comprova desempenho em dispositivo real.
