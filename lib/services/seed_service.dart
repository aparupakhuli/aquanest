import 'package:cloud_firestore/cloud_firestore.dart';

class SeedService {
  // [name, retail price in ₹]
  static const Map<String, List<List<Object>>> _data = {
    'Purifier': [
      ['AquaPure RO+UV 8L Wall Mount', 12999],
      ['AquaPure RO+UV+TDS 10L', 15499],
      ['PureFlow RO+UF 7L Compact', 10999],
      ['PureFlow Copper+ RO 9L', 17999],
      ['HydroClear UV 6L Gravity', 4999],
      ['HydroClear UF Gravity 12L', 3499],
      ['AquaPure Alkaline RO 8L', 18999],
      ['CrystalDrop Under-Sink RO 10L', 16499],
      ['CrystalDrop Smart RO Wi-Fi 9L', 21999],
      ['PureFlow Mineral RO 8L', 13499],
      ['AquaPure Commercial RO 25 LPH', 38999],
      ['AquaPure Commercial RO 50 LPH', 58999],
    ],
    'Dispenser': [
      ['CoolSpring Floor Hot & Cold', 11999],
      ['CoolSpring Top-Load Hot & Cold', 8999],
      ['CoolSpring Bottom-Load Hot/Normal/Cold', 15999],
      ['FreshTap Table-Top Dispenser', 5999],
      ['FreshTap Hot Only Dispenser', 4499],
      ['ChillMate Cooler 40L', 17999],
      ['ChillMate Cooler 80L', 24999],
      ['CoolSpring Compressor Cooling Dispenser', 13999],
    ],
    'Pump': [
      ['FlowMax 0.5HP Booster Pump', 6999],
      ['FlowMax 1HP Booster Pump', 9499],
      ['AquaLift RO Booster Pump 100GPD', 2499],
      ['AquaLift RO Booster Pump 75GPD', 2199],
      ['HydroPush Diaphragm Pump 24V', 1899],
      ['HydroPush Self-Priming Pump', 3299],
      ['FlowMax Pressure Pump Auto-Cut', 7499],
      ['AquaLift Commercial Pump 150GPD', 4999],
    ],
    'Filter': [
      ['Sediment Filter 10" Standard', 249],
      ['Sediment Filter 20" Jumbo', 549],
      ['Activated Carbon Block Filter 10"', 399],
      ['Carbon Block Filter 20"', 749],
      ['RO Membrane 75 GPD', 1499],
      ['RO Membrane 100 GPD', 1899],
      ['RO Membrane 150 GPD Commercial', 3299],
      ['UF Membrane Hollow Fibre', 1299],
      ['Post Carbon Inline Filter', 199],
      ['Mineral Cartridge TDS Controller', 449],
      ['Alkaline pH Booster Cartridge', 599],
      ['Copper Infusion Cartridge', 699],
    ],
    'Spare': [
      ['UV Lamp 11W', 599],
      ['UV Lamp 16W', 799],
      ['UV Chamber Assembly', 1299],
      ['SMPS Adaptor 24V 1.5A', 549],
      ['Solenoid Valve 24V', 349],
      ['Flow Restrictor 300ml', 149],
      ['Float Switch Sensor', 249],
      ['Faucet Tap Chrome', 299],
      ['Storage Tank 8L', 899],
      ['Pressure Gauge', 199],
      ['Tubing 1/4" 10m Roll', 249],
      ['Filter Housing Spanner Kit', 179],
    ],
  };

  /// Adds catalogue products that don't exist yet and returns how many were
  /// added. Existing products are left alone, so re-running never resets
  /// stock, prices or images.
  Future<int> seed() async {
    final col = FirebaseFirestore.instance.collection('products');
    final existing = {for (final d in (await col.get()).docs) d.id};
    final batch = FirebaseFirestore.instance.batch();
    var n = 0;
    _data.forEach((category, items) {
      for (final it in items) {
        final name = it[0] as String;
        final retail = it[1] as int;
        final id = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
        if (existing.contains(id)) continue;
        batch.set(col.doc(id), {
          'name': name,
          'category': category,
          'imageUrl': '', // filled after Cloudinary upload
          'description': '$name. Genuine quality, 1 year warranty.',
          'retailPrice': retail,
          'wholesalePrice': (retail * 0.8).round(), // 20% off for dealers
          'stock': 50,
        });
        n++;
      }
    });
    if (n > 0) await batch.commit();
    return n;
  }
}
