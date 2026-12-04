import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dental_progress/features/auth/data/auth_repository.dart';
import 'package:dental_progress/features/auth/domain/dentist_model.dart';
import 'package:dental_progress/features/patients/domain/patient_model.dart';
import 'package:dental_progress/features/photos/data/evaluation_pdf_service.dart';
import 'package:dental_progress/features/photos/domain/photo_model.dart';
import 'package:dental_progress/features/photos/presentation/add_photo_screen.dart';
import 'package:dental_progress/features/photos/presentation/photo_comparison_screen.dart';
import 'package:dental_progress/features/photos/presentation/photo_evaluation_screen.dart';
import 'package:dental_progress/features/photos/presentation/widgets/dental_frame_overlay.dart';

class _MockAuthRepository implements AuthRepository {
  @override
  Future<DentistModel> getMe() async => DentistModel(
        id: 'd1',
        name: 'Dr. Sarah Wijaya',
        email: 'sarah@dental.com',
      );

  @override
  Future<String?> getToken() async => 'valid_token';

  @override
  Future<({DentistModel dentist, String token})> login(
    String email,
    String password,
  ) async {
    return (
      dentist: DentistModel(id: 'd1', name: 'Dr. Sarah Wijaya', email: email),
      token: 'valid_token',
    );
  }

  @override
  Future<({DentistModel dentist, String token})> register(
    String name,
    String email,
    String password,
  ) async {
    return (
      dentist: DentistModel(id: 'd1', name: name, email: email),
      token: 'valid_token',
    );
  }

  @override
  Future<void> saveToken(String token) async {}

  @override
  Future<void> logout() async {}
}

void main() {
  final samplePatient = PatientModel(
    id: 'p1',
    patientId: 'DP-2026-0001',
    name: 'Budi Santoso',
    dateOfBirth: DateTime(1998, 5, 10),
    gender: 'Male',
    phone: '08123456789',
  );

  final samplePhotos = [
    PhotoModel(
      id: 'ph1',
      patientId: 'p1',
      cloudinaryPublicId: 'c1',
      imageUrl: '',
      category: 'Upper Occlusal',
      documentationDate: DateTime(2026, 1, 10),
      notes: 'Baseline kondisi rahang atas',
    ),
    PhotoModel(
      id: 'ph2',
      patientId: 'p1',
      cloudinaryPublicId: 'c2',
      imageUrl: '',
      category: 'Lower Occlusal',
      documentationDate: DateTime(2026, 3, 15),
      notes: 'Progres bulan ke-3 rahang bawah',
    ),
    PhotoModel(
      id: 'ph3',
      patientId: 'p1',
      cloudinaryPublicId: 'c3',
      imageUrl: '',
      category: 'PasFoto',
      documentationDate: DateTime(2026, 5, 20),
      notes: 'PasFoto kontrol',
    ),
  ];

  testWidgets('AddPhotoScreen includes PasFoto category and occlusal frame hint',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: AddPhotoScreen(
            patientId: samplePatient.id,
            patient: samplePatient,
          ),
        ),
      ),
    );

    expect(find.text('PasFoto'), findsOneWidget);
    expect(find.text('Upper Occlusal'), findsOneWidget);
    expect(find.text('Lower Occlusal'), findsOneWidget);

    await tester.ensureVisible(find.text('Upper Occlusal'));
    await tester.tap(find.text('Upper Occlusal'));
    await tester.pump();

    expect(
      find.text('Frame lengkung gigi Upper Occlusal aktif di kamera'),
      findsOneWidget,
    );
  });

  testWidgets('DentalFrameOverlay shows upper & lower occlusal labels',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 480,
            child: DentalFrameOverlay(category: 'Upper Occlusal'),
          ),
        ),
      ),
    );
    expect(find.text('FRAME OCCLUSAL ATAS (RAHANG ATAS)'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 480,
            child: DentalFrameOverlay(category: 'Lower Occlusal'),
          ),
        ),
      ),
    );
    expect(find.text('FRAME OCCLUSAL BAWAH (RAHANG BAWAH)'), findsOneWidget);
  });

  testWidgets(
      'PhotoComparisonScreen renders top-bottom layout and dentist watermark',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_MockAuthRepository()),
        ],
        child: MaterialApp(
          home: PhotoComparisonScreen(
            patient: samplePatient,
            photos: samplePhotos,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('BEFORE / ATAS (Baseline)'), findsOneWidget);
    expect(find.text('AFTER / BAWAH (Progress)'), findsOneWidget);
    expect(find.text('NOTES ATAS (BEFORE):'), findsOneWidget);
    expect(find.text('NOTES BAWAH (AFTER):'), findsOneWidget);
    expect(find.text('DR. SARAH WIJAYA'), findsNWidgets(2));
    expect(find.text('Dr. Sarah Wijaya'), findsNWidgets(2));

    // Verify vertical arrangement (top pane Y < bottom pane Y)
    final topPos = tester.getTopLeft(find.text('BEFORE / ATAS (Baseline)'));
    final bottomPos = tester.getTopLeft(find.text('AFTER / BAWAH (Progress)'));
    expect(topPos.dy < bottomPos.dy, isTrue);
  });

  testWidgets('PhotoEvaluationScreen allows selecting multiple photos',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_MockAuthRepository()),
        ],
        child: MaterialApp(
          home: PhotoEvaluationScreen(
            patient: samplePatient,
            photos: samplePhotos,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('PILIH FOTO (0 / 3 DIPILIH)'), findsOneWidget);
    await tester.tap(find.text('Pilih Semua'));
    await tester.pump();

    expect(find.text('PILIH FOTO (3 / 3 DIPILIH)'), findsOneWidget);
    expect(find.text('Buat & Download Dokumen (3 Foto)'), findsOneWidget);
  });

  test('EvaluationPdfService generates valid PDF bytes for multiple photos',
      () async {
    final bytes = await EvaluationPdfService.generateEvaluationPdf(
      patient: samplePatient,
      selectedPhotos: samplePhotos,
      dentistName: 'Dr. Sarah Wijaya',
      evaluationNotes: 'Progres sangat baik setelah 5 bulan kontrol.',
      includeWatermark: true,
    );

    expect(bytes.isNotEmpty, isTrue);
    // Check PDF file signature "%PDF-"
    final header = String.fromCharCodes(bytes.take(5));
    expect(header, '%PDF-');
  });
}

