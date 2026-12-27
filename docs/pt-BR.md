# Guia da FRSTT Edition

## Antes de instalar

Use Windows 10 ou 11 de 64 bits, com .NET Framework 4.8, [OTClient 4.2](https://github.com/opentibiabr/otclient/releases/tag/4.2) e [Canary 3.6.1](https://github.com/opentibiabr/canary/releases/tag/v3.6.1). O cliente precisa ter a estrutura de módulos descompactada e o servidor precisa já abrir um mundo local jogável. Use um mundo, arquivos de cliente e demais recursos compatíveis que você tenha direito de usar.

A pasta do cliente contém `init.lua` e `modules`. A pasta do servidor contém `canary.exe`, `config.lua` e `data/scripts`. Em `config.lua`, mantenha:

```lua
ip = "127.0.0.1"
bindOnlyGlobalAddress = true
```

Confira também se o serviço de login e o banco de dados usam o endereço local. As opções do seu mundo, como experiência e regras de combate, continuam nas configurações da base.

## Jogar e atualizar

1. Feche o cliente e o servidor. Abra o instalador e selecione as duas pastas.
2. Clique em **Verificar pastas**. Se aparecer um arquivo incompatível, use uma cópia limpa do OTClient 4.2 em uma pasta separada.
3. Clique em **Instalar edição** e inicie a base normalmente. Os módulos do cliente ficam disponíveis ao entrar em um mundo local com a edição instalada no servidor.
4. Para atualizar, use **Remover edição** no instalador da versão em uso e então instale a versão nova. Guarde os instaladores junto aos respectivos arquivos SHA-256.

Confira o executável no PowerShell e compare o resultado com o arquivo `.sha256` da release.

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath '.\Tibia-SP-FRSTT-Edition-Setup.exe'
```

## Experiência, viagens e compras

A barra acima do personagem mostra o progresso no nível e anima os ganhos de experiência. Em um mundo com a edição instalada, abra **Viagens** no mapa para pesquisar destinos. A lista de Hunts mostra apenas os destinos cujo nível mínimo seu personagem alcançou. O servidor exige uma área protegida, sem bloqueio de combate, para viajar.

O renascimento usa a última cidade registrada perto de um templo em área protegida. A viagem para uma cidade autorizada também atualiza esse registro.

O administrador pode criar `data/frstt_sp_travel.lua` na pasta do Canary e reiniciar o servidor. Sem esse arquivo, a lista de destinos diretos começa vazia. Escolha apenas cidades e pontos que seu mundo permite acessar. O servidor valida os destinos e níveis.

```lua
return {
    towns = {1, 2}, -- IDs de cidades do seu mundo
    hunts = {
        -- Exemplo de formato. Substitua pelas coordenadas do seu mapa.
        -- {name = "Área de caça", level = 20, position = {x = 1000, y = 1000, z = 7}},
    },
}
```

Em **Compras**, abra a mochila da Loja e arraste um item para a mochila principal ou para uma bolsa sua aberta. A transferência respeita as restrições do item e a capacidade da bolsa.

## Casas e recompensas

O catálogo de casas lê os imóveis do mundo que você instalou. No Canary padrão, a aquisição segue o processo nativo. A compra imediata pelo painel exige uma base que ofereça a função `House:tryLocalPurchase`. O retorno à própria casa respeita o bloqueio de combate.

O calendário usa a data local do servidor. O comando `!daily` exibe a recompensa. O resgate depende de espaço livre e dos itens oferecidos pelo catálogo da base.

## Personagens simulados

Os residentes aparecem nas cidades do seu mapa. Quando há um caminho a pé até uma área de caça próxima no mesmo andar, alguns compram suprimentos, partem em expedição e voltam com o saque. Eles coletam somente de criaturas que caçaram sem participação de jogadores. O comando `!residentes` mostra níveis, experiência e vitórias dos figurantes. A progressão e o estoque ficam no banco desse mundo.

Ao iniciar o mundo, o servidor cria o comerciante **FRSTT Market** com login bloqueado. Se o nome estiver em uso, ele escolhe outro nome de serviço. As ofertas dos residentes aparecem no Market nativo, e você pode comprá-las com o seu próprio personagem.

Para personalizar o comportamento, crie `data/frstt_sp_residents.lua` na pasta do Canary e reinicie o servidor. Use `marketMerchant = ""` para desativar as ofertas dos residentes. Uma instalação que já usa um comerciante dedicado pode manter o nome exato desse personagem em `marketMerchant`.

```lua
return {
    marketMerchant = "@automatic",
    maxResidents = 120,
}
```

Os figurantes guardam o saque no depósito e anunciam parte dos itens negociáveis no Market. Use `marketPrices` com pares de ID e preço para definir valores ou habilitar outros itens negociáveis da sua base. Os itens empilháveis que o Canary aceita no estoque podem receber um preço padrão.

O mesmo arquivo pode definir `residentsPerDistrict`, `huntRadius`, `discoverHunts` e `duels`. Os duelos começam desligados e respeitam o tipo de mundo e as áreas protegidas. Use `enabled = false` para pausar a simulação. Para mundos personalizados, `landmarks` aceita pontos por ID da cidade. Cada expedição de `expeditions` informa o ID `town`, o nível `tier` de 1 a 4 e listas `outbound`, `inbound` e `depot` com pontos `{x, y, z}` do seu mapa. O primeiro ponto de `outbound` funciona como parada de suprimentos. Rotas que atravessam andares precisam incluir os pontos de entrada e saída de cada escada.

Use `hunts` e `explorers` para indicar áreas de caça e exploração adicionais. Cada entrada tem o formato `{x, y, z, tier}`, com nível de 1 a 4. O arquivo de configurações do servidor permanece na sua instalação após atualizações.

## Recuperação e remoção

O instalador guarda os arquivos originais em `.frstt-edition`, dentro da pasta do cliente. Para restaurar, feche o mundo, abra o mesmo instalador, selecione as mesmas pastas e escolha **Remover edição**. O banco, os personagens e os arquivos de configuração ficam na base.

Se a instalação for interrompida, feche o cliente e o servidor e execute de novo o mesmo instalador com as mesmas pastas. Se houver conflito com um arquivo que foi editado à mão, guarde uma cópia da edição antes de trocar o arquivo pela versão instalada ou original.

[Voltar ao projeto](../README.md)
