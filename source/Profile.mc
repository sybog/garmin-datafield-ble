import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Able {
    const SVC = BluetoothLowEnergy.stringToUuid("8E7A0001-B3F4-4C2A-9D1E-0F5A6B7C8D90");
    const CHR = BluetoothLowEnergy.stringToUuid("8E7A0002-B3F4-4C2A-9D1E-0F5A6B7C8D90");

    typedef Profile as
        {
            :uuid as Uuid,
            :characteristics as
                Array<
                    {
                        :uuid as Uuid,
                        :descriptors as Array<Uuid>,
                    }
                >,
        };

    function profile() as Profile {
        return {
            :uuid => SVC,
            :characteristics => [
                {
                    :uuid => CHR,
                    :descriptors => [BluetoothLowEnergy.cccdUuid()],
                },
            ],
        };
    }

    function findByServiceUUID(iter as BluetoothLowEnergy.Iterator) as ScanResult? {
        for (var i = iter.next(); i != null; i = iter.next()) {
            var sr = i as ScanResult;
            var us = sr.getServiceUuids();

            for (var u = us.next(); u != null; u = us.next()) {
                if (u.equals(SVC)) {
                    return sr;
                }
            }
        }
        return null;
    }
}
