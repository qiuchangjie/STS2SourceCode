using System;
using Godot;
using MegaCrit.Sts2.Core.Daily;
using MegaCrit.Sts2.Core.Debug;
using MegaCrit.Sts2.Core.Helpers;
using MegaCrit.Sts2.Core.Platform;
using MegaCrit.Sts2.Core.Platform.Steam;
using MegaCrit.Sts2.Core.Saves;

namespace MegaCrit.Sts2.Tests;

public partial class OfflineServicesSmoke : Node
{
    public override async void _Ready()
    {
        try
        {
            Require(CommandLineHelper.HasArg("offline"), "没有识别 -- 后面的离线参数");
            Require(!SteamInitializer.Initialized, "离线模式启动了 Steam");
            Require(!SentryService.IsEnabled, "离线模式启动了遥测服务");
            if (Engine.HasSingleton("SentrySDK"))
            {
                Require(!Engine.GetSingleton("SentrySDK").Call("is_enabled").AsBool(), "离线模式启动了原生遥测服务");
            }
            Require(PlatformUtil.PrimaryPlatform == PlatformType.None, "离线模式未使用本地平台");
            var timeTask = TimeServer.FetchDailyTime();
            Require(timeTask.IsCompletedSuccessfully, "离线模式仍然等待服务器时间");
            Require(await timeTask == null, "离线时间请求没有交给本地时间回退逻辑");
            var saveStore = new GodotFileIo("user://offline_tests");
            var content = Guid.NewGuid().ToString();
            await saveStore.WriteFileAsync("round_trip.txt", content);
            Require(await saveStore.ReadFileAsync("round_trip.txt") == content, "本地存档读写不一致");
            GD.Print("离线服务测试通过：启动参数、本地平台、遥测、时间回退和本地存档");
            GetTree().Quit(0);
        }
        catch (Exception exception)
        {
            GD.PushError("离线服务测试失败：" + exception.Message);
            GetTree().Quit(1);
        }
    }

    private static void Require(bool condition, string message)
    {
        if (!condition)
        {
            throw new InvalidOperationException(message);
        }
    }
}
