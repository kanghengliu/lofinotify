using System;
using System.IO;
using System.Reflection;
using BepInEx;
using BepInEx.Configuration;
using BepInEx.Logging;
using HarmonyLib;

namespace LofiNotifyPlugin
{
    [BepInPlugin(PluginGuid, PluginName, PluginVersion)]
    public class Plugin : BaseUnityPlugin
    {
        public const string PluginGuid = "com.lofinotify.plugin";
        public const string PluginName = "LofiNotify";
        public const string PluginVersion = "1.1.0";

        internal static ManualLogSource Log;
        internal static string EventFilePath;
        internal static ConfigEntry<string> ConfigEventDir;

        private Harmony _harmony;

        private void Awake()
        {
            Log = Logger;

            ConfigEventDir = Config.Bind(
                "General",
                "EventDirectory",
                "/tmp/lofinotify",
                "Linux path where event files are written for the watcher daemon."
            );

            string linuxPath = ConfigEventDir.Value;
            string winePath = "Z:" + linuxPath.Replace('/', '\\');
            EventFilePath = Path.Combine(winePath, "events");

            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(EventFilePath));
            }
            catch (Exception e)
            {
                Log.LogWarning($"Could not create event dir via Wine path ({EventFilePath}): {e.Message}");
                EventFilePath = Path.Combine(linuxPath, "events");
                try { Directory.CreateDirectory(linuxPath); } catch { }
            }

            WriteEvent("PLUGIN_LOADED", "LofiNotify plugin initialized");

            _harmony = new Harmony(PluginGuid);
            ApplyPatches();

            Log.LogInfo($"LofiNotify v{PluginVersion} ready. Events -> {EventFilePath}");
        }

        private void ApplyPatches()
        {
            var svc = typeof(Bulbul.PomodoroService);

            // Prefix on StartPomodoro: fires when user clicks start
            PatchMethod(svc, "StartPomodoro",
                prefix: GetPatch(nameof(PomodoroPatches.StartPomodoroPrefix)));

            // Prefix on OnTimerEnd: capture current type BEFORE transition happens
            // This is the reliable hook — PlayPomodoroTimer gets inlined by Mono JIT
            // on subsequent calls, so we can't rely on its postfix.
            PatchMethod(svc, "OnTimerEnd",
                prefix: GetPatch(nameof(PomodoroPatches.OnTimerEndPrefix)));

            // Postfix on CompletePomodoroTimer: all loops done
            PatchMethod(svc, "CompletePomodoroTimer",
                postfix: GetPatch(nameof(PomodoroPatches.CompletePomodoroTimerPostfix)));

            // Prefix on ResetTimer: user stops early
            PatchMethod(svc, "ResetTimer",
                prefix: GetPatch(nameof(PomodoroPatches.ResetTimerPrefix)));
        }

        private MethodInfo GetPatch(string name)
        {
            return typeof(PomodoroPatches).GetMethod(name,
                BindingFlags.Static | BindingFlags.NonPublic);
        }

        private void PatchMethod(Type targetType, string methodName,
            MethodInfo prefix = null, MethodInfo postfix = null)
        {
            try
            {
                var original = AccessTools.Method(targetType, methodName);
                if (original == null)
                {
                    Log.LogError($"PATCH FAILED: Could not find {targetType.Name}.{methodName}");
                    return;
                }

                _harmony.Patch(original,
                    prefix: prefix != null ? new HarmonyMethod(prefix) : null,
                    postfix: postfix != null ? new HarmonyMethod(postfix) : null);
                Log.LogInfo($"Patched {targetType.Name}.{methodName}");
            }
            catch (Exception e)
            {
                Log.LogError($"PATCH FAILED {targetType.Name}.{methodName}: {e}");
            }
        }

        internal static void WriteEvent(string eventType, string detail = "")
        {
            try
            {
                string timestamp = DateTime.Now.ToString("yyyy-MM-ddTHH:mm:ss");
                string line = $"{timestamp}|{eventType}|{detail}";
                File.AppendAllText(EventFilePath, line + "\n");
                Log.LogInfo($"Event: {eventType} | {detail}");
            }
            catch (Exception e)
            {
                Log.LogError($"Failed to write event '{eventType}': {e}");
            }
        }
    }

    public static class PomodoroPatches
    {
        /// <summary>
        /// StartPomodoro prefix: user starts a new pomodoro session.
        /// Fires before the method body calls PlayPomodoroTimer(Work).
        /// </summary>
        internal static void StartPomodoroPrefix()
        {
            Plugin.WriteEvent("POMODORO_START", "Pomodoro started — focus time!");
        }

        /// <summary>
        /// OnTimerEnd prefix: timer reached zero.
        /// We use a PREFIX to read CurrentPomodoroType BEFORE the method transitions state.
        ///
        /// From the decompiled code, OnTimerEnd does:
        ///   - If at max loops → CompletePomodoroTimer (we hook that separately)
        ///   - If Work → transitions to Break (work ended)
        ///   - If Break → transitions to Work (break ended), increments loop
        /// </summary>
        internal static void OnTimerEndPrefix(Bulbul.PomodoroService __instance)
        {
            var type = __instance.CurrentPomodoroType;
            Plugin.Log.LogInfo($"OnTimerEnd prefix, current type: {type}");

            switch (type)
            {
                case Bulbul.PomodoroService.PomodoroType.Work:
                    Plugin.WriteEvent("WORK_END", "Work session done — take a break!");
                    break;
                case Bulbul.PomodoroService.PomodoroType.Break:
                    Plugin.WriteEvent("BREAK_END", "Break's over — back to work!");
                    break;
            }
        }

        /// <summary>
        /// CompletePomodoroTimer postfix: all loops finished.
        /// </summary>
        internal static void CompletePomodoroTimerPostfix()
        {
            Plugin.WriteEvent("POMODORO_COMPLETE", "All sessions done — great work!");
        }

        /// <summary>
        /// ResetTimer prefix: user stopped timer early.
        /// </summary>
        internal static void ResetTimerPrefix()
        {
            Plugin.WriteEvent("TIMER_RESET", "Timer stopped early");
        }
    }
}
