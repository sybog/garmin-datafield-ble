import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Able {
    const SVC_UUID = "8E7A0001-B3F4-4C2A-9D1E-0F5A6B7C8D90";
    const CHR_UUID = "8E7A0002-B3F4-4C2A-9D1E-0F5A6B7C8D90";

    typedef Profile as {
        :uuid as BluetoothLowEnergy.Uuid,
        :characteristics as Array<{
            :uuid as BluetoothLowEnergy.Uuid,
            :descriptors as Array<BluetoothLowEnergy.Uuid>,
        }>,
    };

    function profile() as Profile {
        return {
            :uuid => BluetoothLowEnergy.stringToUuid(SVC_UUID),
            :characteristics => [
                {
                    :uuid => BluetoothLowEnergy.stringToUuid(CHR_UUID),
                },
            ],
        };
    }

    class Delegate extends BluetoothLowEnergy.BleDelegate {
        (:initialized)
        private var _set as Set;

        function initialize(set as Set) {
            BluetoothLowEnergy.BleDelegate.initialize();
            _set = set;
        }
    }
}
