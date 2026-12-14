import '../app/app.locator.dart';
import '../models/bottle_ledger_models.dart';
import 'api_service.dart';
import 'export_print_service.dart';

class BottleLedgerService {
  final ApiService _apiService;
  final ExportPrintService _exportPrintService;

  BottleLedgerService([
    ApiService? apiService,
    ExportPrintService? exportPrintService,
  ])  : _apiService = apiService ?? locator<ApiService>(),
        _exportPrintService =
            exportPrintService ?? locator<ExportPrintService>();

  /// Fetch monthly bottle ledger matrix and stock register.
  Future<BottleLedgerReportModel> getMonthlyLedger({
    required int year,
    required int month,
  }) async {
    final response = await _apiService.client.get(
      '/bottle-ledger',
      queryParameters: {
        'year': year,
        'month': month,
      },
    );

    final data = response.data['data'] as Map<String, dynamic>;
    return BottleLedgerReportModel.fromJson(data);
  }

  /// Fetch underlying drill-down transactions for a given cell.
  Future<List<BottleLedgerDrilldownItemModel>> getDrilldown({
    required String date,
    required String productKey,
    required String source,
  }) async {
    final response = await _apiService.client.get(
      '/bottle-ledger/drilldown',
      queryParameters: {
        'date': date,
        'product_key': productKey,
        'source': source,
      },
    );

    final list = response.data['data'] as List? ?? [];
    return list
        .map((item) => BottleLedgerDrilldownItemModel.fromJson(
            item is Map<String, dynamic>
                ? item
                : Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Download traditional physical ledger sheet A4 landscape PDF.
  Future<void> downloadPdf({
    required int year,
    required int month,
    bool showDecimals = false,
    bool showSupplierAmounts = false,
  }) async {
    final fileName =
        'bottle_ledger_${year}_${month.toString().padLeft(2, '0')}.pdf';
    await _exportPrintService.downloadFromApi(
      endpoint: '/bottle-ledger/pdf',
      queryParams: {
        'year': year,
        'month': month,
        'show_decimals': showDecimals ? '1' : '0',
        'show_supplier_amounts': showSupplierAmounts ? '1' : '0',
      },
      fileName: fileName,
      mimeType: ExportPrintService.mimePdf,
    );
  }

  /// Print traditional physical ledger sheet A4 landscape PDF.
  Future<void> printPdf({
    required int year,
    required int month,
    String? title,
    bool showDecimals = false,
    bool showSupplierAmounts = false,
  }) async {
    await _exportPrintService.printFromApi(
      endpoint: '/bottle-ledger/pdf',
      queryParams: {
        'year': year,
        'month': month,
        'show_decimals': showDecimals ? '1' : '0',
        'show_supplier_amounts': showSupplierAmounts ? '1' : '0',
      },
      title: title ?? 'Bottle Ledger',
    );
  }

  /// Fetch eligible Without Refill products for dropdown.
  Future<List<BottleOtherProductModel>> getWithoutRefillProducts() async {
    final response = await _apiService.client.get('/bottle-ledger/products');
    final list = response.data['data'] as List? ?? [];
    return list
        .map((item) => BottleOtherProductModel.fromJson(
            item is Map<String, dynamic>
                ? item
                : Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Fetch Others Statement for a month (date-wise summary and entries).
  Future<BottleOthersStatementModel> getOthersStatement({
    required int year,
    required int month,
  }) async {
    final response = await _apiService.client.get(
      '/bottle-ledger/others',
      queryParameters: {
        'year': year,
        'month': month,
      },
    );
    final data = response.data['data'] as Map<String, dynamic>;
    return BottleOthersStatementModel.fromJson(data);
  }

  /// Fetch a single Bottle Other Entry with all associated products.
  Future<BottleOtherEntryModel> getOtherEntry(int id) async {
    final response = await _apiService.client.get('/bottle-ledger/others/$id');
    final data = response.data['data'] as Map<String, dynamic>;
    return BottleOtherEntryModel.fromJson(data);
  }

  /// Create a new Bottle Other Entry.
  Future<bool> createOtherEntry(Map<String, dynamic> payload) async {
    final response = await _apiService.client.post(
      '/bottle-ledger/others',
      data: payload,
    );
    return response.statusCode == 200 || response.statusCode == 201;
  }

  /// Update an existing Bottle Other Entry.
  Future<bool> updateOtherEntry(int id, Map<String, dynamic> payload) async {
    final response = await _apiService.client.put(
      '/bottle-ledger/others/$id',
      data: payload,
    );
    return response.statusCode == 200;
  }

  /// Delete an existing Bottle Other Entry.
  Future<bool> deleteOtherEntry(int id) async {
    final response =
        await _apiService.client.delete('/bottle-ledger/others/$id');
    return response.statusCode == 200;
  }

  /// Download Others Statement A4 portrait PDF.
  Future<void> downloadOthersStatementPdf({
    required int year,
    required int month,
    bool showDecimals = false,
  }) async {
    final fileName =
        'others_statement_${year}_${month.toString().padLeft(2, '0')}.pdf';
    await _exportPrintService.downloadFromApi(
      endpoint: '/bottle-ledger/others/pdf',
      queryParams: {
        'year': year,
        'month': month,
        'show_decimals': showDecimals ? '1' : '0',
      },
      fileName: fileName,
      mimeType: ExportPrintService.mimePdf,
    );
  }

  /// Print Others Statement A4 portrait PDF.
  Future<void> printOthersStatementPdf({
    required int year,
    required int month,
    String? title,
    bool showDecimals = false,
  }) async {
    await _exportPrintService.printFromApi(
      endpoint: '/bottle-ledger/others/pdf',
      queryParams: {
        'year': year,
        'month': month,
        'show_decimals': showDecimals ? '1' : '0',
      },
      title: title ?? 'Others Statement',
    );
  }

  /// Get pre-deletion financial and payment adjustment breakdown for a bottle purchase entry.
  Future<BottleLedgerDeleteBreakdownModel> getDeleteBreakdown({
    required String entryType,
    required int id,
  }) async {
    final response = await _apiService.client.get(
      '/bottle-ledger/transaction/$entryType/$id/delete-breakdown',
    );
    final data = response.data['data'] as Map<String, dynamic>;
    return BottleLedgerDeleteBreakdownModel.fromJson(data);
  }

  /// Delete a bottle purchase entry (dealer supply item or others entry)
  /// and synchronize Daily Collection and Other Statement.
  Future<bool> deleteBottlePurchaseEntry({
    required String entryType,
    required int id,
    double cashDeduction = 0.0,
    double upiDeduction = 0.0,
  }) async {
    final response = await _apiService.client.delete(
      '/bottle-ledger/transaction/$entryType/$id',
      data: {
        'cash_deduction': cashDeduction,
        'upi_deduction': upiDeduction,
      },
    );
    return response.statusCode == 200;
  }
}
