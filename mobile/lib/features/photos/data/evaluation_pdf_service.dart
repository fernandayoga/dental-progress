import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/utils/date_formatter.dart';
import '../../patients/domain/patient_model.dart';
import '../domain/photo_model.dart';

class EvaluationPdfService {
  static final PdfColor _primaryColor = PdfColor.fromHex('#087F8C');
  static final PdfColor _primaryLight = PdfColor.fromHex('#E5F4F3');
  static final PdfColor _textPrimary = PdfColor.fromHex('#17212F');
  static final PdfColor _textSecondary = PdfColor.fromHex('#64748B');
  static final PdfColor _borderColor = PdfColor.fromHex('#CBD5E1');
  static final PdfColor _surfaceMuted = PdfColor.fromHex('#F8FAFC');

  /// Fetches selected photos and compiles them into a single clinical PDF evaluation report.
  static Future<Uint8List> generateEvaluationPdf({
    required PatientModel patient,
    required List<PhotoModel> selectedPhotos,
    required String dentistName,
    String? evaluationNotes,
    bool includeWatermark = true,
  }) async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );

    // Fetch and normalize all selected photo bytes in parallel
    final imageFutures = selectedPhotos.map((photo) async {
      return _fetchAndNormalizeImage(dio, photo.imageUrl);
    }).toList();

    final normalizedImages = await Future.wait(imageFutures);

    final doc = pw.Document(
      title: 'Evaluasi Perawatan - ${patient.name}',
      author: dentistName,
      creator: 'Dental Progress Clinical App',
    );

    final generatedAt = DateTime.now();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 32),
        header: (context) => _buildPageHeader(
          patient: patient,
          generatedAt: generatedAt,
          isFirstPage: context.pageNumber == 1,
        ),
        footer: (context) => _buildPageFooter(
          context: context,
          dentistName: dentistName,
          generatedAt: generatedAt,
        ),
        build: (context) {
          final widgets = <pw.Widget>[
            _buildPatientAndDentistCard(
              patient: patient,
              dentistName: dentistName,
              photoCount: selectedPhotos.length,
              generatedAt: generatedAt,
            ),
            pw.SizedBox(height: 12),
          ];

          if (evaluationNotes != null && evaluationNotes.trim().isNotEmpty) {
            widgets.add(_buildEvaluationNotesBox(evaluationNotes.trim()));
            widgets.add(pw.SizedBox(height: 14));
          }

          widgets.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'DOKUMENTASI FOTO EVALUASI (${selectedPhotos.length} FOTO)',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryColor,
                      letterSpacing: 0.6,
                    ),
                  ),
                  pw.Text(
                    'Disusun berurutan sesuai pilihan dokter',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      color: _textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );

          // Render 2 photos per row so MultiPage splits cleanly across pages
          for (int i = 0; i < selectedPhotos.length; i += 2) {
            final leftPhoto = selectedPhotos[i];
            final leftBytes = normalizedImages[i];
            final hasRight = i + 1 < selectedPhotos.length;
            final rightPhoto = hasRight ? selectedPhotos[i + 1] : null;
            final rightBytes = hasRight ? normalizedImages[i + 1] : null;

            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: _buildPhotoCard(
                        index: i + 1,
                        photo: leftPhoto,
                        imageBytes: leftBytes,
                        dentistName: dentistName,
                        includeWatermark: includeWatermark,
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      child: hasRight && rightPhoto != null
                          ? _buildPhotoCard(
                              index: i + 2,
                              photo: rightPhoto,
                              imageBytes: rightBytes,
                              dentistName: dentistName,
                              includeWatermark: includeWatermark,
                            )
                          : pw.SizedBox(),
                    ),
                  ],
                ),
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  /// Downloads an image URL and converts it to PNG bytes so `pdf` package
  /// handles JPEG, PNG, and WEBP reliably without format exceptions.
  static Future<Uint8List?> _fetchAndNormalizeImage(Dio dio, String url) async {
    if (url.isEmpty) return null;
    try {
      final response = await dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      if (data == null || data.isEmpty) return null;

      final rawBytes = Uint8List.fromList(data);
      final codec = await ui.instantiateImageCodec(
        rawBytes,
        targetWidth: 1000,
      );
      final frame = await codec.getNextFrame();
      final byteData =
          await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  static pw.Widget _buildPageHeader({
    required PatientModel patient,
    required DateTime generatedAt,
    required bool isFirstPage,
  }) {
    if (!isFirstPage) {
      return pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 10),
        padding: const pw.EdgeInsets.only(bottom: 6),
        decoration: pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: _borderColor, width: 0.7),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'DENTAL PROGRESS — EVALUASI PERAWATAN (${patient.name})',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _primaryColor,
              ),
            ),
            pw.Text(
              'ID: ${patient.patientId}',
              style: pw.TextStyle(fontSize: 8.5, color: _textSecondary),
            ),
          ],
        ),
      );
    }

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _primaryColor, width: 2.0),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'DENTAL PROGRESS',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: _primaryColor,
                  letterSpacing: 0.8,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'DOKUMEN EVALUASI PROGRES PERAWATAN ORTODONTI',
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Tanggal Cetak',
                style: pw.TextStyle(fontSize: 8, color: _textSecondary),
              ),
              pw.Text(
                DateFormatter.formatDateTime(generatedAt),
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPatientAndDentistCard({
    required PatientModel patient,
    required String dentistName,
    required int photoCount,
    required DateTime generatedAt,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _surfaceMuted,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _borderColor, width: 0.8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 3,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'DATA PASIEN',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryColor,
                    letterSpacing: 0.5,
                  ),
                ),
                pw.SizedBox(height: 5),
                _metaLine('Nama Pasien', patient.name),
                _metaLine('No. Rekam Medis', patient.patientId),
                _metaLine(
                  'Usia / Gender',
                  '${DateFormatter.calculateAge(patient.dateOfBirth)} (${patient.gender})',
                ),
                _metaLine('Telepon', patient.phone),
                if (patient.additionalInformation != null &&
                    patient.additionalInformation!.trim().isNotEmpty)
                  _metaLine('Catatan Klinis', patient.additionalInformation!),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Expanded(
            flex: 2,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'DOKTER & DOKUMEN',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _primaryColor,
                    letterSpacing: 0.5,
                  ),
                ),
                pw.SizedBox(height: 5),
                _metaLine('Dokter Gigi', dentistName),
                _metaLine('Jumlah Foto', '$photoCount Foto'),
                _metaLine('Tanggal Evaluasi', DateFormatter.format(generatedAt)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _metaLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: pw.TextStyle(fontSize: 9, color: _textSecondary),
            ),
            pw.TextSpan(
              text: value,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildEvaluationNotesBox(String notes) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _primaryLight,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _primaryColor, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'RINGKASAN / KESIMPULAN EVALUASI',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _primaryColor,
              letterSpacing: 0.5,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            notes,
            style: pw.TextStyle(
              fontSize: 9.5,
              color: _textPrimary,
              lineSpacing: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPhotoCard({
    required int index,
    required PhotoModel photo,
    required Uint8List? imageBytes,
    required String dentistName,
    required bool includeWatermark,
  }) {
    final memImage = imageBytes != null ? pw.MemoryImage(imageBytes) : null;

    return pw.Container(
      height: 230,
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _borderColor, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Header strip
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: _surfaceMuted,
              border: pw.Border(
                bottom: pw.BorderSide(color: _borderColor, width: 0.6),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _primaryLight,
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    '#$index - ${photo.category}',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryColor,
                    ),
                  ),
                ),
                pw.Text(
                  DateFormatter.format(photo.documentationDate),
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: _textPrimary,
                  ),
                ),
              ],
            ),
          ),

          // Photo viewport with watermark
          pw.Expanded(
            child: pw.Container(
              color: PdfColor.fromHex('#0F172A'),
              child: pw.Stack(
                fit: pw.StackFit.expand,
                children: [
                  if (memImage != null)
                    pw.Center(
                      child: pw.Image(
                        memImage,
                        fit: pw.BoxFit.contain,
                      ),
                    )
                  else
                    pw.Center(
                      child: pw.Text(
                        'Gambar tidak dapat dimuat',
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.grey400,
                        ),
                      ),
                    ),
                  if (includeWatermark)
                    pw.Positioned(
                      right: 6,
                      bottom: 5,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromInt(0x99000000),
                          borderRadius: pw.BorderRadius.circular(3),
                        ),
                        child: pw.Text(
                          dentistName,
                          style: const pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Notes block
          pw.Container(
            height: 36,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: _borderColor, width: 0.6),
              ),
            ),
            child: pw.Text(
              photo.notes.trim().isNotEmpty
                  ? photo.notes.trim()
                  : 'Tidak ada catatan klinis.',
              maxLines: 2,
              style: pw.TextStyle(
                fontSize: 7.8,
                color: photo.notes.trim().isNotEmpty
                    ? _textPrimary
                    : _textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPageFooter({
    required pw.Context context,
    required String dentistName,
    required DateTime generatedAt,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: _borderColor, width: 0.7),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Dievaluasi oleh: $dentistName | ${DateFormatter.format(generatedAt)}',
            style: pw.TextStyle(fontSize: 8, color: _textSecondary),
          ),
          pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8, color: _textSecondary),
          ),
        ],
      ),
    );
  }
}

