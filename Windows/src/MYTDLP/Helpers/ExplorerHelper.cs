using System.Diagnostics;
using System.IO;
using Microsoft.Win32;

namespace MYTDLP.Helpers;

public static class ExplorerHelper
{
    public static string? ChooseFolder(string title, string? initialDirectory)
    {
        var dialog = new OpenFolderDialog
        {
            Title = title,
            Multiselect = false
        };

        if (!string.IsNullOrWhiteSpace(initialDirectory) && Directory.Exists(initialDirectory))
        {
            dialog.InitialDirectory = initialDirectory;
        }

        return dialog.ShowDialog() == true ? dialog.FolderName : null;
    }

    public static string? ChooseCookiesFile(string? initialPath)
    {
        var dialog = new OpenFileDialog
        {
            Title = "Select Netscape cookies.txt File",
            Filter = "Cookies files (*.txt)|*.txt|All files (*.*)|*.*",
            CheckFileExists = true,
            Multiselect = false
        };

        if (!string.IsNullOrWhiteSpace(initialPath))
        {
            var dir = Path.GetDirectoryName(initialPath);
            if (!string.IsNullOrEmpty(dir) && Directory.Exists(dir))
                dialog.InitialDirectory = dir;
        }

        return dialog.ShowDialog() == true ? dialog.FileName : null;
    }

    public static void OpenFolder(string folderPath)
    {
        try
        {
            Directory.CreateDirectory(folderPath);
            Process.Start(new ProcessStartInfo
            {
                FileName = folderPath,
                UseShellExecute = true
            });
        }
        catch
        {
            // Ignore shell launch error
        }
    }

    public static void RevealFileOrFolder(string? filePath, string fallbackFolder)
    {
        try
        {
            if (!string.IsNullOrWhiteSpace(filePath) && File.Exists(filePath))
            {
                Process.Start(new ProcessStartInfo
                {
                    FileName = "explorer.exe",
                    Arguments = $"/select,\"{filePath}\"",
                    UseShellExecute = true
                });
            }
            else
            {
                OpenFolder(fallbackFolder);
            }
        }
        catch
        {
            // Ignore shell launch error
        }
    }
}
