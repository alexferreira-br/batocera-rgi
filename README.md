# Batocera RGI (Remote Game Info)

**English** | [Português](#português)

An unofficial Android app that finds Batocera machines on your local network, shows the game that is running right now (images, details, description) and opens its manual. You can also browse every system and game on the machine, and check the machine's hardware and system info.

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

- Automatic discovery of Batocera machines on the local Wi-Fi (or connect by IP). Machines you already connected to are remembered.
- The machine name (hostname) is shown next to the IP in the machine list and in the systems screen.
- If a game is running, its sheet opens automatically: images, year, developer, publisher, genre, players, rating, play count, play time and description.
- A "Playing now" card stays at the top of the system list, so you can get back to the running game with one tap.
- Image carousel on the game sheet (Game, Logo and Poster). Long-press an image to save it to your gallery (album "Batocera RGI").
- Browse systems (with their logos) and the games of each system, with search. The "Screenshots" system is hidden from the list.
- Open the game manual (PDF) straight from Batocera. The manual button only shows when the file really exists.
- When there is no local manual, the app offers a list of online sources and opens the search in your browser.
- "Machine" screen with name, model, CPU, temperature, memory, resolution, free space, IP, Batocera version and uptime.
- If a machine cannot be reached, the app tells you why (port closed, timeout, unexpected answer).

## Requirements

- Android phone on the **same network** as the Batocera.
- Batocera with the EmulationStation web service reachable on port **1234** (it was active by default in our tests).
- For the "Machine" screen only: SSH access to the Batocera (user `root`). The password is asked once and stored in the phone's secure storage.

Tested on: Batocera 40 (Raspberry Pi 4 and Raspberry Pi 3B+) and Batocera 43 (x86_64 PC), Android (Xiaomi). Reports from other setups are very welcome.

## Install

1. Go to the [latest release](../../releases/latest) and download the `.apk`.
2. Open the file on your phone and allow the installation when Android asks.
3. Open the app. Your Batocera should show up in a few seconds.

To update, install the new APK over the old one. The saved IPs and SSH password are kept.

## How to use

1. Open the app and tap a machine in the list. If it does not show up, type its IP in the box at the bottom and tap **Connect**.
2. If a game is running, its sheet opens. Tap **Back** to see the systems. The "Playing now" card takes you back to the game.
3. Tap a system logo to list its games, then tap a game to see its sheet.
4. On the sheet: swipe the images, long-press one to save it, and tap **Open manual** (or **Search manual** to look for it online).
5. Use the **Machine** button on the systems screen to see the hardware and system info.
6. The refresh button reloads the running game and the systems. The app does not refresh by itself.

## Troubleshooting

- **The machine is not found:** check that the phone is on the same Wi-Fi as the Batocera (not mobile data, a guest network or a VPN) and that your router does not isolate Wi-Fi clients. Then type the IP manually. The message on the screen says what failed.
- **It opens in the phone's browser but not in the app:** tell us the message shown by the app, your Batocera version and your phone model by opening an issue.
- **The name does not show in the list:** it is detected through the network (NetBIOS or DNS), which depends on your router. Open the **Machine** screen once and the name is saved.
- **The Machine screen asks for a password again:** it was wrong or was changed. Use the key button to enter the new one.

## Security notes

- The app talks to Batocera over plain **HTTP** and **SSH with password**, as Batocera does by default. Use it only on a network you trust.
- The SSH password never leaves your phone, except to log in to your own Batocera.
- The app sends no data to any server of the author. Searching for manuals online only opens your browser with a search.
- Consider changing the default Batocera root password.

## Limitations

- Android only for now (iOS is planned).
- Manuals from online sources are not downloaded automatically.
- Machine names depend on the network; in some setups they only appear after visiting the **Machine** screen.

## Changelog

- **1.2.0**: machine name (hostname) in the list and in the systems screen; works with Batocera setups that answer "no game running" in plain text (seen on Batocera 40, Raspberry Pi 3B+); more patient connection test and clearer error messages.
- **1.1.0**: image carousel (Game, Logo, Poster) with save to gallery; the "Screenshots" system is hidden.
- **1.0.0**: first release.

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

App Android **não oficial** que encontra máquinas Batocera na rede local, mostra o jogo que está em execução (imagens, dados, descrição) e abre o manual dele. Também permite navegar por todos os sistemas e jogos da máquina e ver as informações de hardware e de sistema.

> **Sem vínculo com a equipe do Batocera.** "Batocera" é o nome de um projeto independente de código aberto. O app apenas usa os serviços que já existem na sua máquina.

### Recursos

- Descoberta automática das máquinas Batocera na rede Wi-Fi local (ou conexão por IP). As máquinas já conectadas ficam guardadas.
- O nome da máquina (hostname) aparece junto do IP, na lista de máquinas e na tela de sistemas.
- Com um jogo rodando, a ficha dele abre sozinha: imagens, ano, desenvolvedora, publicadora, gênero, jogadores, nota, partidas, tempo jogado e descrição.
- Um cartão "Jogando agora" fica no topo da lista de sistemas, para voltar ao jogo em execução com um toque.
- Carrossel de imagens na ficha do jogo (Game, Logo e Poster). Toque e segure numa imagem para salvá-la na galeria (álbum "Batocera RGI").
- Lista de sistemas (com logotipos) e dos jogos de cada sistema, com busca. O sistema "Screenshots" fica oculto da lista.
- Abre o manual (PDF) direto do Batocera. O botão só aparece quando o arquivo existe de fato.
- Sem manual local, o app oferece uma lista de fontes online e abre a busca no navegador.
- Tela "Máquina" com nome, modelo, CPU, temperatura, memória, resolução, espaço livre, IP, versão do Batocera e tempo ligado.
- Se uma máquina não puder ser acessada, o app mostra o motivo (porta fechada, tempo esgotado, resposta inesperada).

### Requisitos

- Celular Android na **mesma rede** do Batocera.
- Batocera com o serviço web do EmulationStation acessível na porta **1234** (estava ativo por padrão nos nossos testes).
- Só para a tela "Máquina": acesso SSH ao Batocera (usuário `root`). A senha é pedida uma vez e guardada no armazenamento seguro do celular.

Testado em: Batocera 40 (Raspberry Pi 4 e Raspberry Pi 3B+) e Batocera 43 (PC x86_64), Android (Xiaomi). Relatos de outras configurações são muito bem-vindos.

### Instalação

1. Abra a [última versão](../../releases/latest) e baixe o `.apk`.
2. Abra o arquivo no celular e permita a instalação quando o Android pedir.
3. Abra o app. O seu Batocera deve aparecer em alguns segundos.

Para atualizar, instale o APK novo por cima do antigo. Os IPs e a senha SSH salvos são mantidos.

### Como usar

1. Abra o app e toque numa máquina da lista. Se ela não aparecer, digite o IP na caixa de baixo e toque em **Conectar**.
2. Se houver um jogo rodando, a ficha dele abre. Toque em **Voltar** para ver os sistemas. O cartão "Jogando agora" leva de volta ao jogo.
3. Toque no logotipo de um sistema para listar os jogos e toque num jogo para ver a ficha.
4. Na ficha: deslize as imagens, toque e segure uma para salvá-la, e toque em **Abrir manual** (ou **Buscar manual**, para procurar online).
5. Use o botão **Máquina**, na tela de sistemas, para ver as informações de hardware e de sistema.
6. O botão de atualizar recarrega o jogo em execução e os sistemas. O app não atualiza sozinho.

### Solução de problemas

- **A máquina não é encontrada:** confira se o celular está no mesmo Wi-Fi do Batocera (não no 4G ou 5G, numa rede de convidados ou numa VPN) e se o roteador não isola os clientes do Wi-Fi. Depois digite o IP manualmente. A mensagem na tela diz o que falhou.
- **Abre no navegador do celular, mas não no app:** abra uma issue com a mensagem mostrada pelo app, a versão do Batocera e o modelo do celular.
- **O nome não aparece na lista:** ele é detectado pela rede (NetBIOS ou DNS), o que depende do roteador. Abra a tela **Máquina** uma vez e o nome fica guardado.
- **A tela Máquina pede a senha de novo:** ela estava errada ou foi trocada. Use o botão de chave para informar a nova.

### Segurança

- O app fala com o Batocera por **HTTP** sem criptografia e por **SSH com senha**, como o Batocera faz por padrão. Use apenas em rede confiável.
- A senha SSH não sai do celular, a não ser para entrar no seu próprio Batocera.
- O app não envia dados a nenhum servidor do autor. A busca de manuais online só abre o navegador com uma pesquisa.
- Considere trocar a senha padrão do root do Batocera.

### Limitações

- Somente Android por enquanto (iOS está nos planos).
- Manuais de fontes online não são baixados automaticamente.
- Os nomes das máquinas dependem da rede; em alguns ambientes só aparecem depois de visitar a tela **Máquina**.

### Histórico de versões

- **1.2.0**: nome da máquina (hostname) na lista e na tela de sistemas; funciona com Batocera que responde "sem jogo em execução" em texto simples (visto no Batocera 40, Raspberry Pi 3B+); teste de conexão mais paciente e mensagens de erro mais claras.
- **1.1.0**: carrossel de imagens (Game, Logo, Poster) com salvamento na galeria; o sistema "Screenshots" fica oculto.
- **1.0.0**: primeira versão.

### Licença

GPL-3.0. Veja o arquivo [LICENSE](LICENSE).

Copyright (C) 2026 Alex Ferreira. Este programa é software livre: você pode redistribuí-lo e/ou modificá-lo sob os termos da Licença Pública Geral GNU, conforme publicada pela Free Software Foundation, na versão 3 da Licença ou (a seu critério) qualquer versão posterior. Ele é distribuído na esperança de que seja útil, mas SEM QUALQUER GARANTIA.
