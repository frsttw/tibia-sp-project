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

## Casas e recompensas

O catálogo de casas lê os imóveis do mundo que você instalou. No Canary padrão, a aquisição segue o processo nativo. A compra imediata pelo painel exige uma base que ofereça a função `House:tryLocalPurchase`. O retorno à própria casa respeita o bloqueio de combate.

O calendário usa a data local do servidor. O comando `!daily` exibe a recompensa. O resgate depende de espaço livre e dos itens oferecidos pelo catálogo da base.

## Recuperação e remoção

O instalador guarda os arquivos originais em `.frstt-edition`, dentro da pasta do cliente. Para restaurar, feche o mundo, abra o mesmo instalador, selecione as mesmas pastas e escolha **Remover edição**. O banco, os personagens e os arquivos de configuração ficam na base.

Se a instalação for interrompida, feche o cliente e o servidor e execute de novo o mesmo instalador com as mesmas pastas. Se houver conflito com um arquivo que foi editado à mão, guarde uma cópia da edição antes de trocar o arquivo pela versão instalada ou original.

[Voltar ao projeto](../README.md)
