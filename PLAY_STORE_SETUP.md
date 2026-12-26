# Preparar a chave de assinatura e gerar o AAB do FRAGA RACING

## O que foi adicionado
- Um preset separado chamado `Android Play Store AAB`; o preset Android APK existente foi preservado.
- Exportação AAB via Gradle, com target SDK 36 e arquitetura ARM64.
- Workflow manual do GitHub Actions em `.github/workflows/play-store-aab.yml`.
- O AAB será assinado com uma chave de lançamento guardada nos Secrets do GitHub.

## IMPORTANTE: crie e proteja sua chave antes do primeiro envio
A chave de upload é sensível. Não envie o arquivo `.keystore`, senhas ou conteúdo Base64 pelo chat, e não coloque a chave no ZIP/repositório. Guarde uma cópia offline segura. Se perder a chave, o processo de atualização pode ficar mais difícil.

No Termux, com Java/keytool instalado, execute:

```bash
mkdir -p ~/fragaracing-signing
cd ~/fragaracing-signing
keytool -genkeypair -v -keystore fragaracing-upload.keystore -alias fragaracing -keyalg RSA -keysize 2048 -validity 10000
```

Use uma senha forte. Anote com segurança a senha do keystore, a senha da chave e o alias (`fragaracing`). Para simplificar, Godot recomenda que a senha do keystore e a senha da chave sejam iguais.

Crie o texto Base64 sem quebrar linhas:

```bash
base64 fragaracing-upload.keystore | tr -d '\n' > fragaracing-upload.base64.txt
```

Não compartilhe esse conteúdo em conversas. Use-o somente no campo Secret do seu repositório GitHub.

## Cadastrar os Secrets no GitHub
No repositório `gustavofraga461-cloud/fragaracing`:
1. Abra Settings.
2. Entre em Secrets and variables > Actions.
3. Toque em New repository secret e crie estes quatro segredos:
   - `ANDROID_KEYSTORE_BASE64`: conteúdo do arquivo `fragaracing-upload.base64.txt`.
   - `ANDROID_KEYSTORE_PASSWORD`: senha do keystore.
   - `ANDROID_KEY_ALIAS`: `fragaracing`.
   - `ANDROID_KEY_PASSWORD`: senha da chave.
4. Não publique nem envie esses valores em Issues, commits ou mensagens.

## Gerar o AAB
1. Envie os arquivos atualizados deste ZIP para a branch `main` do repositório, mantendo a estrutura de pastas.
2. Abra a aba Actions.
3. Escolha `FRAGA RACING - Play Store AAB`.
4. Toque em Run workflow.
5. Quando terminar com sucesso, baixe o artefato `FRAGA-RACING-Play-Store-AAB`.

## Antes de enviar à Play Store
- O projeto está com `version/code=1` e `version/name=0.1.0`. Se você já tiver enviado algum pacote para a Play Console, o código precisa ser maior que o último enviado.
- O ZIP não contém sua chave de upload; ela será injetada pelo GitHub Actions usando os Secrets.
- O arquivo AAB ainda precisa passar pela validação da Play Console e por testes em dispositivos reais.
- Não foi possível executar o build Android completo neste ambiente; portanto este ZIP contém a configuração e o workflow, não um AAB já compilado.
