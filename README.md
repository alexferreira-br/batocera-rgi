# Batocera RGI (Remote Game Info)

**English** | [Português](#português)

An unofficial Android app that finds Batocera machines on your local network, shows the game that is running right now (cover, details, description) and opens its manual. You can also browse every system and game on the machine, and check the machine's hardware and system info.

> **Not affiliated with the Batocera team.** "Batocera" is the name of an independent open-source project. This app only talks to the Batocera services that already exist on your machine.

<p>
  <img src="docs/screenshots/01-descoberta.png" width="200">
  <img src="docs/screenshots/02-sistemas.png" width="200">
  <img src="docs/screenshots/03-jogo-com-manual.png" width="200">
  <img src="docs/screenshots/04-jogo-sem-manual.png" width="200">
</p>
<p>
  <img src="docs/screenshots/05-buscar-manual.png" width="200">
  <img src="docs/screenshots/06-lista-jogos.png" width="200">
  <img src="docs/screenshots/07-maquina-pc.png" width="200">
  <img src="docs/screenshots/08-maquina-pi.png" width="200">
</p>

## Features

- Automatic discovery of Batocera machines on the local Wi-Fi (or connect by IP).
- If a game is running, its sheet opens automatically: cover, year, developer, publisher, genre, players, rating, play count, play time and description.
- A "Playing now" card stays at the top of the system list, so you can get back to the running game with one tap.
- Browse systems (with their logos) and the games of each system, with search.
- Open the game manual (PDF) straight from the Batocera. The manual button only shows when the file really exists.
- When there is no local manual, the app offers a list of online sources and opens the search in your browser.
- "Machine" screen with model, CPU, temperature, memory, resolution, free space, IP, Batocera version and uptime.
- Image carousel on the game sheet (Game, Logo and Poster); long-press an image to save it to your gallery

## Requirements

- Android phone on the **same network** as the Batocera.
- Batocera with the EmulationStation web service reachable on port **1234** (it was active by default in our tests).
- For the "Machine" screen only: SSH access to the Batocera (user `root`). The password is asked once and stored in the phone's secure storage.

Tested on: Batocera 40, Raspberry Pi 4, Android (Xiaomi). Reports from other setups are very welcome.

## Install

1. Go to the [Releases](../../releases) page and download the latest `.apk`.
2. Open the file on your phone and allow the installation when Android asks.
3. Open the app. Your Batocera should show up in a few seconds.

## Security notes

- The app talks to Batocera over plain **HTTP** and **SSH with password**, as Batocera does by default. Use it only on a network you trust.
- The SSH password never leaves your phone, except to log in to your own Batocera.
- The app sends no data to any server of the author. Searching for manuals online only opens your browser with a search.
- Consider changing the default Batocera root password.

## Limitations

- Android only for now (iOS is planned).
- Manuals from online sources are not downloaded automatically.

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) and the Android SDK.

```
git clone https://github.com/alexferreira-br/batocera-rgi.git
cd batocera-rgi
flutter pub get
flutter run
```

Without a `key.properties` file, release builds are signed with the debug key.

## License

GPL-3.0. See [LICENSE](LICENSE).

Copyright (C) 2026 Alex Ferreira. This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY.

---

## Português

App Android **não oficial** que encontra máquinas Batocera na rede local, mostra o jogo que está em execução (capa, dados, descrição) e abre o manual dele. Também permite navegar por todos os sistemas e jogos da máquina e ver as informações de hardware e de sistema.

> **Sem vínculo com a equipe do Batocera.** "Batocera" é o nome de um projeto independente de código aberto. O app apenas usa os serviços que já existem na sua máquina.

### Recursos

- Descoberta automática das máquinas Batocera na rede Wi-Fi local (ou conexão por IP).
- Com um jogo rodando, a ficha dele abre sozinha: capa, ano, desenvolvedora, publicadora, gênero, jogadores, nota, partidas, tempo jogado e descrição.
- Um cartão "Jogando agora" fica no topo da lista de sistemas, para voltar ao jogo em execução com um toque.
- Lista de sistemas (com logotipos) e dos jogos de cada sistema, com busca.
- Abre o manual (PDF) direto do Batocera. O botão só aparece quando o arquivo existe de fato.
- Sem manual local, o app oferece uma lista de fontes online e abre a busca no navegador.
- Tela "Máquina" com modelo, CPU, temperatura, memória, resolução, espaço livre, IP, versão do Batocera e tempo ligado.
- Carrossel de imagens na ficha do jogo (Game, Logo e Poster); toque e segure numa imagem para salvá-la na galeria

### Requisitos

- Celular Android na **mesma rede** do Batocera.
- Batocera com o serviço web do EmulationStation acessível na porta **1234** (estava ativo por padrão nos nossos testes).
- Só para a tela "Máquina": acesso SSH ao Batocera (usuário `root`). A senha é pedida uma vez e guardada no armazenamento seguro do celular.

Testado em: Batocera 40, Raspberry Pi 4, Android (Xiaomi). Relatos de outras configurações são muito bem-vindos.

### Instalação

1. Abra a página de [Releases](../../releases) e baixe o `.apk` mais recente.
2. Abra o arquivo no celular e permita a instalação quando o Android pedir.
3. Abra o app. O seu Batocera deve aparecer em alguns segundos.

### Segurança

- O app fala com o Batocera por **HTTP** sem criptografia e por **SSH com senha**, como o Batocera faz por padrão. Use apenas em rede confiável.
- A senha SSH não sai do celular, a não ser para entrar no seu próprio Batocera.
- O app não envia dados a nenhum servidor do autor. A busca de manuais online só abre o navegador com uma pesquisa.
- Considere trocar a senha padrão do root do Batocera.

### Limitações

- Somente Android por enquanto (iOS está nos planos).
- Manuais de fontes online não são baixados automaticamente.

### Licença

GPL-3.0. Veja o arquivo [LICENSE](LICENSE).

Copyright (C) 2026 Alex Ferreira. Este programa é software livre: você pode redistribuí-lo e/ou modificá-lo sob os termos da Licença Pública Geral GNU, conforme publicada pela Free Software Foundation, na versão 3 da Licença ou (a seu critério) qualquer versão posterior. Ele é distribuído na esperança de que seja útil, mas SEM QUALQUER GARANTIA.
