using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Drunken Goddess Reflux - Cheat Menu Installer")]
[assembly: AssemblyDescription("Bilingual (CN/EN) F1 Cheat Menu Installer for Drunken Goddess Reflux")]
[assembly: AssemblyProduct("PukeyCheatMenu Installer")]
[assembly: AssemblyVersion("1.1.0.0")]

namespace PukeyCheatMenuInstaller
{
    static class Program
    {
        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [STAThread]
        static int Main(string[] args)
        {
            if (args != null && args.Length >= 2 && args[0] == "--selftest")
            {
                return RunSelfTest(args[1]);
            }

            try { SetProcessDPIAware(); } catch { }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new InstallerForm());
            return 0;
        }

        private static int RunSelfTest(string testDir)
        {
            string logPath = Path.Combine(testDir, "selftest_result.txt");
            var sb = new StringBuilder();
            try
            {
                sb.AppendLine("Step 1: Fresh install (hideConsole=true)");
                string w64 = ModOps.Install(testDir, true, false);
                if (!File.Exists(Path.Combine(w64, "dwmapi.dll"))) throw new Exception("dwmapi.dll missing");
                if (!File.Exists(Path.Combine(w64, @"ue4ss\UE4SS.dll"))) throw new Exception("UE4SS.dll missing");
                if (!File.Exists(Path.Combine(w64, @"ue4ss\Mods\PukeyCheatMenu\Scripts\main.lua"))) throw new Exception("main.lua missing");
                string lua = File.ReadAllText(Path.Combine(w64, @"ue4ss\Mods\PukeyCheatMenu\Scripts\main.lua"), Encoding.UTF8);
                if (!lua.Contains("Drunken Goddess Menu [F1]")) throw new Exception("Bilingual main.lua missing");
                string ini1 = File.ReadAllText(Path.Combine(w64, @"ue4ss\UE4SS-settings.ini"), Encoding.UTF8);
                if (!ini1.Contains("ConsoleEnabled = 0")) throw new Exception("ConsoleEnabled != 0");

                sb.AppendLine("Step 2: Update install preserving other mod (hideConsole=false)");
                string mtPath = Path.Combine(w64, @"ue4ss\Mods\mods.txt");
                File.AppendAllText(mtPath, "\r\nCustomMod : 1\r\n", new UTF8Encoding(false));
                ModOps.Install(testDir, false, false);
                string mt2 = File.ReadAllText(mtPath, Encoding.UTF8);
                if (!mt2.Contains("CustomMod : 1") || !mt2.Contains("PukeyCheatMenu : 1")) throw new Exception("mods.txt merge failed");
                string ini2 = File.ReadAllText(Path.Combine(w64, @"ue4ss\UE4SS-settings.ini"), Encoding.UTF8);
                if (!ini2.Contains("ConsoleEnabled = 1")) throw new Exception("ConsoleEnabled != 1");

                sb.AppendLine("Step 3: Uninstall");
                bool removed = ModOps.Uninstall(testDir, false);
                if (!removed) throw new Exception("Uninstall returned false");
                if (File.Exists(Path.Combine(w64, "dwmapi.dll")) || Directory.Exists(Path.Combine(w64, "ue4ss")))
                    throw new Exception("Leftover files remain");

                sb.AppendLine("ALL PASSED");
                File.WriteAllText(logPath, sb.ToString(), new UTF8Encoding(false));
                return 0;
            }
            catch (Exception ex)
            {
                sb.AppendLine("FAILED: " + ex.ToString());
                File.WriteAllText(logPath, sb.ToString(), new UTF8Encoding(false));
                return 1;
            }
        }
    }

    static class ModOps
    {
        private const string ShippingExe = "PUKEY_GODDESS_SHOT_TRICK-Win64-Shipping.exe";

        public static string ResolveWin64Dir(string inputPath)
        {
            if (string.IsNullOrWhiteSpace(inputPath)) return null;
            string p = inputPath.Trim().Trim('"').TrimEnd('\\', '/');
            if (!Directory.Exists(p)) return null;

            string c1 = Path.Combine(p, @"PUKEY_GODDESS_SHOT_TRICK\Binaries\Win64");
            if (File.Exists(Path.Combine(c1, ShippingExe))) return c1;

            string c2 = Path.Combine(p, @"Binaries\Win64");
            if (File.Exists(Path.Combine(c2, ShippingExe))) return c2;

            if (File.Exists(Path.Combine(p, ShippingExe))) return p;

            return null;
        }

        public static string FindGameRoot()
        {
            var steamRoots = new List<string>();
            Action<RegistryKey, string, string> tryReg = delegate(RegistryKey root, string sub, string name)
            {
                try
                {
                    using (var k = root.OpenSubKey(sub))
                    {
                        if (k == null) return;
                        var v = k.GetValue(name) as string;
                        if (!string.IsNullOrWhiteSpace(v))
                        {
                            string norm = v.Replace('/', '\\').TrimEnd('\\');
                            if (!steamRoots.Contains(norm)) steamRoots.Add(norm);
                        }
                    }
                }
                catch { }
            };

            tryReg(Registry.CurrentUser, @"Software\Valve\Steam", "SteamPath");
            tryReg(Registry.LocalMachine, @"SOFTWARE\WOW6432Node\Valve\Steam", "InstallPath");
            tryReg(Registry.LocalMachine, @"SOFTWARE\Valve\Steam", "InstallPath");

            var libRoots = new List<string>();
            foreach (string sr in steamRoots)
            {
                if (!libRoots.Contains(sr)) libRoots.Add(sr);
                string vdf = Path.Combine(sr, @"steamapps\libraryfolders.vdf");
                if (File.Exists(vdf))
                {
                    try
                    {
                        string content = File.ReadAllText(vdf, Encoding.UTF8);
                        foreach (Match m in Regex.Matches(content, "\"path\"\\s+\"([^\"]+)\""))
                        {
                            string lp = m.Groups[1].Value.Replace("\\\\", "\\").TrimEnd('\\');
                            if (!libRoots.Contains(lp)) libRoots.Add(lp);
                        }
                    }
                    catch { }
                }
            }

            var candidates = new List<string>();
            foreach (string lib in libRoots)
            {
                candidates.Add(Path.Combine(lib, @"steamapps\common\PUKEY_GODDESS_SHOT_TRICK"));
            }

            string[] drives = { "C", "D", "E", "F", "G" };
            foreach (string d in drives)
            {
                candidates.Add(d + @":\SteamLibrary\steamapps\common\PUKEY_GODDESS_SHOT_TRICK");
                candidates.Add(d + @":\Steam\steamapps\common\PUKEY_GODDESS_SHOT_TRICK");
                candidates.Add(d + @":\Program Files (x86)\Steam\steamapps\common\PUKEY_GODDESS_SHOT_TRICK");
            }

            foreach (string c in candidates)
            {
                if (ResolveWin64Dir(c) != null) return c;
            }
            return "";
        }

        public static bool IsGameRunning()
        {
            foreach (var p in Process.GetProcesses())
            {
                try
                {
                    if (p.ProcessName.StartsWith("PUKEY_GODDESS_SHOT_TRICK", StringComparison.OrdinalIgnoreCase))
                        return true;
                }
                catch { }
            }
            return false;
        }

        public static string Install(string inputPath, bool hideConsole, bool isZh)
        {
            string win64 = ResolveWin64Dir(inputPath);
            if (win64 == null)
            {
                throw new Exception(isZh
                    ? "未在所选目录找到游戏主程序（" + ShippingExe + "），请重新选择游戏安装目录。"
                    : "Game executable (" + ShippingExe + ") not found in the selected folder. Please select the game root folder.");
            }

            string ue4ssDst = Path.Combine(win64, "ue4ss");
            string modsTxtDst = Path.Combine(ue4ssDst, @"Mods\mods.txt");
            string iniDst = Path.Combine(ue4ssDst, "UE4SS-settings.ini");

            bool hasExistingModsTxt = File.Exists(modsTxtDst);
            string existingModsTxt = hasExistingModsTxt ? File.ReadAllText(modsTxtDst, Encoding.UTF8) : null;
            bool hasExistingIni = File.Exists(iniDst);
            string existingIni = hasExistingIni ? File.ReadAllText(iniDst, Encoding.UTF8) : null;

            using (Stream resStream = Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))
            {
                if (resStream == null)
                    throw new Exception(isZh ? "安装包内置资源损坏（缺少 payload.zip）。" : "Corrupted installer (missing embedded payload.zip).");
                using (var archive = new ZipArchive(resStream, ZipArchiveMode.Read))
                {
                    foreach (var entry in archive.Entries)
                    {
                        string rel = entry.FullName.Replace('/', '\\').TrimStart('\\');
                        if (string.IsNullOrEmpty(rel)) continue;

                        string dstPath = Path.Combine(win64, rel);
                        if (entry.FullName.EndsWith("/") || entry.FullName.EndsWith("\\"))
                        {
                            Directory.CreateDirectory(dstPath);
                            continue;
                        }

                        string dir = Path.GetDirectoryName(dstPath);
                        if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);

                        using (var es = entry.Open())
                        using (var fs = new FileStream(dstPath, FileMode.Create, FileAccess.Write))
                        {
                            es.CopyTo(fs);
                        }
                    }
                }
            }

            if (hasExistingModsTxt && existingModsTxt != null)
            {
                string mt = existingModsTxt;
                if (Regex.IsMatch(mt, @"(?m)^PukeyCheatMenu\s*:"))
                {
                    mt = Regex.Replace(mt, @"(?m)^PukeyCheatMenu\s*:\s*\d+", "PukeyCheatMenu : 1");
                }
                else if (mt.Contains("; Built-in keybinds"))
                {
                    mt = mt.Replace("; Built-in keybinds", "PukeyCheatMenu : 1\r\n\r\n; Built-in keybinds");
                }
                else
                {
                    mt = "PukeyCheatMenu : 1\r\n" + mt;
                }
                File.WriteAllText(modsTxtDst, mt, new UTF8Encoding(false));
            }

            string iniText = (hasExistingIni && existingIni != null)
                ? existingIni
                : File.ReadAllText(iniDst, Encoding.UTF8);
            string val = hideConsole ? "0" : "1";
            iniText = Regex.Replace(iniText, @"(?m)^ConsoleEnabled\s*=\s*\d+", "ConsoleEnabled = " + val);
            iniText = Regex.Replace(iniText, @"(?m)^GuiConsoleEnabled\s*=\s*\d+", "GuiConsoleEnabled = " + val);
            iniText = Regex.Replace(iniText, @"(?m)^GuiConsoleVisible\s*=\s*\d+", "GuiConsoleVisible = 0");
            File.WriteAllText(iniDst, iniText, new UTF8Encoding(false));

            return win64;
        }

        public static bool Uninstall(string inputPath, bool isZh)
        {
            string win64 = ResolveWin64Dir(inputPath);
            if (win64 == null)
            {
                throw new Exception(isZh
                    ? "未在所选目录找到游戏主程序，请重新选择游戏安装目录。"
                    : "Game executable not found in the selected folder.");
            }

            bool removed = false;
            string dwm = Path.Combine(win64, "dwmapi.dll");
            string ue4ss = Path.Combine(win64, "ue4ss");
            if (File.Exists(dwm))
            {
                File.Delete(dwm);
                removed = true;
            }
            if (Directory.Exists(ue4ss))
            {
                Directory.Delete(ue4ss, true);
                removed = true;
            }
            return removed;
        }
    }

    class InstallerForm : Form
    {
        private bool isZh;
        private Label lblTitle;
        private Label lblSub;
        private Button btnLang;
        private GroupBox grpInfo;
        private Label lblInfo;
        private Label lblPath;
        private TextBox txtPath;
        private Button btnBrowse;
        private Label lblStatus;
        private CheckBox chkHideConsole;
        private Button btnInstall;
        private Button btnUninstall;

        public InstallerForm()
        {
            isZh = CultureInfo.CurrentUICulture.Name.StartsWith("zh", StringComparison.OrdinalIgnoreCase);

            ClientSize = new Size(560, 422);
            StartPosition = FormStartPosition.CenterScreen;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            BackColor = Color.FromArgb(245, 246, 249);
            Font = new Font("Microsoft YaHei UI", 9.5f);

            var header = new Panel
            {
                Location = new Point(0, 0),
                Size = new Size(560, 68),
                BackColor = Color.FromArgb(34, 24, 42)
            };
            Controls.Add(header);

            lblTitle = new Label
            {
                ForeColor = Color.FromArgb(255, 218, 110),
                Font = new Font("Microsoft YaHei UI", 12.5f, FontStyle.Bold),
                AutoSize = true,
                Location = new Point(20, 12)
            };
            header.Controls.Add(lblTitle);

            lblSub = new Label
            {
                ForeColor = Color.FromArgb(205, 200, 215),
                Font = new Font("Microsoft YaHei UI", 8.5f),
                AutoSize = true,
                Location = new Point(22, 42)
            };
            header.Controls.Add(lblSub);

            btnLang = new Button
            {
                Location = new Point(478, 18),
                Size = new Size(64, 30),
                BackColor = Color.FromArgb(62, 48, 78),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat,
                Font = new Font("Microsoft YaHei UI", 9f)
            };
            btnLang.FlatAppearance.BorderSize = 0;
            header.Controls.Add(btnLang);

            grpInfo = new GroupBox
            {
                Location = new Point(20, 82),
                Size = new Size(520, 148)
            };
            Controls.Add(grpInfo);

            lblInfo = new Label
            {
                Location = new Point(14, 22),
                Size = new Size(494, 118),
                ForeColor = Color.FromArgb(45, 48, 56)
            };
            grpInfo.Controls.Add(lblInfo);

            lblPath = new Label
            {
                AutoSize = true,
                Location = new Point(20, 242)
            };
            Controls.Add(lblPath);

            txtPath = new TextBox
            {
                Location = new Point(20, 266),
                Size = new Size(424, 26)
            };
            Controls.Add(txtPath);

            btnBrowse = new Button
            {
                Location = new Point(452, 264),
                Size = new Size(88, 28)
            };
            Controls.Add(btnBrowse);

            lblStatus = new Label
            {
                Location = new Point(20, 298),
                Size = new Size(520, 24),
                Font = new Font("Microsoft YaHei UI", 8.8f)
            };
            Controls.Add(lblStatus);

            chkHideConsole = new CheckBox
            {
                Checked = true,
                AutoSize = true,
                Location = new Point(20, 328)
            };
            Controls.Add(chkHideConsole);

            btnInstall = new Button
            {
                Location = new Point(20, 362),
                Size = new Size(252, 38),
                BackColor = Color.FromArgb(42, 118, 220),
                ForeColor = Color.White,
                FlatStyle = FlatStyle.Flat,
                Font = new Font("Microsoft YaHei UI", 10f, FontStyle.Bold)
            };
            btnInstall.FlatAppearance.BorderSize = 0;
            Controls.Add(btnInstall);

            btnUninstall = new Button
            {
                Location = new Point(288, 362),
                Size = new Size(252, 38),
                BackColor = Color.FromArgb(228, 230, 236),
                ForeColor = Color.FromArgb(50, 52, 60),
                FlatStyle = FlatStyle.Flat,
                Font = new Font("Microsoft YaHei UI", 9.5f)
            };
            btnUninstall.FlatAppearance.BorderSize = 0;
            Controls.Add(btnUninstall);

            txtPath.Text = ModOps.FindGameRoot();
            ApplyLanguage();

            btnLang.Click += delegate
            {
                isZh = !isZh;
                ApplyLanguage();
            };

            txtPath.TextChanged += delegate { UpdateStatus(); };

            btnBrowse.Click += delegate
            {
                using (var dlg = new FolderBrowserDialog())
                {
                    dlg.Description = isZh
                        ? "请选择《酒鬼女神的酒诡》游戏目录 (PUKEY_GODDESS_SHOT_TRICK)"
                        : "Select the PUKEY_GODDESS_SHOT_TRICK game folder";
                    if (Directory.Exists(txtPath.Text)) dlg.SelectedPath = txtPath.Text;
                    if (dlg.ShowDialog(this) == DialogResult.OK)
                    {
                        txtPath.Text = dlg.SelectedPath;
                        UpdateStatus();
                    }
                }
            };

            btnInstall.Click += delegate
            {
                if (ModOps.IsGameRunning())
                {
                    MessageBox.Show(this,
                        isZh ? "检测到游戏正在运行，请先退出游戏后再点击安装。" : "The game is currently running. Please close it first.",
                        isZh ? "请先关闭游戏" : "Close Game First",
                        MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                btnInstall.Enabled = false;
                btnUninstall.Enabled = false;
                try
                {
                    string w64 = ModOps.Install(txtPath.Text, chkHideConsole.Checked, isZh);
                    UpdateStatus();
                    MessageBox.Show(this,
                        isZh
                            ? "安装成功！\r\n\r\n启动游戏后，在对局内按 F1 即可打开/隐藏双语作弊菜单。\r\n\r\n安装位置：\r\n" + w64
                            : "Installed successfully!\r\n\r\nLaunch the game and press F1 during a match to toggle the cheat menu (auto CN/EN).\r\n\r\nInstalled to:\r\n" + w64,
                        isZh ? "安装完成" : "Success",
                        MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
                catch (Exception ex)
                {
                    MessageBox.Show(this,
                        (isZh ? "安装失败：\r\n" : "Installation failed:\r\n") + ex.Message,
                        isZh ? "错误" : "Error",
                        MessageBoxButtons.OK, MessageBoxIcon.Error);
                }
                finally
                {
                    btnInstall.Enabled = true;
                    btnUninstall.Enabled = true;
                }
            };

            btnUninstall.Click += delegate
            {
                if (ModOps.IsGameRunning())
                {
                    MessageBox.Show(this,
                        isZh ? "检测到游戏正在运行，请先退出游戏后再点击卸载。" : "The game is currently running. Please close it first.",
                        isZh ? "请先关闭游戏" : "Close Game First",
                        MessageBoxButtons.OK, MessageBoxIcon.Warning);
                    return;
                }
                if (MessageBox.Show(this,
                    isZh ? "确定要卸载作弊菜单及 UE4SS 框架并恢复原版游戏吗？" : "Remove the cheat menu and UE4SS framework to restore the vanilla game?",
                    isZh ? "确认卸载" : "Confirm Uninstall",
                    MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes)
                    return;

                btnInstall.Enabled = false;
                btnUninstall.Enabled = false;
                try
                {
                    bool removed = ModOps.Uninstall(txtPath.Text, isZh);
                    UpdateStatus();
                    if (removed)
                        MessageBox.Show(this,
                            isZh ? "卸载完成，游戏已恢复原版！" : "Uninstalled! The game has been restored to vanilla.",
                            isZh ? "卸载成功" : "Uninstalled",
                            MessageBoxButtons.OK, MessageBoxIcon.Information);
                    else
                        MessageBox.Show(this,
                            isZh ? "游戏目录中未检测到已安装的 Mod 文件，无需卸载。" : "No installed mod files were found in this folder.",
                            isZh ? "提示" : "Info",
                            MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
                catch (Exception ex)
                {
                    MessageBox.Show(this,
                        (isZh ? "卸载失败：\r\n" : "Uninstall failed:\r\n") + ex.Message,
                        isZh ? "错误" : "Error",
                        MessageBoxButtons.OK, MessageBoxIcon.Error);
                }
                finally
                {
                    btnInstall.Enabled = true;
                    btnUninstall.Enabled = true;
                }
            };
        }

        private void ApplyLanguage()
        {
            if (isZh)
            {
                Text = "《酒鬼女神的酒诡》作弊菜单 安装工具";
                lblTitle.Text = "《酒鬼女神的酒诡》F1 作弊菜单（中/英双语）";
                lblSub.Text = "适用游戏：《酒鬼女神的酒诡》/ Drunken Goddess Reflux (Steam / UE 5.8)";
                btnLang.Text = "EN";
                grpInfo.Text = "功能简介（游戏内按 F1 打开/隐藏，支持一键切换中英文）";
                lblInfo.Text =
                    "• 防呕吐锁：正常积攒醉意打牌，但醉意锁在上限不会呕吐失败\r\n" +
                    "• 透视酒杯：在桌上每杯酒上方实时显示真实度数（收起菜单也生效）\r\n" +
                    "• 对手加酒：+5 / +10 / +30 三个独立按钮，直接给梵增加醉意\r\n" +
                    "• 一键灌醉：普通灌醉（正常赢）与 超醉（触发超醉）两个独立按钮\r\n" +
                    "• 增加硬币：+100 / +500 / +1000 独立按钮（对局与酒吧探索均可用）\r\n" +
                    "• 自选卡牌：全部酒诡卡与特殊卡随时加入手牌";
                lblPath.Text = "游戏安装目录：";
                btnBrowse.Text = "浏览...";
                chkHideConsole.Text = "隐藏启动时的黑色控制台窗口（推荐）";
                btnInstall.Text = "一键安装 / 更新";
                btnUninstall.Text = "一键卸载（恢复原版）";
            }
            else
            {
                Text = "Drunken Goddess Reflux - Cheat Menu Installer";
                lblTitle.Text = "Drunken Goddess Reflux F1 Cheat Menu (EN / CN)";
                lblSub.Text = "For Drunken Goddess Reflux (Steam / UE 5.8)";
                btnLang.Text = "中文";
                grpInfo.Text = "Features (Press F1 in-game to toggle, EN/CN switchable)";
                lblInfo.Text =
                    "• Anti-Vomit Lock: Gain alcohol normally for cards, capped at max (never bust)\r\n" +
                    "• Glass X-Ray: Real-time alcohol degree overlay above every cup on the table\r\n" +
                    "• Add Opponent Alcohol: Independent +5 / +10 / +30 buttons for Fam\r\n" +
                    "• Instant Drunk: Separate Normal Win and Overkill buttons\r\n" +
                    "• Add Coins: +100 / +500 / +1000 buttons (works in match & bar search)\r\n" +
                    "• Card Spawner: Add any trick card or special card directly to your hand";
                lblPath.Text = "Game Installation Folder:";
                btnBrowse.Text = "Browse...";
                chkHideConsole.Text = "Hide the black UE4SS console window on launch (Recommended)";
                btnInstall.Text = "Install / Update";
                btnUninstall.Text = "Uninstall (Restore Vanilla)";
            }
            UpdateStatus();
        }

        private void UpdateStatus()
        {
            string w64 = ModOps.ResolveWin64Dir(txtPath.Text);
            if (w64 != null)
            {
                bool installed = File.Exists(Path.Combine(w64, @"ue4ss\Mods\PukeyCheatMenu\Scripts\main.lua"));
                if (installed)
                {
                    lblStatus.Text = isZh
                        ? "✓ 已识别游戏目录（当前状态：已安装作弊菜单，可点击更新或卸载）"
                        : "OK: Game folder found (Status: Cheat menu installed - ready to update or uninstall)";
                    lblStatus.ForeColor = Color.FromArgb(22, 130, 62);
                }
                else
                {
                    lblStatus.Text = isZh
                        ? "✓ 已识别游戏目录（当前状态：未安装）"
                        : "OK: Game folder found (Status: Not installed)";
                    lblStatus.ForeColor = Color.FromArgb(22, 110, 180);
                }
            }
            else
            {
                lblStatus.Text = isZh
                    ? "× 未识别到游戏目录，请点击 [浏览...] 选择 PUKEY_GODDESS_SHOT_TRICK 文件夹"
                    : "Not found: Click [Browse...] and select your PUKEY_GODDESS_SHOT_TRICK folder";
                lblStatus.ForeColor = Color.FromArgb(196, 48, 48);
            }
        }
    }
}
