# FRAGA RACING — versão 0.1.0

Primeira base jogável 3D para Android, criada com Godot 4.4.1 e GDScript.

## O que já existe nesta versão
- Cena 3D criada por código: pista reta, marcações, cenário, iluminação e carro esportivo estilizado.
- Menu inicial com identidade FRAGA RACING.
- Aceleração, frenagem e direção por teclado ou botões touch.
- Velocímetro, cronômetro e distância de corrida.
- Exportação Android arm64 preparada e workflow do GitHub Actions.

## Limites honestos desta primeira entrega
Esta é uma **primeira versão jogável/protótipo**, não o jogo completo descrito no escopo. O carro e a pista usam malhas 3D primitivas geradas pelo projeto; ainda não há modelos automotivos realistas, física veicular avançada, curvas, garagem, economia ou multiplayer. Multiplayer requer um servidor/host acessível; esta entrega não promete partidas online.

## Abrir no Godot
1. Instale/abra Godot 4.4.1.
2. Importe a pasta e abra `project.godot`.
3. Pressione Play (F6/F5 conforme editor).

## Compilar pelo celular via GitHub
1. Crie um repositório GitHub chamado `FRAGA-RACING`.
2. Envie todos os arquivos desta pasta para a branch `main` (pelo navegador, use Add file > Upload files).
3. Abra a aba **Actions** e habilite workflows, se solicitado.
4. O workflow `Build FRAGA RACING Android APK` inicia em cada push ou manualmente.
5. Abra a execução concluída e baixe o Artifact `FRAGA-RACING-Android-APK`.

## Observações Android
- O workflow usa Godot 4.4.1, Android SDK e exportação arm64.
- Se a exportação falhar por falta dos templates Android no ambiente CI, consulte o log da etapa `Install export templates`; a versão seguinte do workflow poderá fixar os templates Android correspondentes.
- Para publicar na Play Store futuramente, será necessário configurar assinatura de release e cumprir os requisitos vigentes da loja. O APK de teste não é uma versão de publicação.

## Controles
- PC: W / seta para cima acelera; S freia; A/D ou setas direcionam.
- Android: botões na tela.


## Multiplayer pela internet (0.3.0)
Clientes Android conectam a um servidor dedicado Linux via ENet/UDP na porta 24560. O GitHub Actions agora tenta gerar APK e servidor Linux. Consulte `INTERNET_MULTIPLAYER.md`. É necessário hospedar o processo em uma VM com IP público; Actions não hospeda partidas e gratuidade 24/7 depende da disponibilidade real de uma VM gratuita.


## Identidade visual FRAGA RACING

A marca F/R metálica foi integrada ao menu inicial e à garagem. O ícone Android usa a mesma arte em `assets/branding/app_icon.png`; a arte-fonte está em `assets/branding/fr_logo.png`.
