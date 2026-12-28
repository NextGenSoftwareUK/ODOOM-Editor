using System;
using System.IO;
using System.Linq;
using System.Windows.Forms;
using OGEditorSDK.MapFormat;
using OGEditorSDK.MapFormat.Adapters;

namespace CodeImp.DoomBuilder.UDBScript
{
    internal static class OGMapImport
    {
        // Many unrelated formats use .map. Ask the creator instead of guessing from the extension.
        private static readonly string[] Formats = { "quake", "quake2", "quake3", "doom3", "duke3d", "wolf3d", "udmf" };

        internal static void Show(IWin32Window owner)
        {
            using (var source = new OpenFileDialog {
                Title = "Choose the source game in the file type list",
                Filter = "Quake source|*.map|Quake II source|*.map|Quake III source|*.map|Doom 3 source|*.map|BUILD v7|*.map|Wolf3D first level|*.wl6;*.wl1;*.sod;*.wlf|UDMF text|*.udmf"
            })
            using (var output = new SaveFileDialog {
                Title = "Save an editable draft. Review geometry and rebuild nodes before playing.",
                Filter = "Doom WAD|*.wad", DefaultExt = "wad", OverwritePrompt = true
            })
            {
                if (source.ShowDialog(owner) != DialogResult.OK) return;
                output.FileName = Path.GetFileNameWithoutExtension(source.FileName) + "_draft.wad";
                if (output.ShowDialog(owner) != DialogResult.OK) return;
                try
                {
                    string report = ConvertDraft(source.FileName, Formats[source.FilterIndex-1], output.FileName);
                    MessageBox.Show(owner, report, "OGEditor import", MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
                catch (Exception ex)
                {
                    MessageBox.Show(owner, ex.Message, "Map import failed", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
            }
        }

        internal static string ConvertDraft(string source, string format, string output)
        {
            if (!string.Equals(Path.GetExtension(output), ".wad", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(Path.GetFullPath(source), Path.GetFullPath(output), StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Choose a separate .wad file for the draft.");
            string temp = output + "." + Guid.NewGuid().ToString("N") + ".wad";
            try
            {
                var result = new OGMapConverter().Convert(source, format, temp, "doom");
                string details = string.Join(Environment.NewLine, result.Diagnostics
                    .OrderByDescending(d => d.Severity).Take(5).Select(d => d.Message));
                if (!result.Success) throw new InvalidDataException("Conversion failed. " + details);
                var map = new DoomAdapter().Read(temp);
                int sectors = map.WorldGeometry.OfType<OGSector>().Count(s => s.Linedefs.Count >= 3);
                if (sectors == 0) throw new InvalidDataException("No editable sectors found. Check the source game and file format.");
                if (File.Exists(output)) File.Replace(temp, output, null);
                else File.Move(temp, output);
                return $"Open {Path.GetFileName(output)} in OGEditor and choose {map.MapName}.\n" +
                    $"{sectors} sectors, {map.PointEntities.Count} objects.\n" +
                    "Review heights, textures and player starts. Rebuild nodes before playing.\n" + details;
            }
            finally { if (File.Exists(temp)) File.Delete(temp); }
        }
    }
}
