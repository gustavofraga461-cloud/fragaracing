# Dedicated server

O servidor é o mesmo projeto Godot exportado para Linux e executado sem interface.

Comando:
```bash
./FragaRacingServer.x86_64 --headless -- --server
```

Abra/encaminhe **UDP 24560** no firewall e no security group da VM. O cliente Android informa o IP público ou domínio e conecta nessa porta.

O processo do servidor deve permanecer ativo durante as partidas. O GitHub Actions só compila e publica o artefato; não mantém o processo online.
