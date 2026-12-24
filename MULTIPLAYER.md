# Multiplayer — FRAGA RACING (ENet)

## O que esta versão acrescenta
- Autoload `NetworkManager` com host ENet, conexão por IP e até 8 clientes.
- Lobby para criar sala LAN ou entrar informando IP/porta.
- Lista sincronizada de pilotos e posições derivadas da distância reportada.
- Mensagens de largada enviadas pelo servidor.
- Base de autoridade do servidor para evoluir sincronização e validação.

## Teste inicial na mesma rede Wi-Fi
1. Exporte/instale o APK em dois Androids na mesma rede Wi-Fi.
2. No primeiro, abra Multiplayer > Criar sala (LAN).
3. O primeiro aparelho precisa estar executando o host. Para outro aparelho entrar, informe o IP local do aparelho host e a porta UDP `24560`.
4. O Android normalmente não exibe o IP local dentro desta interface; consulte as configurações de Wi-Fi do aparelho host.
5. Se o roteador tiver isolamento de clientes, desative-o para o teste.

**Limitação:** Android pode suspender o app em segundo plano; mantenha o host aberto durante o teste. O teste LAN não equivale a servidor público na internet.

## Para jogar pela internet
É necessário executar a instância host em uma máquina/VM com IP público ou túnel UDP compatível, liberando a porta UDP `24560`. GitHub Actions é compilador, não servidor de jogo. Esta entrega não cria hospedagem permanente e não inclui credenciais ou serviço pago.

## Segurança e próximos passos obrigatórios
Esta é a fundação de conexão/lobby, não um multiplayer competitivo final. Antes de publicar:
- mover a autoridade para um servidor dedicado 24/7;
- validar velocidade, colisões, voltas e resultados no servidor (não confiar em clientes);
- sincronizar estado dos carros com interpolação e snapshots;
- implementar matchmaking, salas privadas com código, reconexão e proteção contra trapaças;
- adicionar timeout, heartbeat e limite de taxa para RPCs.

A interface permite host LAN ou conexão por IP. O servidor define a largada e recebe a distância para ordenar o placar. A simulação visual dos carros remotos e o fluxo de matchmaking ainda serão implementados nas próximas iterações.
