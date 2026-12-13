using UnityEngine;

namespace GarisKomando
{
    /// <summary>
    /// K413: the shuttle's damage smoke step after the ship is drawn this frame. LateUpdate at order 205: after OzPlayableShuttle's pose
    /// (Update 200) and its effects and kickflip turn (LateUpdate 200), so every point GarisKomandoDamageStates reads is on the drawn hull at its
    /// height (View/FxV3/GarisKomandoDamageStates.ShipLate.cs). Added by GarisKomandoDamageStates, on its own object, the first time a shuttle waits.
    /// </summary>
    [DefaultExecutionOrder(205)]
    public sealed class OzShipSmokeLate : MonoBehaviour
    {
        void LateUpdate()
        {
            var d = GarisKomandoDamageStates.I;
            if (d) d.ShipLate();
        }
    }
}
