import 'package:flutter_test/flutter_test.dart';
import 'package:motowheel/screens/marketplace_screen.dart';
import 'package:motowheel/services/api_service.dart';

void main() {
  test('buildVehicleDetailData exposes seller and pincode details', () {
    final payload = {
      'vehicleUser': {
        'vehicleUserName': 'Ali Khan',
        'vehicleuserCompanyPhone': '9999999999',
        'vehicleuserEmail': 'ali@example.com',
        'vehicleuserAddress': 'Some Street, Malappuram',
        'pincodeList': {
          'pincode': '676106',
          'district': 'Malappuram',
          'area': 'Vellachal|Ponmundam|Athrisseri|Cheriyamundam',
          'shortArea': 'Vellachal,Malappuram',
        },
      },
    };

    final data = buildVehicleDetailData(payload);

    expect(data['sellerName'], 'Ali Khan');
    expect(data['sellerPhone'], '9999999999');
    expect(data['sellerEmail'], 'ali@example.com');
    expect(data['sellerAddress'], 'Some Street, Malappuram');
    expect(data['pincode'], '676106');
    expect(data['district'], 'Malappuram');
    expect(data['area'], 'Vellachal|Ponmundam|Athrisseri|Cheriyamundam');
    expect(data['shortArea'], 'Vellachal,Malappuram');
    expect(data['location'], 'Vellachal,Malappuram');
  });

  test('buildVehicleDetailData falls back to top-level location fields', () {
    final payload = {
      'vehicleUser': null,
      'vehicleUserCompanyAddress': 'Main Road, Kochi',
      'vehicleUserCompanyPincode': '682001',
      'district': 'Kochi',
      'area': 'Fort Kochi',
      'shortArea': 'Fort Kochi',
    };

    final data = buildVehicleDetailData(payload);

    expect(data['sellerAddress'], 'Main Road, Kochi');
    expect(data['pincode'], '682001');
    expect(data['district'], 'Kochi');
    expect(data['area'], 'Fort Kochi');
    expect(data['shortArea'], 'Fort Kochi');
    expect(data['location'], 'Fort Kochi');
  });

  test('recently listed vehicles stay visible even when owner metadata is missing', () {
    final raw = {
      'vehicleUserId': 0,
      'vehicleEntryDate': DateTime.now().toIso8601String(),
    };

    expect(ApiService.shouldIncludeVehicleInList(raw), isTrue);
  });
}
