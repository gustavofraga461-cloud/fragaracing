# FRAGA RACING — Multiplayer pela internet

## Arquitetura
- Os celulares Android são clientes.
- Uma instância dedicada Linux executa o servidor ENet.
- O cliente conecta por IP público/domínio na porta **UDP 24560**.
- O servidor mantém lista de jogadores, estado de corrida, progresso e ordem de chegada.
- O workflow gera dois artefatos: APK Android e servidor Linux.

## Colocar o servidor online
1. Obtenha uma VM Linux com IP público (ex.: uma oferta Always Free que esteja disponível na sua região/conta). A disponibilidade, limites e exigência de cartão variam; não é possível garantir uma VM gratuita permanente.
2. Baixe `FRAGA-RACING-Linux-Server` em Actions > execução concluída > Artifacts.
3. Envie os arquivos para a VM e dê permissão de execução: `chmod +x FragaRacingServer.x86_64`.
4. Libere a porta **UDP 24560** no firewall do sistema e nas regras de rede da VM.
5. Inicie: `./FragaRacingServer.x86_64 --headless -- --server`.
6. No jogo, abra Multiplayer, digite o IP público e toque em **CONECTAR PELA INTERNET**.

## Importante
- O GitHub Actions não é hospedagem de jogo. O servidor só fica online enquanto a VM/processo estiver ativo.
- ENet usa UDP; um serviço gratuito que aceita apenas HTTP ou WebSocket não serve como substituto direto.
- Se não houver VM gratuita disponível, não há como oferecer partidas públicas 24/7 sem algum computador/servidor ligado ou serviço de hospedagem.
- Esta é uma base multiplayer em desenvolvimento. Antes de uma beta pública, validar sincronização em dispositivos reais, reconexão, segurança anti-cheat, persistência de resultados e estabilidade da física.
- Para um teste local, `CRIAR SALA LOCAL (SOMENTE LAN)` ainda permite testes na mesma rede.
