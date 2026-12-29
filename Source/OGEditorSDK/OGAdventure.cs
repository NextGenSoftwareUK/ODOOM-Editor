using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.Serialization.Json;
using System.Text;
using System.Text.RegularExpressions;

namespace OGEditorSDK
{
    // Native editors retain geometry, coordinate conventions, undo and save ownership.
    public interface IOGEditorHost
    {
        string Game { get; }
        string Level { get; }
        bool Supports(string kind);
        bool CanPlace(int catalogType);
        void Apply(OGPlacement[] validatedBatch);
    }

    public sealed class OGPlacement
    {
        public Guid Id;
        public string Kind, Game, Level;
        public double X, Y, Z;
        public Guid Destination, Quest, Objective;
        public int CatalogType, TriggerValue = -1; // Zero is a real script number.
        public string TriggerType;
    }

    public sealed class OGAdventure
    {
        public int Version;
        public OGPlacement[] Markers;

        public static OGAdventure Read(Stream stream)
        {
            var adventure = (OGAdventure)new DataContractJsonSerializer(typeof(OGAdventure)).ReadObject(stream);
            if (adventure == null) throw new InvalidDataException("Missing adventure.");
            adventure.Validate();
            return adventure;
        }

        public void Write(Stream stream)
        {
            Validate();
            new DataContractJsonSerializer(typeof(OGAdventure)).WriteObject(stream, this);
        }

        static bool Safe(string value) => Regex.IsMatch(value ?? "", @"\A[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)*\z");
        void Validate()
        {
            if (Version != 1 || Markers == null) throw new InvalidDataException("Expected version 1 and Markers.");
            var ids = new Dictionary<Guid, OGPlacement>();
            var bindings = new HashSet<(Guid, Guid)>();
            foreach (var m in Markers)
            {
                if (m == null || m.Id == Guid.Empty || ids.ContainsKey(m.Id) ||
                    !Safe(m.Game) || m.Game.Contains("/") || m.Game.Length > 48 ||
                    !Safe(m.Level) || m.Level.Length > 32 || m.Level.Contains("-") ||
                    new[]{m.X,m.Y,m.Z}.Any(v => double.IsNaN(v) || Math.Abs(v) > float.MaxValue))
                    throw new InvalidDataException("Check marker ID, game, level and position.");
                ids.Add(m.Id, m);
            }
            foreach (var m in Markers)
            {
                switch (m.Kind)
                {
                    case "Arrival": continue;
                    case "Portal":
                        if (ids.TryGetValue(m.Destination, out var target) && target.Kind == "Arrival") continue;
                        break;
                    case "Item":
                        if (OGAssetCatalog.ByThingType(m.CatalogType) != null && m.CatalogType != OGameId.PORTAL_THING_TYPE) continue;
                        break;
                    case "Objective":
                        if (!bindings.Add((m.Quest, m.Objective)))
                            throw new InvalidDataException("Each quest objective can have only one active map binding.");
                        if (m.Quest != Guid.Empty && m.Objective != Guid.Empty &&
                            new[]{"SectorTag","ThingTag","LineDefTag","ScriptNumber"}.Contains(m.TriggerType) &&
                            m.TriggerValue >= (m.TriggerType == "ScriptNumber" ? 0 : 1) && m.TriggerValue <= 65535) continue;
                        break;
                }
                throw new InvalidDataException("Invalid placement " + m.Id);
            }
        }

        public void ApplyTo(IOGEditorHost host)
        {
            Validate();
            var local = Markers.Where(m => m.Game == host.Game && m.Level == host.Level).ToArray();
            foreach (var m in local)
                if (!host.Supports(m.Kind) || (m.Kind == "Item" && !host.CanPlace(m.CatalogType)))
                    throw new NotSupportedException("Unsupported placement " + m.Id);
            host.Apply(local);
        }

        public OGSidecarData ResolvePortals(string game, string level)
        {
            Validate();
            var data = new OGSidecarData();
            var ids = Markers.ToDictionary(m => m.Id);
            foreach (var m in Markers.Where(p => p.Game == game && p.Level == level && p.Kind == "Portal"))
            {
                var dest = ids[m.Destination];
                if (data.Portals.Any(p => Math.Pow(p.X - m.X, 2) + Math.Pow(p.Y - m.Y, 2) <= 80 * 80))
                    throw new InvalidDataException("Separate portal centres by more than 80 horizontal units.");
                data.Portals.Add(new PortalEntry { ThingId = data.Portals.Count + 1, X = m.X, Y = m.Y,
                    DestinationGame = dest.Game, DestinationMap = dest.Level,
                    DestinationX = dest.X, DestinationY = dest.Y, DestinationZ = dest.Z });
            }
            return data;
        }
    }

    // Produce a separate source draft from an unchanged Quake .map. No brush conversion.
    public sealed class QuakeSourceHost : IOGEditorHost
    {
        public string Game { get; }
        public string Level { get; }
        readonly string source, output;
        public QuakeSourceHost(string game, string level, string sourcePath, string outputPath)
        {
            if (game != "OQUAKE" && game != "OQUAKE2" && game != "OQUAKE3")
                throw new NotSupportedException(game);
            if (!new[]{sourcePath,outputPath}.All(p => string.Equals(Path.GetExtension(p), ".map", StringComparison.OrdinalIgnoreCase)))
                throw new InvalidDataException("Expected .map source and output.");
            Game = game; Level = level; source = sourcePath; output = outputPath;
        }
        public bool Supports(string kind) => kind == "Item" || kind == "Arrival" || kind == "Portal" || (Game == "OQUAKE" && kind == "Objective");
        // Substitute only known equivalents. Keep the original catalog ID on the marker.
        int NativeType(int type)
        {
            switch (type)
            {
                case 2008: case 5209: case 6022: case 7023: case 10022:
                    return Game == "OQUAKE" ? 5209 : Game == "OQUAKE2" ? 6022 : 7023;
                default: return type;
            }
        }

        public bool CanPlace(int type)
        {
            var asset = OGAssetCatalog.ByThingType(NativeType(type));
            return asset?.GameId == Game && Regex.IsMatch(asset.NativeClassname ?? "", @"\A(item|weapon|ammo)_[a-zA-Z0-9_]+\z");
        }
        public void Apply(OGPlacement[] batch)
        {
            var additions = new StringBuilder();
            foreach (var m in batch)
            {
                if (m.Game != Game || m.Level != Level || !Supports(m.Kind) || (m.Kind == "Item" && !CanPlace(m.CatalogType)))
                    throw new NotSupportedException();
                if (m.Kind == "Objective" && m.TriggerType != "ThingTag")
                    throw new NotSupportedException("OQUAKE objective markers require ThingTag.");
                var name = m.Kind == "Item" ? OGAssetCatalog.ByThingType(NativeType(m.CatalogType)).NativeClassname : "info_null";
                additions.AppendFormat(CultureInfo.InvariantCulture,
                    "\n{{\n\"classname\" \"{0}\"\n\"origin\" \"{1:R} {2:R} {3:R}\"\n\"og_id\" \"{4:D}\"\n\"og_kind\" \"{5}\"\n\"og_catalog\" \"{6}\"\n}}\n",
                    name, m.X, m.Y, m.Z, m.Id, m.Kind, m.CatalogType);
            }
            using var input = File.OpenRead(source);
            using var draft = new FileStream(output, FileMode.CreateNew, FileAccess.Write);
            input.CopyTo(draft);
            var bytes = Encoding.ASCII.GetBytes(additions.ToString());
            draft.Write(bytes, 0, bytes.Length);
        }
    }
}
