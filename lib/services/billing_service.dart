import '../app/app.locator.dart';
import '../models/billing_models.dart';
import '../models/paginated_response.dart';
import 'api_service.dart';
import 'settings_service.dart';

class BillingService {
  final ApiService _apiService;
  final SettingsService _settingsService;

  BillingService([ApiService? apiService, SettingsService? settingsService])
      : _apiService = apiService ?? locator<ApiService>(),
        _settingsService = settingsService ?? locator<SettingsService>();

  // ===================== COMPANY SETTINGS =====================

  /// Get company profile settings from centralized source of truth
  Future<CompanySettingModel> getCompanySettings() async {
    return _settingsService.loadCompanySettings();
  }

  /// Update company profile settings via centralized SettingsService
  Future<CompanySettingModel> updateCompanySettings(
      Map<String, dynamic> data) async {
    return _settingsService.updateCompanySettings(data);
  }

  // ===================== INVOICES =====================

  /// Get paginated invoices with filters
  Future<PaginatedList<InvoiceModel>> getInvoices({
    int? page,
    int? perPage,
    int? dealerId,
    String? status,
    String? paymentStatus,
    String? invoiceType,
    String? startDate,
    String? endDate,
    String? search,
  }) async {
    final queryParams = <String, dynamic>{
      'page': page ?? 1,
      'per_page': perPage ?? 15,
    };
    if (dealerId != null) queryParams['dealer_id'] = dealerId;
    if (status != null && status.isNotEmpty) queryParams['status'] = status;
    if (paymentStatus != null && paymentStatus.isNotEmpty) {
      queryParams['payment_status'] = paymentStatus;
    }
    if (invoiceType != null && invoiceType.isNotEmpty) {
      queryParams['invoice_type'] = invoiceType;
    }
    if (startDate != null && endDate != null) {
      queryParams['start_date'] = startDate;
      queryParams['end_date'] = endDate;
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final response = await _apiService.client.get(
      '/invoices',
      queryParameters: queryParams,
    );

    final list = (response.data['data'] as List? ?? [])
        .map((item) => InvoiceModel.fromJson(item as Map<String, dynamic>))
        .toList();

    final pagMap = response.data['pagination'] as Map<String, dynamic>? ?? {};

    return PaginatedList<InvoiceModel>(
      items: list,
      meta: PaginationMeta.fromJson(pagMap),
    );
  }

  /// Single invoice details
  Future<InvoiceModel> getInvoiceDetails(int id) async {
    final response = await _apiService.client.get('/invoices/$id');
    return InvoiceModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  /// Get next lowest available invoice number (reusing deleted numbers)
  Future<String> getNextInvoiceNumber({String? prefix}) async {
    final response = await _apiService.client.get(
      '/invoices/next-number',
      queryParameters: prefix != null ? {'prefix': prefix} : null,
    );
    final data = response.data['data'] as Map<String, dynamic>;
    return data['next_invoice_no']?.toString() ?? 'INV-1';
  }

  /// Validate if an invoice number is available
  Future<Map<String, dynamic>> validateInvoiceNumber(String invoiceNo,
      {int? excludeId}) async {
    final response = await _apiService.client.post(
      '/invoices/validate-number',
      data: {
        'invoice_no': invoiceNo,
        if (excludeId != null) 'exclude_id': excludeId,
      },
    );
    return response.data['data'] as Map<String, dynamic>;
  }

  /// Change existing invoice number
  Future<InvoiceModel> updateInvoiceNumber(int id, String newInvoiceNo,
      {String? reason}) async {
    final response = await _apiService.client.patch(
      '/invoices/$id/number',
      data: {
        'invoice_no': newInvoiceNo,
        if (reason != null) 'reason': reason,
      },
    );
    return InvoiceModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  /// Create invoice (draft or finalized)
  Future<InvoiceModel> createInvoice(Map<String, dynamic> data) async {
    final response = await _apiService.client.post(
      '/invoices',
      data: data,
    );
    return InvoiceModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  /// Update draft invoice
  Future<InvoiceModel> updateInvoice(int id, Map<String, dynamic> data) async {
    final response = await _apiService.client.put(
      '/invoices/$id',
      data: data,
    );
    return InvoiceModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  /// Finalize draft invoice
  Future<InvoiceModel> finalizeInvoice(int id) async {
    final response = await _apiService.client.post('/invoices/$id/finalize');
    return InvoiceModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  /// Cancel finalized invoice
  Future<InvoiceModel> cancelInvoice(int id, String reason) async {
    final response = await _apiService.client.post(
      '/invoices/$id/cancel',
      data: {
        'reason': reason,
        'cancellation_reason': reason,
      },
    );
    return InvoiceModel.fromJson(response.data['data'] as Map<String, dynamic>);
  }

  /// Create credit note for finalized invoice
  Future<CreditNoteModel> createCreditNote(
      int id, Map<String, dynamic> data) async {
    final response = await _apiService.client.post(
      '/invoices/$id/credit-note',
      data: data,
    );
    return CreditNoteModel.fromJson(
        response.data['data'] as Map<String, dynamic>);
  }

  /// Record payment against invoice
  Future<InvoicePaymentModel> recordPayment(
      int id, Map<String, dynamic> data) async {
    final response = await _apiService.client.post(
      '/invoices/$id/payments',
      data: data,
    );
    return InvoicePaymentModel.fromJson(
        response.data['data'] as Map<String, dynamic>);
  }

  /// Delete draft invoice
  Future<void> deleteInvoice(int id) async {
    await _apiService.client.delete('/invoices/$id');
  }

  /// Fetch temporary signed backend URLs for View HTML, Download PDF, and A4 Print
  Future<Map<String, dynamic>> getInvoiceUrls(int id,
      {String? copyType}) async {
    final response = await _apiService.client.get(
      '/invoices/$id/urls',
      queryParameters: {
        if (copyType != null && copyType.isNotEmpty) 'copy_type': copyType,
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    return {};
  }

  /// Get direct PDF download URL
  String getPdfUrl(int id, {String? copyType}) {
    final base = '${_apiService.client.options.baseUrl}/invoices/$id/pdf';
    if (copyType != null && copyType.isNotEmpty) {
      return '$base?copy_type=${Uri.encodeComponent(copyType)}';
    }
    return base;
  }

  /// Get direct Print preview URL
  String getPrintUrl(int id, {String? copyType}) {
    final base = '${_apiService.client.options.baseUrl}/invoices/$id/print';
    if (copyType != null && copyType.isNotEmpty) {
      return '$base?copy_type=${Uri.encodeComponent(copyType)}';
    }
    return base;
  }

  /// Get direct HTML view URL (accessible directly by any browser tab)
  String getInvoiceHtmlUrl(int id, {String? copyType}) {
    if (id <= 0) return '';
    final base = _apiService.client.options.baseUrl;
    final root = base.replaceAll(RegExp(r'/api/v1/?$'), '');
    final url = '$root/invoices/$id';
    if (copyType != null && copyType.isNotEmpty) {
      return '$url?copy_type=${Uri.encodeComponent(copyType)}';
    }
    return url;
  }

  /// Get public HTML view URL under /api/v1
  String getPublicInvoiceHtmlUrl(int id, {String? copyType}) {
    final url =
        '${_apiService.client.options.baseUrl}/public/invoices/$id/html';
    if (copyType != null && copyType.isNotEmpty) {
      return '$url?copy_type=${Uri.encodeComponent(copyType)}';
    }
    return url;
  }

  /// Generate invoice PDF on backend and return temporary signed download_url + metadata
  Future<Map<String, dynamic>> generateInvoiceDownloadUrl(int id,
      {String? copyType}) async {
    final response = await _apiService.client.get(
      '/invoices/$id/download',
      queryParameters: {
        if (copyType != null && copyType.isNotEmpty) 'copy_type': copyType,
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    return {};
  }

  /// Bulk delete selected invoices
  Future<Map<String, dynamic>> bulkDeleteInvoices(List<int> invoiceIds) async {
    final response = await _apiService.client.post(
      '/invoices/bulk-delete',
      data: {'invoice_ids': invoiceIds},
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    return {};
  }

  /// Bulk generate combined PDF and return temporary signed download_url
  Future<Map<String, dynamic>> bulkDownloadInvoices(List<int> invoiceIds,
      {String copyType = 'original'}) async {
    final response = await _apiService.client.post(
      '/invoices/bulk-download',
      data: {
        'invoice_ids': invoiceIds,
        'copy_type': copyType,
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    return {};
  }

  /// Bulk generate combined A4 HTML print URL
  Future<Map<String, dynamic>> bulkPrintInvoices(List<int> invoiceIds,
      {String copyType = 'original'}) async {
    final response = await _apiService.client.post(
      '/invoices/bulk-print',
      data: {
        'invoice_ids': invoiceIds,
        'copy_type': copyType,
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    return {};
  }
}
