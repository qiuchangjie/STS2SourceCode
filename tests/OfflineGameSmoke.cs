using System;
using System.Linq;
using Godot;
using MegaCrit.Sts2.Core.Helpers;
using MegaCrit.Sts2.Core.Map;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Models.Encounters;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Saves;
using MegaCrit.Sts2.Core.Settings;

namespace MegaCrit.Sts2.Tests;

public partial class OfflineGameSmoke : Node
{
    public override async void _Ready()
    {
        try
        {
            if (!CommandLineHelper.HasArg("offline") || CommandLineHelper.GetValue("clientId") != "9001")
            {
                throw new InvalidOperationException("游戏冒烟测试必须使用独立的离线测试账号 9001");
            }
            var game = GD.Load<PackedScene>("res://scenes/game.tscn").Instantiate<NGame>();
            game.StartOnMainMenu = false;
            AddChild(game);
            var deadline = Time.GetTicksMsec() + 30000;
            while (SaveManager.Instance.Progress == null)
            {
                if (Time.GetTicksMsec() > deadline) { throw new TimeoutException("游戏初始化超时"); }
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            }
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            bool? receivedAutoAspectRatio = null;
            game.WindowChange += isAspectRatioAuto => receivedAutoAspectRatio = isAspectRatioAuto;
            if (game.EmitSignal(NGame.SignalName.WindowChange, true) != Error.Ok || receivedAutoAspectRatio != true)
            {
                throw new InvalidOperationException("窗口变化信号未传递自动宽高比状态");
            }
            SaveManager.Instance.PrefsSave.FastMode = FastModeType.Instant;
            SaveManager.Instance.SetFtuesEnabled(false);
            var run = await game.StartNewSingleplayerRun(ModelDb.Character<Ironclad>(), true, ActModel.GetDefaultList(), Array.Empty<ModifierModel>(), "OFFLINE_SMOKE");
            await RunManager.Instance.EnterMapCoordDebug(new MapCoord(0, 0), RoomType.Monster, model: ModelDb.Encounter<NibbitsWeak>().ToMutable(), showTransition: false);
            if (run.CurrentRoom is not CombatRoom combat || !combat.Enemies.Any())
            {
                throw new InvalidOperationException("单人战斗未成功创建敌人");
            }
            await SaveManager.Instance.SaveRun(null);
            var loaded = SaveManager.Instance.LoadRunSave();
            if (!loaded.Success || loaded.SaveData == null || loaded.SaveData.SerializableRng.Seed != run.Rng.StringSeed)
            {
                throw new InvalidOperationException("单人游戏存档未能正确重新读取");
            }
            var restored = RunState.FromSerializable(loaded.SaveData);
            if (restored.Players[0].Character.Id != run.Players[0].Character.Id)
            {
                throw new InvalidOperationException("重新读取的角色数据不一致");
            }
            GD.Print("离线游戏测试通过：游戏初始化、窗口变化信号、单人战斗、敌人创建和游戏存档重新读取");
            game.QueueFree();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            GetTree().Quit(0);
        }
        catch (Exception exception)
        {
            GD.PushError("离线游戏测试失败：" + exception);
            GetTree().Quit(1);
        }
    }
}
