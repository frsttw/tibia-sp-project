<p align="center">
  <img src="art/cover.png" alt="Tibia SP Project — FRSTT Edition. Uma trilha à luz de um eclipse sobre as montanhas.">
  <br><sub>Arte da capa gerada com IA / AI-generated cover art</sub>
</p>

# Tibia SP Project — FRSTT Edition

**Um mundo local para jogar no seu ritmo.** Projeto de [frsttw](https://github.com/frsttw).

[Português (Brasil)](#português-brasil) · [English](#english) · [Versões / Releases](https://github.com/frsttw/tibia-sp-project/releases)

## Português (Brasil)

A FRSTT Edition reúne melhorias do projeto pessoal de **frsttw** para quem já tem um mundo local no Windows. O instalador aplica os módulos ao OTClient e ao Canary. Depois, você entra no seu mundo com o mesmo launcher e a mesma conta.

| Recurso | Como usar |
| --- | --- |
| HUD de caça e perfis | A disposição do HUD, os atalhos e as opções ficam com cada personagem. Use `Ctrl+Shift+O` para restaurar o layout inicial. |
| Bolsas e saque | Use **Organizar** para distribuir os itens e **Filtro** para escolher regras, exceções e bolsas de destino. |
| Interação próxima | Pressione `E` para interagir com elementos próximos. `M` alterna o minimapa. Os atalhos ficam na categoria **FRSTT Edition**. |
| Casas locais | Pesquise por cidade, nome ou ocupação. Use **Voltar para casa** para viajar à entrada de uma casa sua, fora de combate. |
| Calendário | Digite `!daily` para consultar a recompensa do dia. |
| Personagens simulados | Residentes patrulham cidades e saem em expedições com suprimentos, caça e saque. Abra o ranking com `!residentes`. Configure um comerciante local para listar itens no Market. |

### Instalação

1. Prepare uma base funcional com **OTClient 4.2** e **Canary 3.6.1** no mesmo PC, com mundo, cliente compatível, login e banco próprios. O Canary deve usar `ip = "127.0.0.1"` e `bindOnlyGlobalAddress = true`.
2. Feche o cliente e o servidor. Em [Versões](https://github.com/frsttw/tibia-sp-project/releases), baixe **Tibia-SP-FRSTT-Edition-Setup.exe** e confira o SHA-256 publicado ao lado do arquivo.
3. Abra o instalador, escolha **Português (Brasil)**, selecione as duas pastas e clique em **Verificar pastas** e **Instalar edição**. Em seguida, abra o mundo como de costume.

O pacote é um complemento para uma instalação existente. O mundo, os arquivos comerciais do jogo e os dados pessoais ficam na sua base local. Consulte o [guia em português](docs/pt-BR.md) para requisitos, atualização e restauração.

**Prévia de testes.** A instalação e a restauração foram verificadas em pastas isoladas. Os recursos ainda precisam de uma sessão completa em jogo na base pública.

## English

**Play on your own terms, in your own local world.** Maintained by [frsttw](https://github.com/frsttw).

FRSTT Edition brings quality-of-life improvements from **frsttw**’s personal project to a working Windows setup. The installer applies modules to OTClient and Canary. Launch your world and sign in as usual afterward.

| Feature | How to use it |
| --- | --- |
| Hunting HUD and profiles | Layout, hotkeys, and settings follow each character. Press `Ctrl+Shift+O` to restore the default layout. |
| Bags and loot | Use **Organize** to route items and **Filter** to set rules, exceptions, and destination bags. |
| Nearby interaction | Press `E` to interact nearby and `M` to toggle the minimap. Find your shortcuts under **FRSTT Edition**. |
| Local housing | Browse by town, name, or occupancy. Use **Return home** outside combat to travel to the entrance of a house you own. |
| Calendar | Type `!daily` to view the daily reward. |
| Simulated characters | Residents patrol towns and head out on expeditions to hunt and gather loot. Open their ranking with `!residents`. Configure a local merchant to list expedition loot on the Market. |

### Installation

1. Prepare a working **OTClient 4.2** and **Canary 3.6.1** setup on the same Windows PC, with your own world, compatible client resources, local login, and database. Set `ip = "127.0.0.1"` and `bindOnlyGlobalAddress = true` in Canary.
2. Close the game and server. Download **Tibia-SP-FRSTT-Edition-Setup.exe** from [Releases](https://github.com/frsttw/tibia-sp-project/releases) and check it against the SHA-256 file.
3. Open the installer, select **English**, select both folders, then choose **Check folders** and **Install edition**. Start your world normally.

This add-on requires an existing setup. The world, commercial game files, and personal data reside in your own local installation. See the [English guide](docs/en.md) for requirements, updates, and removal.

**Testing preview.** Setup and file restoration were verified in isolated folders. The features still need a full gameplay session on the public build.

---

[Créditos e licenças / Credits and licenses](licenses/CREDITS.md) · [Canary](https://github.com/opentibiabr/canary/tree/v3.6.1) · [OTClient](https://github.com/opentibiabr/otclient/tree/4.2)
