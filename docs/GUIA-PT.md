# VFXToolKits em cinco minutos

1. Baixe o [plugin 0.8.0](https://github.com/pize333/VFXTool-Kits/releases). Em uma place de teste, insira o modelo no ServerStorage e salve o Script externo como plugin local. Mantenha os dois módulos Rock e VFXRuntime dentro dele.
2. Abra o plugin e clique em **? Help → Português**. A ajuda acompanha a aba aberta.
3. Crie uma Part chamada Impact no Workspace. Coloque um ParticleEmitter dentro dela e desligue Enabled. Selecione Impact.
4. Em **Playback → Emit Code**, clique em **Preview particles**. Para usar no jogo, clique em **Install module** uma vez nessa place. Isso adiciona o módulo ao ReplicatedStorage.
5. O código aparece assim que você seleciona o efeito. Clique em **Select code** e copie com Ctrl+C. Cole em um LocalScript dentro de StarterPlayer → StarterPlayerScripts. Clique em Play.

```lua
local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))
VFX.emit({"Impact"})
```

A primeira linha carrega a biblioteca, como um import em JavaScript. A segunda dispara o efeito para o jogador local. Repita a segunda linha no evento da sua habilidade. Se mover ou renomear a Part, gere o código novamente.

**Burst** controla a quantidade por emissor. **Delay** é a espera em segundos. **Flash** controla por quanto tempo luzes, feixes e rastros desligados ficam ativos. Se preferir trabalhar sem módulo, troque Mode para Standalone e gere novamente.

## Novidades da 0.8

- **Efeito reutilizável.** Guarde um modelo de efeito em ReplicatedStorage e crie uma cópia onde quiser. A cópia toca e se apaga sozinha quando a última partícula some.

```lua
local VFX = require(game.ReplicatedStorage:WaitForChild("VFXRuntime"))
VFX.spawn(game.ReplicatedStorage.Effects.Hit, game.Players.LocalPlayer.Character)
```

- `VFX.emit("Effects/Impact")` aceita caminho curto. `VFX.stop("Effects/Impact")` cancela o que ainda não disparou.
- **Atualizar sem medo.** Se já existir um VFXRuntime antigo, o botão vira **Upgrade module**. A cópia antiga fica renomeada (por exemplo `VFXRuntime_0.7.0_backup`) e Ctrl+Z desfaz tudo.
- **Ver antes de mudar.** Em Edit, deixe Value vazio para ver o valor atual. **Use current** copia esse valor e **Enter** aplica. Em Style, **From selection** e **Load curve** leem o gradiente e a curva do efeito selecionado.
- **Atalhos.** Na barra do plugin há **Emit FX** e **Stop FX**. Para criar teclas, abra File → Advanced → Customize Shortcuts e busque VFXToolKits.
- O plugin ficou mais leve em places grandes: as atualizações acontecem uma vez por quadro e só para as ferramentas abertas.

## Ferramentas dentro do viewport

Tudo abre **por cima da cena 3D**, como um HUD. O botão **VFXToolKits** da barra de plugins mostra o painel (à direita) e a **barra rápida** (canto inferior direito). Na primeira vez aparece o cartão **How it works** com os quatro passos: selecionar, **Emit** para ver, ajustar e **Code** para usar no jogo.

Na barra rápida, **Emit** e **Stop** tocam a seleção. **Timing**, **Resize**, **Retime**, **Color** e **Code** abrem as ferramentas, **Panel** mostra ou esconde o painel e **?** reabre o cartão. Arraste cada janela pela barra de título; a posição fica salva. **×** fecha uma janela e **Close** fecha todas. Enter aplica o campo.

1. Selecione um ParticleEmitter com Rate 30 (ou a Part que o contém). Clique em **Disable** para interromper a emissão automática. Enable e Disable alteram a cena na hora.
2. Em **Timing** (janela "Emit · timing"), use Delay 0.2 e Duration 0.5. Clique em **Apply timing** e depois em **Emit**. A emissão espera 0,2 segundo e funciona por meio segundo. As partículas já lançadas duram até o fim de Lifetime.
3. Para uma rajada, use Duration 0 e Burst count 12. Para encerrar a prévia, use **Stop**. Para remover os atributos EmitCount, EmitDelay e EmitDuration, use **Clear timing**. Ctrl+Z desfaz as alterações.
4. Em Emit Code, escolha **Module setup** e instale o VFXRuntime 0.8. Se já existir uma versão anterior, use **Upgrade module**: ela é renomeada e mantida. O plugin nunca apaga um módulo existente. Use **Select all** e Ctrl+C. Cole em um LocalScript em StarterPlayerScripts.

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
