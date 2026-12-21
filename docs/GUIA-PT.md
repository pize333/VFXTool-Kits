# VFXToolKits em cinco minutos

1. Baixe o [plugin 0.7.0](https://github.com/pize333/VFXTool-Kits/releases/download/v0.7.0/VFXToolKits-0.7.0.rbxmx). Em uma place de teste, insira o modelo no ServerStorage e salve o Script externo como plugin local. Mantenha os dois módulos Rock e VFXRuntime dentro dele.
2. Abra o plugin e clique em **? Help → Português**. A ajuda acompanha a aba aberta.
3. Crie uma Part chamada Impact no Workspace. Coloque um ParticleEmitter dentro dela e desligue Enabled. Selecione Impact.
4. Em **Playback → Emit Code**, clique em **Preview particles**. Para usar no jogo, clique em **Install module** uma vez nessa place. Isso adiciona o módulo ao ReplicatedStorage.
5. Clique em **Generate Luau → Select code** e copie com Ctrl+C. Cole em um LocalScript dentro de StarterPlayer → StarterPlayerScripts. Clique em Play.

```lua
local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))
VFX.emit({"Impact"})
```

A primeira linha carrega a biblioteca, como um import em JavaScript. A segunda dispara o efeito para o jogador local. Repita a segunda linha no evento da sua habilidade. Se mover ou renomear a Part, gere o código novamente.

**Burst** controla a quantidade por emissor. **Delay** é a espera em segundos. **Flash** controla por quanto tempo luzes, feixes e rastros desligados ficam ativos. Se preferir trabalhar sem módulo, troque Mode para Standalone e gere novamente.

## Usar as janelas flutuantes

Clique em **Windows** no topo do plugin. Abra **Properties**, **Emit** e **Emit Code**. Arraste pela barra de título para posicionar as janelas.

1. Selecione um ParticleEmitter com Rate 30. Clique em **Disable** para interromper a emissão automática. Enable e Disable alteram a cena na hora.
2. Em Properties, use Delay 0.2 e Duration 0.5. Clique em **Apply timing** e depois em **Emit**. A emissão espera 0,2 segundo e funciona por meio segundo. As partículas já lançadas duram até o fim de Lifetime.
3. Para uma rajada, use Duration 0 e Burst count 12. Para encerrar a prévia, use **Stop**. Para remover os atributos EmitCount, EmitDelay e EmitDuration, use **Clear timing**. Ctrl+Z desfaz as alterações.
4. Em Emit Code, escolha **Module setup** e instale o VFXRuntime 0.7. Se já existir uma versão anterior em ReplicatedStorage, faça backup e renomeie antes. O plugin nunca substitui um módulo existente. Use **Select all** e Ctrl+C. Cole em um LocalScript em StarterPlayerScripts.

**Resize** muda tamanho, largura ou alcance. **Retime** multiplica Lifetime, Delay e Duration. **Reset** volta o multiplicador para 1. Para reverter uma alteração aplicada, use Ctrl+Z. **Color** aceita RGB ou hexadecimal e substitui gradientes por uma cor única.

O modo Standalone da aba Playback usa seus próprios valores. Para respeitar os atributos por efeito, use a janela Emit Code com o módulo atualizado.

## Melhorar o desempenho

Em **Tools → Optimize**, selecione o modelo e clique em **Analyze**. Use **Next** para revisar. O número é uma estimativa de partículas por segundo. Para aplicar, clique em **Optimize now**. Duplicatas ficam ativas por padrão. A opção **Disable copies** desativa cópias prováveis e pode mudar o visual. Nada é apagado. Use Ctrl+Z para desfazer.

## Personalizar

Em **Tools → Theme**, escolha um tema ou digite cores hexadecimais. Clique em **Save appearance**. Para voltar, use **Restore defaults**.

## Fazer a primeira cratera

Em **Playback → Rocks**, clique em **Install Rock** uma vez. Escolha **Slam**, clique em **Select Rock code** e copie as duas linhas para um LocalScript em StarterPlayer → StarterPlayerScripts. Aperte Play com o personagem em cima de um chão sólido.

```lua
local Rock = require(game.ReplicatedStorage:WaitForChild("Rock"))
Rock.AtPlayer("Slam")
```

Para um rastro de 30 studs, use `Rock.AtPlayer("Dash", 30)`. Para um impacto na parede, olhe para uma parede próxima e use Smash. Para limpar os efeitos, use `Rock.Clear()`. A destruição é visual. Nenhuma peça do cenário é removida.

As 14 formas já estão no código. Se quiser usar o FBX, importe RockFragments.fbx no Studio, selecione o Model com as 26 MeshParts e clique em **Use imported stones**. Faça isso antes de entrar em Play. O modelo original continua no lugar.
