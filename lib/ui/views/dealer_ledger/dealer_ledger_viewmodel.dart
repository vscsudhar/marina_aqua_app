import 'package:intl/intl.dart';
import 'package:stacked/stacked.dart';
import 'package:marina_aqua/app/app.locator.dart';
import 'package:marina_aqua/models/dealer_ledger_report_models.dart';
import 'package:marina_aqua/models/dealer_model.dart';
import 'package:marina_aqua/services/dealer_ledger_report_service.dart';
import 'package:marina_aqua/services/dealer_service.dart';
import 'package:marina_aqua/models/billing_models.dart';
import 'package:marina_aqua/services/export_print_service.dart';
import 'package:marina_aqua/services/settings_service.dart';
import 'package:marina_aqua/services/storage_service.dart';
import 'package:marina_aqua/services/subscription_guard.dart';

class DealerLedgerViewModel extends ReactiveViewModel {
  final DealerLedgerReportService _reportService;
  final DealerService _dealerService;
  final ExportPrintService _exportPrintService;
  final SettingsService _settingsService;
  final StorageService _storageService;

  DealerLedgerViewModel({
    DealerLedgerReportService? reportService,
    DealerService? dealerService,
    ExportPrintService? exportPrintService,
    SettingsService? settingsService,
    StorageService? storageService,
  })  : _reportService = reportService ?? locator<DealerLedgerReportService>(),
        _dealerService = dealerService ?? locator<DealerService>(),
        _exportPrintService =
            exportPrintService ?? locator<ExportPrintService>(),
        _settingsService = settingsService ?? locator<SettingsService>(),
        _storageService = storageService ?? locator<StorageService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [_settingsService];

  CompanySettingModel get companySettings => _settingsService.settings;

  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  final Set<int> _selectedDealerIds = {};
  bool _isDetailedMode = false;
  bool _showDecimalValues = false;
  String? _errorMessage;

  MonthlyLedgerReportModel? _report;
  List<DealerModel> _allDealers = [];
  bool _isExporting = false;
  String? _exportSuccessMessage;

  int get selectedYear => _selectedYear;
  int get selectedMonth => _selectedMonth;
  Set<int> get selectedDealerIds => _selectedDealerIds;
  bool get isDetailedMode => _isDetailedMode;
  bool get showDecimalValues => _showDecimalValues;
  String? get errorMessage => _errorMessage;
  MonthlyLedgerReportModel? get report => _report;
  List<DealerModel> get allDealers => _allDealers;
  bool get isExporting => _isExporting;
  String? get exportSuccessMessage => _exportSuccessMessage;

  String get formattedMonthHeading {
    final dt = DateTime(_selectedYear, _selectedMonth, 1);
    return DateFormat('MMMM yyyy').format(dt).toUpperCase();
  }

  Future<void> init() async {
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _showDecimalValues =
        await _storageService.getShowDecimals(module: 'dealer_ledger');
    notifyListeners();

    await fetchDealersAndReport();
  }

  Future<void> setShowDecimalValues(bool value) async {
    if (_showDecimalValues == value) return;
    _showDecimalValues = value;
    notifyListeners();
    await _storageService.setShowDecimals(
      module: 'dealer_ledger',
      value: value,
    );
  }

  Future<void> toggleShowDecimalValues() =>
      setShowDecimalValues(!_showDecimalValues);

  Future<void> fetchDealersAndReport() async {
    setBusy(true);
    _errorMessage = null;
    notifyListeners();

    try {
      final dealerRes =
          await _dealerService.getDealers(perPage: 100, isActive: true);
      _allDealers = dealerRes.items;

      await _fetchReportInternal();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }

  Future<void> generateReport() async {
    setBusy(true);
    _errorMessage = null;
    notifyListeners();

    try {
      await _fetchReportInternal();
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      setBusy(false);
      notifyListeners();
    }
  }

  Future<void> _fetchReportInternal() async {
    _report = await _reportService.getMonthlyLedger(
      year: _selectedYear,
      month: _selectedMonth,
      dealerIds:
          _selectedDealerIds.isNotEmpty ? _selectedDealerIds.toList() : null,
    );
  }

  void setYear(int year) {
    if (_selectedYear != year) {
      _selectedYear = year;
      generateReport();
    }
  }

  void setMonth(int month) {
    if (_selectedMonth != month) {
      _selectedMonth = month;
      generateReport();
    }
  }

  void toggleDealerFilter(int dealerId) {
    if (_selectedDealerIds.contains(dealerId)) {
      _selectedDealerIds.remove(dealerId);
    } else {
      _selectedDealerIds.add(dealerId);
    }
    notifyListeners();
    generateReport();
  }

  void clearDealerFilters() {
    if (_selectedDealerIds.isNotEmpty) {
      _selectedDealerIds.clear();
      notifyListeners();
      generateReport();
    }
  }

  void toggleDetailedMode() {
    _isDetailedMode = !_isDetailedMode;
    notifyListeners();
  }

  void setDetailedMode(bool value) {
    if (_isDetailedMode != value) {
      _isDetailedMode = value;
      notifyListeners();
    }
  }

  Future<bool> saveOthers(Map<String, dynamic> payload) async {
    if (!SubscriptionGuard.checkAccess()) return false;
    try {
      await _reportService.saveOthers(payload);
      await generateReport();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateOthers(int id, Map<String, dynamic> payload) async {
    if (!SubscriptionGuard.checkAccess()) return false;
    try {
      await _reportService.updateOthers(id, payload);
      await generateReport();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteOthers(int id) async {
    if (!SubscriptionGuard.checkAccess()) return false;
    try {
      await _reportService.deleteOthers(id);
      await generateReport();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> exportPdf() async {
    if (!SubscriptionGuard.checkAccess()) return;
    _isExporting = true;
    _exportSuccessMessage = null;
    notifyListeners();

    try {
      final queryParams = <String, dynamic>{
        'year': _selectedYear,
        'month': _selectedMonth,
        'detailed': _isDetailedMode ? '1' : '0',
        'show_decimals': _showDecimalValues ? '1' : '0',
      };
      if (_selectedDealerIds.isNotEmpty) {
        queryParams['dealer_ids'] = _selectedDealerIds.join(',');
      }

      final bytes = await _reportService.downloadReportBytes(
        '/reports/dealer-ledger/export-pdf',
        queryParams,
      );

      final fileName =
          'Dealer_Ledger_${_selectedYear}_${_selectedMonth.toString().padLeft(2, '0')}${_isDetailedMode ? '_Detailed' : ''}.pdf';
      _exportPrintService.downloadBytes(
          bytes, fileName, ExportPrintService.mimePdf);
      _exportSuccessMessage = 'PDF generated and downloaded successfully.';
    } catch (e) {
      _errorMessage = 'Export PDF failed: ${e.toString()}';
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  Future<void> exportExcel() async {
    if (!SubscriptionGuard.checkAccess()) return;
    _isExporting = true;
    _exportSuccessMessage = null;
    notifyListeners();

    try {
      final queryParams = <String, dynamic>{
        'year': _selectedYear,
        'month': _selectedMonth,
        'detailed': _isDetailedMode ? '1' : '0',
        'show_decimals': _showDecimalValues ? '1' : '0',
      };
      if (_selectedDealerIds.isNotEmpty) {
        queryParams['dealer_ids'] = _selectedDealerIds.join(',');
      }

      final bytes = await _reportService.downloadReportBytes(
        '/reports/dealer-ledger/export-excel',
        queryParams,
      );

      final fileName =
          'Dealer_Ledger_${_selectedYear}_${_selectedMonth.toString().padLeft(2, '0')}.xlsx';
      _exportPrintService.downloadBytes(
          bytes, fileName, ExportPrintService.mimeExcel);
      _exportSuccessMessage = 'Excel spreadsheet downloaded successfully.';
    } catch (e) {
      _errorMessage = 'Export Excel failed: ${e.toString()}';
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  Future<void> exportCsv() async {
    if (!SubscriptionGuard.checkAccess()) return;
    _isExporting = true;
    _exportSuccessMessage = null;
    notifyListeners();

    try {
      final queryParams = <String, dynamic>{
        'year': _selectedYear,
        'month': _selectedMonth,
        'detailed': _isDetailedMode ? '1' : '0',
        'show_decimals': _showDecimalValues ? '1' : '0',
      };
      if (_selectedDealerIds.isNotEmpty) {
        queryParams['dealer_ids'] = _selectedDealerIds.join(',');
      }

      final bytes = await _reportService.downloadReportBytes(
        '/reports/dealer-ledger/export-csv',
        queryParams,
      );

      final fileName =
          'Dealer_Ledger_${_selectedYear}_${_selectedMonth.toString().padLeft(2, '0')}.csv';
      _exportPrintService.downloadBytes(
          bytes, fileName, ExportPrintService.mimeCsv);
      _exportSuccessMessage = 'CSV exported successfully.';
    } catch (e) {
      _errorMessage = 'Export CSV failed: ${e.toString()}';
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  Future<void> printReport() async {
    if (!SubscriptionGuard.checkAccess()) return;
    _isExporting = true;
    _exportSuccessMessage = null;
    notifyListeners();

    try {
      final queryParams = <String, dynamic>{
        'year': _selectedYear,
        'month': _selectedMonth,
        'detailed': _isDetailedMode ? '1' : '0',
        'show_decimals': _showDecimalValues ? '1' : '0',
      };
      if (_selectedDealerIds.isNotEmpty) {
        queryParams['dealer_ids'] = _selectedDealerIds.join(',');
      }

      final bytes = await _reportService.downloadReportBytes(
        '/reports/dealer-ledger/export-pdf',
        queryParams,
      );

      await _exportPrintService.printPdfBytes(
        bytes,
        title: 'Monthly Dealer Ledger $formattedMonthHeading',
      );
      _exportSuccessMessage = 'Print preview launched.';
    } catch (e) {
      _errorMessage = 'Print failed: ${e.toString()}';
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }
}
