import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'shamsi.dart';

// ---------------------------------------------------------------- constants
const kPrimary = Color(0xFF1E3A5F);
const kAccent = Color(0xFF2ECC71);
const kDanger = Color(0xFFE74C3C);
const kBg = Color(0xFFF4F6F8);
const kCard = Color(0xFFFFFFFF);
const kTextSecondary = Color(0xFF7F8C8D);
const kTrack = Color(0xFFE6EBF0);

const kNewCategoryColors = [
  '#E74C3C', '#F39C12', '#3498DB', '#9B59B6', '#1ABC9C', '#FF5722',
];

Color hexColor(String hex) =>
    Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

final _money = NumberFormat('#,##0.00');
final _money0 = NumberFormat('#,##0');
String money(double v) => _money.format(v);
String money0(double v) => _money0.format(v);

/// Material icons keyed by MDI-style names (so saved data stays valid).
const kIconMap = <String, IconData>{
  'home': Icons.home,
  'flash': Icons.bolt,
  'account-group': Icons.groups,
  'cart': Icons.shopping_cart,
  'medical-bag': Icons.medical_services,
  'heart': Icons.favorite,
  'bus': Icons.directions_bus,
  'silverware-fork-knife': Icons.restaurant,
  'dots-horizontal': Icons.more_horiz,
  'wifi': Icons.wifi,
  'school': Icons.school,
  'water': Icons.water_drop,
  'gas-station': Icons.local_gas_station,
  'cellphone': Icons.smartphone,
  'shopping': Icons.shopping_bag,
  'movie': Icons.movie,
  'car': Icons.directions_car,
  'coffee': Icons.local_cafe,
  'gift': Icons.card_giftcard,
  'paw': Icons.pets,
  'airplane': Icons.flight,
  'book': Icons.menu_book,
  'gamepad': Icons.sports_esports,
  'dumbbell': Icons.fitness_center,
  'tshirt-crew': Icons.checkroom,
  'baby': Icons.child_care,
  'tools': Icons.build,
  'music': Icons.music_note,
  'cash': Icons.payments,
  'bank': Icons.account_balance,
  'laptop': Icons.laptop,
  'pill': Icons.medication,
  'bike': Icons.pedal_bike,
};

class Category {
  final String name;
  final String icon;
  final String color;
  const Category(this.name, this.icon, this.color);

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        j['name'] as String? ?? 'Other',
        j['icon'] as String? ?? 'dots-horizontal',
        j['color'] as String? ?? '#95A5A6',
      );

  Map<String, dynamic> toJson() => {'name': name, 'icon': icon, 'color': color};
}

/// Default categories, in the order they appear on the dashboard.
const kDefaultCategories = [
  Category('Rent', 'home', '#8E44AD'),
  Category('Services', 'flash', '#F39C12'),
  Category('Guest', 'account-group', '#3498DB'),
  Category('Grocery', 'cart', '#2ECC71'),
  Category('Health', 'medical-bag', '#E91E63'),
  Category('Sis', 'heart', '#E67E22'),
  Category('Transport', 'bus', '#2980B9'),
  Category('Office lunch', 'silverware-fork-knife', '#D35400'),
  Category('Other', 'dots-horizontal', '#95A5A6'),
  Category('Internet', 'wifi', '#16A085'),
  Category('Son school fee', 'school', '#00ACC1'),
];

/// Monthly budgets that exist by default.
const kDefaultBudgets = <String, double>{
  'Rent': 10000,
  'Services': 1500,
  'Guest': 2000,
  'Grocery': 5000,
  'Health': 2000,
  'Sis': 600,
  'Transport': 1300,
  'Office lunch': 1300,
  'Other': 1000,
  'Internet': 700,
  'Son school fee': 1100,
};

/// Fixed monthly bills get a PAID button; the bar turns green when paid.
const kFixedBills = {'Rent', 'Services', 'Internet', 'Son school fee'};

class Entry {
  double amount;
  String category;
  String note;
  String date;
  bool auto; // created by the PAID button
  Entry(this.amount, this.category, this.note, this.date, {this.auto = false});

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        (j['amount'] as num?)?.toDouble() ?? 0,
        j['category'] as String? ?? 'Other',
        j['note'] as String? ?? '',
        j['date'] as String? ?? '',
        auto: j['auto'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'category': category,
        'note': note,
        'date': date,
        if (auto) 'auto': true,
      };
}

String shamsiFromIso(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? '' : ShamsiDate.fromDateTime(d).format();
}

// ---------------------------------------------------------------------- app
void main() => runApp(const SahibiBudgetApp());

class SahibiBudgetApp extends StatelessWidget {
  const SahibiBudgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sahibi Budget',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kPrimary),
        scaffoldBackgroundColor: kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          elevation: 3,
        ),
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  double salary = 0;
  List<Entry> entries = [];
  List<Category> customCategories = [];
  Map<String, double> budgets = Map.of(kDefaultBudgets);
  String categoryFilter = 'All';
  late ShamsiDate viewMonth = _monthOf(DateTime.now());
  bool loaded = false;

  ShamsiDate _monthOf(DateTime d) {
    final s = ShamsiDate.fromDateTime(d);
    return ShamsiDate(s.year, s.month, 1);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ------------------------------------------------------------ persistence
  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/budget_data.json');
  }

  Map<String, dynamic> _toJson() => {
        'app': 'SahibiBudget',
        'version': 2,
        'created': DateTime.now().toIso8601String(),
        'salary': salary,
        'entries': entries.map((e) => e.toJson()).toList(),
        'custom_categories': customCategories.map((c) => c.toJson()).toList(),
        'budgets': budgets,
      };

  void _applyJson(Map<String, dynamic> j) {
    salary = (j['salary'] as num?)?.toDouble() ?? 0;
    entries = ((j['entries'] as List?) ?? [])
        .map((e) => Entry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    customCategories = ((j['custom_categories'] as List?) ?? [])
        .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final b = j['budgets'];
    budgets = b is Map
        ? b.map((k, v) => MapEntry(k as String, (v as num).toDouble()))
        : Map.of(kDefaultBudgets);
  }

  Future<void> _load() async {
    try {
      final f = await _file();
      if (await f.exists()) {
        _applyJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      }
    } catch (_) {}
    if (mounted) setState(() => loaded = true);
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      await f.writeAsString(jsonEncode(_toJson()));
    } catch (_) {}
  }

  // ---------------------------------------------------------------- helpers
  List<Category> get categories => [...kDefaultCategories, ...customCategories];

  Category categoryInfo(String name) => categories.firstWhere(
        (c) => c.name == name,
        orElse: () => const Category('Other', 'dots-horizontal', '#95A5A6'),
      );

  IconData iconFor(String name) => kIconMap[name] ?? Icons.more_horiz;

  ShamsiDate get today => ShamsiDate.now();
  bool get isCurrentMonth =>
      viewMonth.year == today.year && viewMonth.month == today.month;

  bool _inView(Entry e) {
    final d = DateTime.tryParse(e.date);
    if (d == null) return false;
    final s = ShamsiDate.fromDateTime(d);
    return s.year == viewMonth.year && s.month == viewMonth.month;
  }

  List<Entry> get monthEntries => entries.where(_inView).toList();

  double spentIn(String cat) => monthEntries
      .where((e) => e.category == cat)
      .fold(0.0, (s, e) => s + e.amount);

  double get monthSpent => monthEntries.fold(0.0, (s, e) => s + e.amount);
  double get remaining => salary - monthSpent;

  double get unpaidBills => kFixedBills.fold(0.0, (s, n) {
        final b = budgets[n] ?? 0;
        return s + (b > 0 ? (b - spentIn(n)).clamp(0.0, b) : 0);
      });

  int get daysLeft =>
      ShamsiDate.daysInMonth(viewMonth.year, viewMonth.month) - today.day + 1;

  void _shiftMonth(int delta) {
    var y = viewMonth.year;
    var m = viewMonth.month + delta;
    if (m < 1) {
      m = 12;
      y--;
    }
    if (m > 12) {
      m = 1;
      y++;
    }
    setState(() {
      viewMonth = ShamsiDate(y, m, 1);
      categoryFilter = 'All';
    });
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  // ----------------------------------------------------------- paid button
  void _togglePaid(String cat) {
    final budget = budgets[cat] ?? 0;
    final spent = spentIn(cat);
    if (spent >= budget) {
      final autos =
          monthEntries.where((e) => e.category == cat && e.auto).toList();
      if (autos.isEmpty) {
        _toast('$cat was paid with your own entries. Delete them to undo.');
        return;
      }
      setState(() => entries.removeWhere((e) => autos.contains(e)));
    } else {
      setState(() => entries.add(Entry(budget - spent, cat, 'Paid',
          DateTime.now().toIso8601String(),
          auto: true)));
    }
    _save();
  }

  // ----------------------------------------------------------------- dialogs
  Future<void> _showSalaryDialog() async {
    final salaryCtl =
        TextEditingController(text: salary > 0 ? salary.toStringAsFixed(2) : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Monthly Salary'),
        content: TextField(
          controller: salaryCtl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'Monthly salary amount', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('CANCEL')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SAVE')),
        ],
      ),
    );
    if (ok == true) {
      setState(() => salary = double.tryParse(salaryCtl.text.trim()) ?? 0);
      _save();
    }
  }

  Future<void> _showExpenseDialog({int? index, String? preset}) async {
    final editing = index != null && index >= 0 && index < entries.length;
    final e = editing ? entries[index] : null;
    final amountCtl = TextEditingController(
        text: e != null ? e.amount.toStringAsFixed(2) : '');
    final noteCtl = TextEditingController(text: e?.note ?? '');
    String category = e?.category ?? preset ?? 'Grocery';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(editing ? 'Edit Expense' : 'Add Expense'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: amountCtl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Amount', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () async {
                  final v = await _pickCategory(ctx, category);
                  if (v != null) setD(() => category = v);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.arrow_drop_down)),
                  child: Row(children: [
                    Icon(iconFor(categoryInfo(category).icon),
                        color: hexColor(categoryInfo(category).color),
                        size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(category, overflow: TextOverflow.ellipsis)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtl,
                decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.calendar_today_outlined,
                    size: 18, color: kTextSecondary),
                const SizedBox(width: 8),
                Text(
                  editing ? shamsiFromIso(e!.date) : ShamsiDate.now().format(),
                  style: const TextStyle(color: kTextSecondary),
                ),
              ]),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('CANCEL')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('SAVE')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final amount = double.tryParse(amountCtl.text.trim()) ?? 0;
    if (amount <= 0) return;
    final cat = category.isEmpty ? 'Other' : category;
    setState(() {
      if (editing) {
        e!
          ..amount = amount
          ..category = cat
          ..note = noteCtl.text.trim()
          ..auto = false;
      } else {
        entries.add(Entry(
            amount, cat, noteCtl.text.trim(), DateTime.now().toIso8601String()));
      }
    });
    _save();
  }

  /// Bottom-sheet category picker. Returns the chosen (or newly created) name.
  Future<String?> _pickCategory(BuildContext ctx, String current) {
    return showModalBottomSheet<String>(
      context: ctx,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.7),
          child: ListView(shrinkWrap: true, children: [
            for (final c in categories)
              ListTile(
                leading: Icon(iconFor(c.icon), color: hexColor(c.color)),
                title: Text(c.name),
                trailing: c.name == current
                    ? const Icon(Icons.check, color: kAccent)
                    : null,
                onTap: () => Navigator.pop(sheetCtx, c.name),
              ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline, color: kPrimary),
              title: const Text('New category'),
              onTap: () async {
                final created = await _showCategoryDialog();
                if (sheetCtx.mounted) Navigator.pop(sheetCtx, created);
              },
            ),
          ]),
        ),
      ),
    );
  }

  /// Returns the name of the created category (or null if cancelled).
  Future<String?> _showCategoryDialog() async {
    final nameCtl = TextEditingController();
    var pickedIcon = 'dots-horizontal';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New Category'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: nameCtl,
                autofocus: true,
                decoration: const InputDecoration(
                    labelText: 'Category name', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Icon', style: TextStyle(color: kTextSecondary)),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in kIconMap.entries)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setD(() => pickedIcon = e.key),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: pickedIcon == e.key
                            ? kPrimary
                            : kPrimary.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(e.value,
                          size: 22,
                          color: pickedIcon == e.key ? Colors.white : kPrimary),
                    ),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('CANCEL')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('ADD')),
          ],
        ),
      ),
    );
    final name = nameCtl.text.trim();
    if (ok != true || name.isEmpty) return null;
    final existing = categories
        .where((c) => c.name.toLowerCase() == name.toLowerCase())
        .toList();
    if (existing.isNotEmpty) return existing.first.name;
    setState(() => customCategories.add(Category(
        name, pickedIcon, kNewCategoryColors[customCategories.length % 6])));
    _save();
    return name;
  }

  Future<void> _editBudgets() async {
    final result = await Navigator.push<Map<String, double>>(
      context,
      MaterialPageRoute(
          builder: (_) =>
              BudgetsPage(categories: categories, budgets: budgets)),
    );
    if (result != null) {
      setState(() => budgets = result);
      _save();
    }
  }

  Future<bool> _confirm(String title, String body, String action,
      {Color color = kDanger}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('CANCEL')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _resetMonth() async {
    if (!await _confirm(
        'Reset ${viewMonth.formatMonth()}?',
        'This deletes every transaction of this month. Your salary and '
            'budgets stay.',
        'RESET')) {
      return;
    }
    setState(() {
      entries.removeWhere(_inView);
      categoryFilter = 'All';
    });
    _save();
  }

  void _deleteEntry(int i) {
    setState(() => entries.removeAt(i));
    _save();
  }

  // ------------------------------------------------- backup / restore / csv
  String _stamp() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}${two(d.month)}${two(d.day)}_${two(d.hour)}${two(d.minute)}';
  }

  Future<File> _tempFile(String name, String content) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsString(content);
    return f;
  }

  Future<void> _backup() async {
    try {
      final f = await _tempFile('sahibi_backup_${_stamp()}.json',
          const JsonEncoder.withIndent('  ').convert(_toJson()));
      await Share.shareXFiles([XFile(f.path)],
          subject: 'Sahibi Budget backup',
          text: 'Save this file somewhere safe (Drive, Files, email).');
    } catch (e) {
      _toast('Backup failed: $e');
    }
  }

  Future<void> _restore() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.any);
      final path = r?.files.single.path;
      if (path == null) return;
      final j = jsonDecode(await File(path).readAsString());
      if (j is! Map || (j['entries'] is! List && j['salary'] == null)) {
        _toast('That file is not a Sahibi Budget backup.');
        return;
      }
      final n = (j['entries'] as List?)?.length ?? 0;
      if (!await _confirm(
          'Restore backup?',
          'This replaces ALL current data with the backup '
              '($n transactions).',
          'RESTORE')) {
        return;
      }
      setState(() => _applyJson(Map<String, dynamic>.from(j)));
      await _save();
      _toast('Backup restored.');
    } catch (_) {
      _toast('Could not read that file.');
    }
  }

  String _csv(String v) => (v.contains(',') || v.contains('"') || v.contains('\n'))
      ? '"${v.replaceAll('"', '""')}"'
      : v;

  Future<void> _exportCsv() async {
    if (entries.isEmpty) {
      _toast('There are no transactions to export yet.');
      return;
    }
    try {
      final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
      final b = StringBuffer('\uFEFF'); // BOM so Excel reads UTF-8
      b.writeln('Date (Shamsi),Date (Gregorian),Category,Amount,Note,Source');
      for (final e in sorted) {
        final d = DateTime.tryParse(e.date);
        final sh = d == null ? '' : ShamsiDate.fromDateTime(d).formatNumeric();
        final gr = e.date.length >= 10 ? e.date.substring(0, 10) : e.date;
        b.writeln([
          sh,
          gr,
          _csv(e.category),
          e.amount.toStringAsFixed(2),
          _csv(e.note),
          e.auto ? 'Paid button' : 'Manual',
        ].join(','));
      }
      final f = await _tempFile('sahibi_transactions_${_stamp()}.csv', b.toString());
      await Share.shareXFiles([XFile(f.path)], subject: 'Sahibi Budget export');
    } catch (e) {
      _toast('Export failed: $e');
    }
  }

  // ---------------------------------------------------------------------- UI
  @override
  Widget build(BuildContext context) {
    final visible = <MapEntry<int, Entry>>[
      for (var i = 0; i < entries.length; i++)
        if (_inView(entries[i]) &&
            (categoryFilter == 'All' || entries[i].category == categoryFilter))
          MapEntry(i, entries[i]),
    ]..sort((a, b) => b.value.date.compareTo(a.value.date));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sahibi Budget'),
        leading: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          onSelected: (v) {
            switch (v) {
              case 'budgets':
                _editBudgets();
              case 'cat':
                _showCategoryDialog();
              case 'backup':
                _backup();
              case 'restore':
                _restore();
              case 'csv':
                _exportCsv();
              case 'reset':
                _resetMonth();
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
                value: 'budgets',
                child: ListTile(
                    leading: Icon(Icons.tune), title: Text('Edit budgets'))),
            PopupMenuItem(
                value: 'cat',
                child: ListTile(
                    leading: Icon(Icons.category_outlined),
                    title: Text('New category'))),
            PopupMenuDivider(),
            PopupMenuItem(
                value: 'backup',
                child: ListTile(
                    leading: Icon(Icons.cloud_upload_outlined),
                    title: Text('Backup'))),
            PopupMenuItem(
                value: 'restore',
                child: ListTile(
                    leading: Icon(Icons.settings_backup_restore),
                    title: Text('Restore'))),
            PopupMenuItem(
                value: 'csv',
                child: ListTile(
                    leading: Icon(Icons.table_chart_outlined),
                    title: Text('Export CSV'))),
            PopupMenuDivider(),
            PopupMenuItem(
                value: 'reset',
                child: ListTile(
                    leading: Icon(Icons.delete_sweep_outlined, color: kDanger),
                    title: Text('Reset this month'))),
          ],
        ),
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _salaryCard(),
                const SizedBox(height: 10),
                _safeCard(),
                const SizedBox(height: 16),
                _budgetSection(),
                const SizedBox(height: 12),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8))),
                    onPressed: () => _showExpenseDialog(),
                    child: const Text('ADD EXPENSE',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, letterSpacing: 1)),
                  ),
                ),
                const SizedBox(height: 12),
                _filterRow(),
                if (visible.isEmpty)
                  const SizedBox(
                    height: 120,
                    child: Center(
                      child: Text(
                        'No transactions this month.\nTap ADD EXPENSE to begin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kTextSecondary, fontSize: 16),
                      ),
                    ),
                  ),
                for (final item in visible) ...[
                  _entryCard(item.key, item.value),
                  const SizedBox(height: 8),
                ],
              ],
            ),
    );
  }

  // Remaining is the big number; salary sits in the small line.
  Widget _salaryCard() {
    final neg = remaining < 0;
    return Card(
      color: kPrimary,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
        child: Column(children: [
          Row(children: [
            IconButton(
              tooltip: 'Set salary',
              icon: const Icon(Icons.account_balance_wallet_outlined),
              color: Colors.white,
              onPressed: _showSalaryDialog,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('REMAINING  ·  ${viewMonth.formatMonth().toUpperCase()}',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          letterSpacing: 1.4)),
                  const SizedBox(height: 2),
                  Text('${neg ? '-' : ''}\$${money(remaining.abs())}',
                      style: TextStyle(
                          color: neg ? const Color(0xFFFF8A80) : Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Previous month',
              icon: const Icon(Icons.chevron_left),
              color: Colors.white,
              onPressed: () => _shiftMonth(-1),
            ),
            IconButton(
              tooltip: 'Next month',
              icon: const Icon(Icons.chevron_right),
              color: Colors.white,
              disabledColor: Colors.white24,
              onPressed: isCurrentMonth ? null : () => _shiftMonth(1),
            ),
          ]),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(
                child: Text('Salary  \$${money(salary)}',
                    style: const TextStyle(
                        color: kAccent,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
              ),
              Text('Spent  \$${money(monthSpent)}',
                  style: const TextStyle(
                      color: Color(0xD9FFFFFF),
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _safeCard() {
    IconData icon;
    Color color;
    String title;
    String? sub;

    if (!isCurrentMonth) {
      final saved = remaining;
      icon = Icons.history;
      color = kPrimary;
      title = saved >= 0
          ? 'You finished ${viewMonth.monthName} with \$${money(saved)} left'
          : 'You overspent in ${viewMonth.monthName} by \$${money(-saved)}';
      sub = 'Closed month';
      if (saved < 0) color = kDanger;
    } else if (salary <= 0) {
      icon = Icons.info_outline;
      color = kPrimary;
      title = 'Set your salary to see your safe daily spend';
      sub = 'Tap the wallet icon above';
    } else {
      final days = daysLeft < 1 ? 1 : daysLeft;
      final unpaid = unpaidBills;
      final pool = remaining - unpaid;
      if (pool > 0) {
        icon = Icons.verified_user_outlined;
        color = const Color(0xFF1E9E55);
        title = 'You’re safe if you spend \$${money0(pool / days)} daily';
        sub = '$days day${days == 1 ? '' : 's'} left in ${viewMonth.monthName}'
            '${unpaid > 0 ? '  ·  after \$${money0(unpaid)} of unpaid bills' : ''}';
      } else {
        icon = Icons.warning_amber_rounded;
        color = kDanger;
        title = remaining <= 0
            ? 'Warning: you’re over your salary by \$${money(-remaining)}'
            : 'Warning: \$${money0(remaining)} left won’t cover your unpaid bills';
        sub = unpaid > 0
            ? '\$${money0(unpaid)} of bills still unpaid  ·  stop extra spending'
            : 'Stop extra spending';
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w700, fontSize: 14.5)),
            if (sub != null) ...[
              const SizedBox(height: 3),
              Text(sub,
                  style: const TextStyle(color: kTextSecondary, fontSize: 12.5)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _budgetSection() {
    final items = categories.where((c) => (budgets[c.name] ?? 0) > 0).toList();
    final totalBudget = items.fold(0.0, (s, c) => s + budgets[c.name]!);
    final totalSpent = items.fold(0.0, (s, c) => s + spentIn(c.name));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
          child: Text('Monthly budgets',
              style: TextStyle(
                  color: kPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
        ),
        Text('\$${money0(totalSpent)} / \$${money0(totalBudget)}',
            style: const TextStyle(color: kTextSecondary, fontSize: 13)),
        IconButton(
          tooltip: 'Edit budgets',
          icon: const Icon(Icons.edit_outlined, size: 20, color: kPrimary),
          onPressed: _editBudgets,
        ),
      ]),
      for (final c in items) ...[
        _budgetRow(c),
        const SizedBox(height: 8),
      ],
    ]);
  }

  Widget _budgetRow(Category c) {
    final budget = budgets[c.name]!;
    final spent = spentIn(c.name);
    final fixed = kFixedBills.contains(c.name);
    final over = spent > budget;
    final paid = fixed && spent >= budget;
    final value = (spent / budget).clamp(0.0, 1.0).toDouble();
    final barColor = over ? kDanger : kAccent;
    final statusColor = over ? kDanger : (paid ? kAccent : kTextSecondary);
    final catColor = hexColor(c.color);

    final String sub = over
        ? 'Over budget by \$${money0(spent - budget)}'
        : paid
            ? 'Paid  ·  \$${money0(spent)}'
            : '\$${money0(spent)} of \$${money0(budget)}';

    Widget trailing;
    if (fixed && isCurrentMonth) {
      trailing = paid
          ? FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: kAccent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12)),
              onPressed: () => _togglePaid(c.name),
              icon: const Icon(Icons.check, size: 16),
              label: const Text('PAID'))
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: kAccent,
                  side: const BorderSide(color: kAccent),
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14)),
              onPressed: () => _togglePaid(c.name),
              child: const Text('PAID'));
    } else {
      trailing = Text('${(spent / budget * 100).round()}%',
          style: TextStyle(
              color: statusColor, fontWeight: FontWeight.bold, fontSize: 14));
    }

    return Card(
      color: kCard,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
            color: over
                ? kDanger.withAlpha(110)
                : (paid ? kAccent.withAlpha(110) : Colors.transparent)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: isCurrentMonth ? () => _showExpenseDialog(preset: c.name) : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(children: [
            Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: catColor.withAlpha(35),
                    borderRadius: BorderRadius.circular(11)),
                child: Icon(iconFor(c.icon), color: catColor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(sub,
                      style: TextStyle(color: statusColor, fontSize: 12.5)),
                ]),
              ),
              trailing,
            ]),
            const SizedBox(height: 10),
            _bar(value, barColor),
          ]),
        ),
      ),
    );
  }

  Widget _bar(double value, Color color) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 9,
        color: kTrack,
        alignment: Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (_, c) => AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            width: c.maxWidth * value,
            color: color,
          ),
        ),
      ),
    );
  }

  Widget _filterRow() {
    return SizedBox(
      height: 48,
      child: Row(children: [
        const Expanded(
          child: Text('Transactions',
              style: TextStyle(
                  color: kPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
        ),
        PopupMenuButton<String>(
          onSelected: (v) => setState(() => categoryFilter = v),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'All', child: Text('All')),
            for (final c in categories)
              PopupMenuItem(value: c.name, child: Text(c.name)),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Text(
              categoryFilter == 'All'
                  ? 'ALL CATEGORIES'
                  : categoryFilter.toUpperCase(),
              style: const TextStyle(
                  color: kPrimary, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _entryCard(int index, Entry e) {
    final cat = categoryInfo(e.category);
    final date = shamsiFromIso(e.date);
    final sub = e.note.isNotEmpty ? '${e.note}   ·   $date' : date;
    return Card(
      color: kCard,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        height: 72,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            IconButton(
              icon: Icon(iconFor(cat.icon)),
              color: hexColor(cat.color),
              onPressed: () => _showExpenseDialog(index: index),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: kTextSecondary, fontSize: 12)),
                ],
              ),
            ),
            SizedBox(
              width: 90,
              child: Text('-\$${money(e.amount)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: kDanger,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: kTextSecondary,
              onPressed: () => _deleteEntry(index),
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ budgets editor
class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key, required this.categories, required this.budgets});
  final List<Category> categories;
  final Map<String, double> budgets;
  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  late final Map<String, TextEditingController> _ctl = {
    for (final c in widget.categories)
      c.name: TextEditingController(
          text: (widget.budgets[c.name] ?? 0) > 0
              ? widget.budgets[c.name]!.toStringAsFixed(0)
              : ''),
  };

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final out = <String, double>{};
    for (final e in _ctl.entries) {
      final v = double.tryParse(e.value.text.trim()) ?? 0;
      if (v > 0) out[e.key] = v;
    }
    Navigator.pop(context, out);
  }

  void _defaults() => setState(() {
        for (final e in _ctl.entries) {
          final v = kDefaultBudgets[e.key];
          e.value.text = v == null ? '' : v.toStringAsFixed(0);
        }
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit budgets'),
        actions: [
          TextButton(
              onPressed: _defaults,
              child: const Text('DEFAULTS',
                  style: TextStyle(color: Colors.white70))),
          TextButton(
              onPressed: _save,
              child: const Text('SAVE',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
                'Set the monthly limit for each category. Leave empty to hide '
                'its bar. The bar is green while you are within the limit and '
                'turns red when you go over.',
                style: TextStyle(color: kTextSecondary, height: 1.4)),
          ),
          for (final c in widget.categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Icon(kIconMap[c.icon] ?? Icons.more_horiz,
                    color: hexColor(c.color)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(c.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15))),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _ctl[c.name],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.right,
                    decoration: const InputDecoration(
                        prefixText: '\$ ',
                        isDense: true,
                        border: OutlineInputBorder()),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
