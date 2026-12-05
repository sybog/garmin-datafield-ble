import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Able {
    const SVC = BluetoothLowEnergy.stringToUuid("8E7A0001-B3F4-4C2A-9D1E-0F5A6B7C8D90");
    const CHR = BluetoothLowEnergy.stringToUuid("8E7A0002-B3F4-4C2A-9D1E-0F5A6B7C8D90");

    typedef Profile as
        {
            :uuid as BluetoothLowEnergy.Uuid,
            :characteristics as
                Array<
                    {
                        :uuid as BluetoothLowEnergy.Uuid,
                        :descriptors as Array<BluetoothLowEnergy.Uuid>,
                    }
                >,
        };

    function profile() as Profile {
        return {
            :uuid => SVC,
            :characteristics => [
                {
                    :uuid => CHR,
                },
            ],
        };
    }

    function findByServiceUUID(
        iter as BluetoothLowEnergy.Iterator
    ) as BluetoothLowEnergy.ScanResult? {
        var item = iter.next();
        while (item != null) {
            var sr = item as BluetoothLowEnergy.ScanResult;
            var uuids = sr.getServiceUuids();

            var u = uuids.next();
            while (u != null) {
                if (u.equals(SVC)) {
                    return sr;
                }
                u = uuids.next();
            }
            item = iter.next();
        }
        return null;
    }
}
