# VFXToolKits em cinco minutos

1. Baixe o [plugin 0.5.0](https://github.com/pize333/VFXTool-Kits/releases/download/v0.5.0/VFXToolKits-0.5.0.rbxmx). Em uma place de teste, insira o modelo no ServerStorage e salve o Script externo como plugin local. Deixe o VFXRuntime dentro dele.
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

## Melhorar o desempenho

Em **Tools → Optimize**, selecione o modelo e clique em **Analyze**. Use **Next** para revisar. O número é uma estimativa de partículas por segundo. Para aplicar, clique em **Optimize now**. Duplicatas ficam ativas por padrão. A opção **Disable copies** desativa cópias prováveis e pode mudar o visual. Nada é apagado. Use Ctrl+Z para desfazer.

## Personalizar

Em **Tools → Theme**, escolha um tema ou digite cores hexadecimais. Clique em **Save appearance**. Para voltar, use **Restore defaults**.
