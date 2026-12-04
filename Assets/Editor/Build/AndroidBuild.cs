using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace Editor.Build
{
    /// <summary>
    /// Builds an Android APK from the command line:
    /// Unity -batchmode -quit -projectPath . -buildTarget Android
    ///       -executeMethod Editor.Build.AndroidBuild.BuildApk [-apkPath Builds/Android/YARG.apk]
    /// </summary>
    public static class AndroidBuild
    {
        private const string DEFAULT_APK_PATH = "Builds/Android/YARG.apk";

        [MenuItem("File/Make Android Build", false, 223)]
        public static void BuildApkClicked() => Build(DEFAULT_APK_PATH, exitOnFinish: false);

        public static void BuildApk()
        {
            var args = Environment.GetCommandLineArgs();
            int index = Array.IndexOf(args, "-apkPath");
            string apkPath = index >= 0 && index + 1 < args.Length ? args[index + 1] : DEFAULT_APK_PATH;
            Build(apkPath, exitOnFinish: true);
        }

        private static void Build(string apkPath, bool exitOnFinish)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(apkPath))!);

            EditorUserBuildSettings.buildAppBundle = false;
            var options = new BuildPlayerOptions
            {
                scenes = EditorBuildSettings.scenes.Where(s => s.enabled).Select(s => s.path).ToArray(),
                locationPathName = apkPath,
                target = BuildTarget.Android,
                targetGroup = BuildTargetGroup.Android,
                options = BuildOptions.Development,
                extraScriptingDefines = new[] { "YARG_DEV_BUILD" },
            };

            var report = BuildPipeline.BuildPlayer(options);
            var summary = report.summary;
            Debug.Log($"[AndroidBuild] Result: {summary.result}, errors: {summary.totalErrors}, " +
                $"size: {summary.totalSize / (1024 * 1024)} MB, output: {summary.outputPath}");

            if (exitOnFinish)
            {
                EditorApplication.Exit(summary.result == BuildResult.Succeeded ? 0 : 1);
            }
        }
    }
}
