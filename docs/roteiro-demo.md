# Roteiro da demonstração

Sequência curta que passa por cada requisito do desafio (IA, dados tratados, automação) e por
cada funcionalidade do app. Os pedidos abaixo foram testados com os dados reais e o Gemini.

## Antes de começar (10 minutos antes)

1. **Acordar a API.** O plano gratuito do Render "dorme" após 15 minutos sem uso, e a primeira
   requisição leva cerca de 50 s. Abra
   [itinerarios-api-e7l1.onrender.com/health](https://itinerarios-api-e7l1.onrender.com/health)
   e espere aparecer `{"status":"ok"}`. Repita pouco antes de apresentar.
2. **Ver a previsão do dia escolhido.** Com chuva prevista, lugares ao ar livre saem do roteiro.
   Isso é uma funcionalidade (veja o passo 4), mas muda quais pedidos funcionam:
   - **Dia seco:** dá para mostrar o passeio gratuito com parques e praças.
   - **Dia de chuva:** mostre a mensagem que explica o motivo (passo 4) em vez do passeio gratuito.
3. **Deixar o celular pronto:** app instalado pelo APK de
   [Releases](https://github.com/Gbrunoo7/Desafio_Final_GC26/releases/tag/latest-apk) (ou a versão
   web), GPS ligado e localização no Centro Histórico, ou escolhida manualmente no mapa.
4. **Plano B sem internet:** a versão compilada com `USE_MOCK_API=true` funciona offline com dados
   simulados.

## Sequência (cerca de 5 minutos)

### 1. Pedido por voz: cultura e café
> "Quero conhecer um museu e depois tomar um café"

Mostrar: a IA interpreta o pedido, escolhe paradas reais (ex.: Centro Histórico Cultural Santa
Casa → Café do Mercado), justifica cada uma e mostra o resumo de custo e tempo, as tags e o mapa
com os pinos e as distâncias.

### 2. Acessibilidade
> "Sou cadeirante, quero um passeio cultural"

Mostrar: o filtro de acessibilidade é ligado **pelo texto**, sem marcar nada na tela. Só entram
lugares com acessibilidade comprovada na fonte (selo e rampa), por exemplo Santa Casa, Cinemateca
Paulo Amorim e Bistrô do MARGS.

### 3. Troca de uma parada
No roteiro anterior, trocar uma parada. Mostrar: só ela muda, o resto continua igual, e a nova
parada respeita os mesmos filtros (acessível, orçamento, clima).

### 4. Passeio gratuito (depende do clima)
> "Quero passear com as crianças sem gastar nada"

- **Dia seco:** roteiro com praças e parques (ex.: Praça da Alfândega → Praça XV → Praça Montevidéu).
- **Dia de chuva:** o app explica: *"Nenhum lugar com entrada gratuita confirmada atende a esse
  pedido… Com a previsão de chuva para essa data, os lugares ao ar livre também ficaram de fora."*
  Mostrar que o sistema consultou a previsão do tempo e explica o porquê em vez de sugerir um parque
  debaixo de chuva.

### 5. Navegação e feedback
Abrir uma parada no Google Maps ou no Waze. Marcar "Gostei" ou "Não gostei" e gerar outro roteiro:
lugares rejeitados não voltam.

## O que falar sobre os bastidores (1 minuto)

- **Dados reais e tratados (T1):** cerca de 1.650 lugares de Porto Alegre (Mapa da Cultura +
  OpenStreetMap). A limpeza remove duplicados e registros sem nome ou com coordenadas inválidas
  (ex.: `0,0`) e padroniza ambiente, custo e acessibilidade. A EDA mostra o antes e o depois.
- **Automação (T2):** o GitHub Actions coleta, limpa e atualiza a base todo dia às 3h, sem
  intervenção manual.
- **IA com segurança (T3):** a IA só escolhe entre lugares que já passaram pelos filtros rígidos
  (acessibilidade, chuva, orçamento, horário). Se ela inventar um lugar, estourar o orçamento ou
  ficar fora do ar, o backend monta o roteiro por regras e avisa.
- **Lacunas honestas:** 89% dos lugares não informam acessibilidade e 55% não informam preço. O
  sistema não inventa esses dados: só sugere como acessível ou gratuito o que a fonte confirma
  (ou parques e praças públicos, marcados como regra).

## Se algo der errado

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| Primeiro pedido demora quase 1 minuto | API dormindo | Esperar; os seguintes são rápidos |
| Roteiro vem com o aviso "sugestão inteligente não disponível" | Gemini lento ou sobrecarregado | Seguir: o roteiro por regras é válido; pedir de novo costuma voltar à IA |
| "Nenhum lugar…" | Filtros muito restritos (a mensagem diz qual) | Ler a mensagem em voz alta: ela é parte da demo |
| Erro de conexão | Sem internet ou API fora do ar | Usar a versão em modo simulado |
