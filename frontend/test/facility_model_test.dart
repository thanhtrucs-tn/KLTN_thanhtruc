import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kltn_thanhtruc/features/map/utils/map_format.dart';
import 'package:kltn_thanhtruc/features/map/widgets/map_markers.dart';
import 'package:kltn_thanhtruc/core/models/facility_model.dart';

void main() {
  const facility = FacilityModel(
    id: 'way/1',
    name: 'Bệnh viện Bình Dân',
    type: 'hospital',
    hasEmergency: true,
    latitude: 10.774,
    longitude: 106.6925,
    distanceMeters: 1000,
    etaMinutes: 3,
  );

  test('FacilityModel đọc được JSON từ backend', () {
    final f = FacilityModel.fromJson({
      'id': 'node/2',
      'name': 'Trạm Y tế Phường Bến Thành',
      'type': 'clinic',
      'hasEmergency': false,
      'latitude': '10.7725',
      'longitude': '106.6980',
      'distanceMeters': 600,
      'etaMinutes': 2,
      'phone': '028 1234',
    });

    expect(f.name, 'Trạm Y tế Phường Bến Thành');
    expect(f.isHospital, isFalse);
    expect(f.hasEmergency, isFalse);
    expect(f.latitude, closeTo(10.7725, 0.00001));
    expect(f.distanceMeters, 600);
    expect(f.phone, '028 1234');
  });

  test('định dạng khoảng cách/ETA theo tiếng Việt', () {
    expect(MapFormat.facilityDistance(600), '600 m');
    expect(MapFormat.facilityDistance(1300), '1,3 km');
    expect(MapFormat.facilityEta(3), '~3 phút');
  });

  testWidgets('FacilityMarker hiển thị tên và khoảng cách', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: FacilityMarker(facility: facility),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Bệnh viện Bình Dân · 1,0 km'), findsOneWidget);
  });
}
