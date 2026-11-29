import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import 'shamsi.dart';

// ---------------------------------------------------------------- constants
const kPrimary = Color(0xFF1E3A5F);
const kAccent = Color(0xFF2ECC71);
const kDanger = Color(0xFFE74C3C);
const kBg = Color(0xFFF4F6F8);
const kCard = Color(0xFFFFFFFF);
const kTextSecondary = Color(0xFF7F8C8D);

const kNewCategoryColors = [
  '#E74C3C', '#F39C12', '#3498DB', '#9B59B6', '#1ABC9C', '#FF5722',
];

Color hexColor(String hex) =>
    Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));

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

const kDefaultCategories = [
  Category('Groceries', 'cart', '#2ECC71'),
  Category('Electric', 'flash', '#F39C12'),
  Category('Water', 'water', '#3498DB'),
  Category('Transport', 'bus', '#2980B9'),
  Category('Fuel', 'gas-station', '#D35400'),
  Category('Rent', 'home', '#8E44AD'),
  Category('Internet', 'wifi', '#16A085'),
  Category('Phone', 'cellphone', '#2C3E50'),
  Category('Healthcare', 'medical-bag', '#E91E63'),
  Category('Education', 'school', '#00BCD4'),
  Category('Shopping', 'shopping', '#FF5722'),
  Category('Entertainment', 'movie', '#9B59B6'),
  Category('Dining', 'silverware-fork-knife', '#F1C40F'),
  Category('Other', 'dots-horizontal', '#95A5A6'),
];

class Entry {
  double amount;
  String category;
  String note;
  String date;
  Entry(this.amount, this.category, this.note, this.date);

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        (j['amount'] as num?)?.toDouble() ?? 0,
        j['category'] as String? ?? 'Other',
        j['note'] as String? ?? '',
        j['date'] as String? ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'amount': amount, 'category': category, 'note': note, 'date': date};
}

final _money = NumberFormat('#,##0.00');

/// Material icons keyed by the original MDI-style names (keeps old data valid).
const kIconMap = <String, IconData>{
  'cart': Icons.shopping_cart,
  'flash': Icons.bolt,
  'water': Icons.water_drop,
  'bus': Icons.directions_bus,
  'gas-station': Icons.local_gas_station,
  'home': Icons.home,
  'wifi': Icons.wifi,
  'cellphone': Icons.smartphone,
  'medical-bag': Icons.medical_services,
  'school': Icons.school,
  'shopping': Icons.shopping_bag,
  'movie': Icons.movie,
  'silverware-fork-knife': Icons.restaurant,
  'dots-horizontal': Icons.more_horiz,
  'car': Icons.directions_car,
  'coffee': Icons.local_cafe,
  'gift': Icons.card_giftcard,
  'heart': Icons.favorite,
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

/// Converts a stored ISO (Gregorian) date string to a Shamsi date string.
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
  String categoryFilter = 'All';
  bool loaded = false;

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

  Future<void> _load() async {
    try {
      final f = await _file();
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        salary = (j['salary'] as num?)?.toDouble() ?? 0;
        entries = ((j['entries'] as List?) ?? [])
            .map((e) => Entry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        customCategories = ((j['custom_categories'] as List?) ?? [])
            .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    if (mounted) setState(() => loaded = true);
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      await f.writeAsString(jsonEncode({
        'salary': salary,
        'entries': entries.map((e) => e.toJson()).toList(),
        'custom_categories': customCategories.map((c) => c.toJson()).toList(),
      }));
    } catch (_) {}
  }

  // ---------------------------------------------------------------- helpers
  List<Category> get categories => [...kDefaultCategories, ...customCategories];

  Category categoryInfo(String name) => categories.firstWhere(
        (c) => c.name == name,
        orElse: () => const Category('Other', 'dots-horizontal', '#95A5A6'),
      );

  double get totalSpent => entries
      .where((e) => categoryFilter == 'All' || e.category == categoryFilter)
      .fold(0.0, (s, e) => s + e.amount);

  double get remaining => salary - entries.fold(0.0, (s, e) => s + e.amount);

  IconData iconFor(String name) => kIconMap[name] ?? Icons.more_horiz;

  // ----------------------------------------------------------------- dialogs
  Future<void> _showSalaryDialog() async {
    final salaryCtl =
        TextEditingController(text: salary > 0 ? salary.toStringAsFixed(2) : '');
    final noteCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Monthly Salary'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: salaryCtl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Monthly salary amount',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: noteCtl,
            decoration: const InputDecoration(
                labelText: 'Note (optional)', border: OutlineInputBorder()),
          ),
        ]),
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

  Future<void> _showExpenseDialog([int? index]) async {
    final editing = index != null && index >= 0 && index < entries.length;
    final e = editing ? entries[index] : null;
    final amountCtl = TextEditingController(
        text: e != null ? e.amount.toStringAsFixed(2) : '');
    final noteCtl = TextEditingController(text: e?.note ?? '');
    String category = e?.category ?? 'Groceries';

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
          ..note = noteCtl.text.trim();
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
    if (categories.any((c) => c.name.toLowerCase() == name.toLowerCase())) {
      return categories
          .firstWhere((c) => c.name.toLowerCase() == name.toLowerCase())
          .name;
    }
    final icon = pickedIcon;
    setState(() => customCategories.add(Category(
        name, icon, kNewCategoryColors[customCategories.length % 6])));
    _save();
    return name;
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset month?'),
        content: const Text('This clears the salary and every transaction.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('CANCEL')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kDanger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('RESET')),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        salary = 0;
        entries = [];
        categoryFilter = 'All';
      });
      _save();
    }
  }

  void _deleteEntry(int i) {
    setState(() => entries.removeAt(i));
    _save();
  }

  // ---------------------------------------------------------------------- UI
  @override
  Widget build(BuildContext context) {
    // keep original index so edit/delete hit the right entry after sorting
    final visible = <MapEntry<int, Entry>>[
      for (var i = 0; i < entries.length; i++)
        if (categoryFilter == 'All' || entries[i].category == categoryFilter)
          MapEntry(i, entries[i]),
    ]..sort((a, b) => b.value.date.compareTo(a.value.date));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sahibi Budget'),
        leading: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          onSelected: (v) {
            if (v == 'cat') _showCategoryDialog();
            if (v == 'reset') _confirmReset();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'cat', child: Text('Manage categories')),
            PopupMenuItem(value: 'reset', child: Text('Reset this month')),
          ],
        ),
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _salaryCard(),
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
                        'No transactions yet.\nTap ADD EXPENSE to begin.',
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

  Widget _salaryCard() {
    return Card(
      color: kPrimary,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            IconButton(
              icon: const Icon(Icons.account_balance_wallet_outlined),
              color: Colors.white,
              onPressed: _showSalaryDialog,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('MONTHLY SALARY  ·  ${ShamsiDate.now().formatMonth().toUpperCase()}',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          letterSpacing: 1.5)),
                  const SizedBox(height: 2),
                  Text('\$${_money.format(salary)}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Text('Remaining  \$${_money.format(remaining)}',
                  style: TextStyle(
                      color: remaining >= 0 ? kAccent : kDanger,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ),
            Text('Spent  \$${_money.format(totalSpent)}',
                style: const TextStyle(
                    color: Color(0xD9FFFFFF),
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
          ]),
        ]),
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
              onPressed: () => _showExpenseDialog(index),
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
              child: Text('-\$${_money.format(e.amount)}',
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
