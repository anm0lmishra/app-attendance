import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:attendance_management/main.dart';

// Startup loading does real platform I/O (the documents folder lookup), which
// only completes outside the test's fake clock. Let it finish, then settle.
Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp());
  for (var i = 0;
      i < 40 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  group('SubjectAttendance JSON', () {
    test('round-trips every field', () {
      final original = SubjectAttendance(
        subjectName: 'Maths',
        status: AttendanceStatus.present,
        photoPath: '2026-12-18_Maths_1.jpg',
        location: LocationData(
          latitude: 28.6139,
          longitude: 77.2090,
          address: 'Connaught Place, New Delhi, Delhi',
          timestamp: DateTime(2026, 12, 18, 10, 42, 5),
        ),
        photoSource: ProofSource.camera,
        photoAddedAt: DateTime(2026, 12, 18, 10, 42, 7),
      );

      final decoded = SubjectAttendance.fromJson(
        jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
      );

      expect(decoded.subjectName, 'Maths');
      expect(decoded.status, AttendanceStatus.present);
      expect(decoded.photoPath, '2026-12-18_Maths_1.jpg');
      expect(decoded.location!.latitude, 28.6139);
      expect(decoded.location!.longitude, 77.2090);
      expect(decoded.location!.address, 'Connaught Place, New Delhi, Delhi');
      expect(decoded.location!.timestamp, DateTime(2026, 12, 18, 10, 42, 5));
      expect(decoded.photoSource, ProofSource.camera);
      expect(decoded.photoAddedAt, DateTime(2026, 12, 18, 10, 42, 7));
    });

    test('tolerates missing optional fields and unknown values', () {
      final decoded = SubjectAttendance.fromJson({
        'subject': 'Physics',
        'status': 'somethingNew',
        'photoSource': 'drone',
      });

      expect(decoded.subjectName, 'Physics');
      expect(decoded.status, AttendanceStatus.none);
      expect(decoded.photoPath, isNull);
      expect(decoded.location, isNull);
      expect(decoded.photoSource, isNull);
      expect(decoded.photoAddedAt, isNull);
    });
  });

  group('describeProofSource', () {
    test('gallery photos say GPS was recorded at attach time', () {
      final text = describeProofSource(
        SubjectAttendance(subjectName: 'X', photoSource: ProofSource.gallery),
      );
      expect(text, contains('gallery'));
      expect(text, contains('not where the photo was taken'));
    });

    test('camera photos say GPS was recorded at capture time', () {
      final text = describeProofSource(
        SubjectAttendance(subjectName: 'X', photoSource: ProofSource.camera),
      );
      expect(text, contains('capture time'));
    });
  });

  group('App', () {
    testWidgets('starts with default subjects', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await pumpApp(tester);

      expect(find.text('Haaziri'), findsOneWidget);
      expect(find.text('Subject 1'), findsOneWidget);
    });

    testWidgets('restores saved subjects and attendance after restart', (tester) async {
      final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
      SharedPreferences.setMockInitialValues({
        'subjectNames': ['Maths', 'Physics'],
        'attendanceData': jsonEncode({
          todayKey: [
            SubjectAttendance(subjectName: 'Maths', status: AttendanceStatus.present).toJson(),
            SubjectAttendance(subjectName: 'Physics', status: AttendanceStatus.absent).toJson(),
          ],
        }),
      });

      await pumpApp(tester);

      expect(find.text('Maths'), findsOneWidget);
      expect(find.text('Physics'), findsOneWidget);
      // Summary counts come from the restored records: 1 present, 1 absent, 0 pending.
      final summaryCounts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .whereType<String>()
          .toList();
      expect(summaryCounts.where((t) => t == '1').length, 2);
    });
  });
}
