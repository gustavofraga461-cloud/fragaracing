# FRAGA RACING — melhorias de garagem e gráficos

## Alterações
- A opção de gráficos alterna entre Alto e Leve em tempo real, sem reconstruir a pista nem recarregar a cena.
- O modo Leve desativa sombras direcionais e neblina; o modo Alto restaura esses efeitos.
- A escolha de qualidade fica salva em `user://settings.cfg`.
- A garagem recebeu painel escuro moderno, bordas vermelhas, cartões e seletor de pintura.
- Os modelos dos carros são preparados em segundo plano, um por frame, e mantidos em cache.
- Ao trocar de carro, o jogo mostra o modelo já preparado em vez de destruir e instanciar tudo novamente.
- A pintura é reaplicada no modelo em cache.

## Validação
Este pacote foi editado a partir do fonte fornecido. Não foi possível executar o Godot nesta sessão para validar parsing GDScript, exportação APK ou desempenho em aparelho real. Rode o GitHub Actions e teste no Android antes de considerar a alteração final.
