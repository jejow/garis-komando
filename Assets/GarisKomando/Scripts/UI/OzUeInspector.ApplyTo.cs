using GarisKomando.Sim;
using UnityEngine;

namespace GarisKomando
{
    internal sealed partial class OzUeInspector
    {
        RectTransform applyBar;
        UeSeg individuals, teams;
        readonly UeStatTarget[] targets = new UeStatTarget[5];
        UeStatTarget target = UeStatTarget.All;
        int boundRevision = -1;
        float BarH => TargetBarHeight(L.compact);
        internal static float TargetBarHeight(bool compact) => compact ? 50f : 58f;

        void BuildTargets()
        {
            float w = L.w - 20f, h = L.compact ? 21f : 25f;
            applyBar = OzUeGfx.Node(root, "ApplyTo", 10f, 0, w, BarH);
            OzUeGfx.Text(applyBar, "Label", "APPLY TO", 11.5f, OzUi.Muted, 0.04f, 2f, 3f + h * 0.5f, OzH.L, 67f);
            float single = (w - 72f) * 0.46f;
            individuals = UeSeg.Make(applyBar, "Units", 72f, 3f, h, new[] { "This Unit Only", "Selected Units" },
                new[] { single, w - 72f - single }, 12f, 0f, UeBoxShell.PFix);
            teams = UeSeg.Make(applyBar, "Teams", 0f, h + 5f, h, new[] { "Red Team", "Blue Team", "All Teams" },
                new[] { w / 3f, w / 3f, w / 3f }, 12f, 0f, UeBoxShell.PFix);
            targets[4] = UeStatTarget.All;
            for (int i = 0; i < targets.Length; i++)
            {
                int index = i;
                var hot = i < 2 ? individuals.Hots[i] : teams.Hots[i - 2];
                hot.OnClick = _ => ChooseTarget(targets[index]);
                OzUeSideTip.Add(hot.Rt, () => ScopeHint(targets[index]), OzUeSideTip.Place.Side, UeBoxShell.PFix, shell.Box);
            }
        }

        string ScopeHint(UeStatTarget t)
        {
            if (t == null || id == null) return "";
            if (t.scope == UeApplyTo.ThisUnitOnly)
                return t.Available ? "Only the clicked unit changes.|SAVE with the field to keep this change." : "Click one unit on the field first.";
            if (t.scope == UeApplyTo.SelectedUnits)
                return "Shift-click or drag a box to select units.|Includes selected squad members. Only shared editable stats can change.|SAVE with the field to keep these changes.";
            return t.Label + "  /  " + OzUeSets.UnitName(id) +
                "|Applies to existing and future units of this type. Replaces more specific edits for that stat.|SAVE, then pick Custom to use team stats in levels.";
        }

        void BindTargets()
        {
            boundRevision = OzUePick.StatsRevision;
            var body = OzUePick.ClickedMember;
            var unit = OzUePick.Inspected;
            if (OzUeSets.LiveUnit(body) && body.Leader == unit) unit = body;
            bool live = OzUeSets.LiveUnit(unit);
            targets[0] = live ? new UeStatTarget(UeApplyTo.ThisUnitOnly, unit) : new UeStatTarget(UeApplyTo.ThisUnitOnly);
            targets[1] = live ? UeStatTarget.Selected(OzUePick.Picked) : new UeStatTarget(UeApplyTo.SelectedUnits);
            targets[2] = new UeStatTarget(UeApplyTo.RedTeam);
            targets[3] = new UeStatTarget(UeApplyTo.BlueTeam);
            // A dying pick may remain visible for one frame. Never fall back to a global edit.
            var initial = UeStatTarget.DefaultFor(OzUePick.Kind == UeInspect.Type, OzUePick.Picked.Count);
            target = targets[(int)initial];
            individuals.Labels[1].Set(targets[1].Label);
            for (int i = 0; i < 2; i++)
            {
                var button = individuals.Hots[i];
                button.Interactable = targets[i].Available;
                button.Refresh();
            }
            BindGrid();
        }

        void ChooseTarget(UeStatTarget next)
        {
            if (next == null || !next.Available || next == target || boundRevision != OzUePick.StatsRevision) return;
            OzUeNumberBox.Blur(true);
            target = next;
            BindGrid();
            RefreshGrid();
            TickLive();
        }

        void BindGrid()
        {
            int index = (int)target.scope;
            var hi = OzUeSets.Light(UeSet.Custom);
            var lo = OzUeSets.Colour(UeSet.Custom);
            individuals.Paint(index < 2 ? index : -1, hi, lo, OzUeGfx.DarkInk,
                i => individuals.Hots[i].Interactable ? (Color)OzUi.Ink2 : OzUi.Dim);
            teams.Paint(index < 2 ? -1 : index - 2, hi, lo, OzUeGfx.DarkInk, i => i == 0 ? OzUeUi.TeamText(targets[2].side)
                : i == 1 ? OzUeUi.TeamText(targets[3].side) : (Color)OzUi.Ink2);
            foreach (var g in gridRows) g.box.Bind(id, g.st, target);
        }

        string TargetTip(UeStat st)
        {
            if (!OzUeSets.Editable(id, st)) return OzUeSets.ValueTip(id, st, UeSet.Custom);
            if (target.scope == UeApplyTo.AllTeams) return OzUeSets.InputTip(id, st);
            if (target.Individual && !OzUeSets.IndividualStat(st)) return "Production settings apply to future units. Choose a team or All Teams.";
            if (!target.CanEdit(id, st)) return "Only stats shared by every selected unit can be edited.";
            if (OzUeSets.NeedsCustom) return "Pick Custom above first. Changing the active set affects the whole field.";
            return target.Label + "  /  " + OzUeSets.StatLong(st)
                + "|Enter applies, Esc cancels. Use arrows or wheel to step.|Right-click to inherit "
                + (target.Individual ? "the unit's team settings." : "All Teams.");
        }

        void SetNote()
        {
            string name = OzUePlayground.FullName(id);
            string t;
            int lines = 2;
            if (target.scope == UeApplyTo.AllTeams)
                t = OzUePlan.NoteFor(name, L.w - 20f, L.compact, (s, size, k) => note.WidthAt(s), out lines);
            else if (!target.Available)
                t = "Pick a live unit to edit its stats.";
            else if (OzUeSets.NeedsCustom)
                t = "Pick Custom above to edit. Switching sets changes the whole field.";
            else if (target.scope == UeApplyTo.ThisUnitOnly)
                t = "Unit #" + target.units[0].Id + " only. Shift-click to select more. Save with the field to keep these stats.";
            else if (target.scope == UeApplyTo.SelectedUnits)
                t = target.Label + ". Edit shared stats only. Save with the field to keep these changes.";
            else t = target.Label + " / " + name + ". Includes future units. Save and pick Custom to use in levels.";
            note.Set(t);
            NoteLines = lines; LastNote = t;
        }

        void CopyFrom(UeSet source, bool reset = false)
        {
            if (id == null || boundRevision != OzUePick.StatsRevision) return;
            OzUeNumberBox.Blur(false);
            if (!OzUeSets.CopyTarget(target, id, source, reset))
            {
                OzUeToast.Show(OzUeSets.NeedsCustom ? "PICK CUSTOM ABOVE FIRST" : "NO SHARED EDITABLE STATS");
                return;
            }
            string what = reset ? "CUSTOM BACK TO " + OzUeSets.Name(source) : "CUSTOM = " + OzUeSets.Name(source) + " VALUES";
            if (reset && target.scope != UeApplyTo.AllTeams) what = "RESET";
            OzUeToast.Show(target.scope == UeApplyTo.AllTeams ? OzUeSets.UnitToast(id, what)
                : (target.Label + "  ·  " + what).ToUpperInvariant());
        }
    }
}
