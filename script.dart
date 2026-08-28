import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final res = await http.get(
    Uri.parse('http://173.208.241.177/api/VehicleUsers'),
    headers: {'Content-Type': 'application/json'},
  );
  final data = jsonDecode(res.body) as List;
  
  // Show users that have district or area or address
  print('=== Users with location data ===');
  for (final u in data) {
    final district = u['district']?.toString() ?? '';
    final area = u['area']?.toString() ?? '';
    final address = u['vehicleUserCompanyAddress']?.toString() ?? '';
    final pincode = u['vehicleUserCompanyPincode']?.toString() ?? '';
    if (district.isNotEmpty || area.isNotEmpty || (address != null && address.isNotEmpty)) {
      print('id=${u['vehicleUserId']} name=${u['vehicleUserName']} district=$district area=$area address=$address pincode=$pincode');
    }
  }
}
