// ../screens/home_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/banknote.dart';
import 'banknote_form_screen.dart';
import 'banknote_detail_screen.dart';
import 'debug_files_screen.dart';
import '../widgets/banknote_card.dart';
import '../widgets/load_error.dart';

enum FilterType { currency, country }

enum SortOption {
  currencyDenominationYear,
  currencyYearDenomination,
  countryDenominationYear,
  countryYearDenomination,
  yearAsc,
  yearDesc,
  recentlyAdded,
}

extension SortOptionExt on SortOption {
  String get orderBy {
    switch (this) {
      case SortOption.currencyDenominationYear:
        return "currencyName ASC, denomination ASC, year ASC";
      case SortOption.currencyYearDenomination:
        return "currencyName ASC, year ASC, denomination ASC";
      case SortOption.countryDenominationYear:
        return "country ASC, denomination ASC, year ASC";
      case SortOption.countryYearDenomination:
        return "country ASC, year ASC, denomination ASC";
      case SortOption.yearAsc:
        return "year ASC";
      case SortOption.yearDesc:
        return "year DESC";
      case SortOption.recentlyAdded:
        return "id DESC";
    }
  }

  String get sortOptionLabel {
    switch (this) {
      case SortOption.currencyDenominationYear:
        return "За валютою → номіналом → роком";
      case SortOption.currencyYearDenomination:
        return "За валютою → роком → номіналом";
      case SortOption.countryDenominationYear:
        return "За країною → номіналом → роком";
      case SortOption.countryYearDenomination:
        return "За країною → роком → номіналом";
      case SortOption.yearAsc:
        return "За роком (від старих до нових)";
      case SortOption.yearDesc:
        return "За роком (від нових до старих)";
      case SortOption.recentlyAdded:
        return "Нещодавно додані";
    }
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Banknote> _notes = [];
  bool _loaded = false; // колекцію хоч раз прочитано
  bool _loadFailed = false;
  StreamSubscription<void>? _externalChanges;
  SortOption _sortOption = SortOption.currencyDenominationYear;

  FilterType? _filterType;
  String? _selectedValue;

  List<String> _countries = [];
  List<String> _currencies = [];

  bool _debugVisible = false;

  @override
  void initState() {
    super.initState();
    _loadNotes();
    _externalChanges =
        DatabaseHelper.instance.externalChanges.listen((_) => _loadNotes());
  }

  @override
  void dispose() {
    _externalChanges?.cancel();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    final List<Banknote> data;
    try {
      data = await DatabaseHelper.instance
          .getBanknotes(orderBy: _sortOption.orderBy);
    } catch (e) {
      debugPrint("❌ Не вдалося прочитати колекцію: $e");
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    if (!mounted) return;

    final countries = data
        .map((n) => n.country)
        .where((c) => c != null && c.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList()
      ..sort();

    final currencies = data
        .map((n) => n.currencyName)
        .where((c) => c != null && c.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList()
      ..sort();

    setState(() {
      _notes = data;
      _loaded = true;
      _loadFailed = false;
      _countries = countries;
      _currencies = currencies;
    });
  }

  List<Banknote> get _filteredNotes {
    if (_filterType == null || _selectedValue == null) {
      return _notes;
    } else if (_filterType == FilterType.country) {
      return _notes.where((n) => n.country == _selectedValue).toList();
    } else if (_filterType == FilterType.currency) {
      return _notes.where((n) => n.currencyName == _selectedValue).toList();
    }
    return _notes;
  }

  Future<void> _showFilterDialog() async {
    FilterType? tempFilterType = _filterType ?? FilterType.currency;
    String? tempSelectedValue = _selectedValue;

    final result = await showDialog<String?>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            List<String> options = [];
            if (tempFilterType == FilterType.country) {
              options = _countries;
            } else if (tempFilterType == FilterType.currency) {
              options = _currencies;
            }

            return AlertDialog(
              title: const Text("Фільтр"),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButton<FilterType>(
                      value: tempFilterType,
                      items: const [
                        DropdownMenuItem(
                          value: FilterType.currency,
                          child: Text("Валюта"),
                        ),
                        DropdownMenuItem(
                          value: FilterType.country,
                          child: Text("Країна"),
                        ),
                      ],
                      onChanged: (value) {
                        setStateDialog(() {
                          tempFilterType = value;
                          tempSelectedValue = null; // скидаємо вибір
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    if (tempFilterType != null)
                      Expanded(
                        child: ListView.builder(
                          itemCount: options.length,
                          itemBuilder: (context, i) {
                            final val = options[i];
                            return RadioListTile<String>(
                              title: Text(val),
                              value: val,
                              groupValue: tempSelectedValue,
                              onChanged: (value) {
                                setStateDialog(() {
                                  tempSelectedValue = value;
                                });
                                Navigator.pop(context, "APPLY");
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                if (_filterType != null || _selectedValue != null)
                  TextButton(
                    onPressed: () => Navigator.pop(context, "RESET"),
                    child: const Text("Відмінити фільтри"),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context, "CLOSE"),
                  child: const Text("Закрити"),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == "APPLY") {
      setState(() {
        _filterType = tempFilterType;
        _selectedValue = tempSelectedValue;
      });
    } else if (result == "RESET") {
      setState(() {
        _filterType = null;
        _selectedValue = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final int notesCount = _notes.length;
    final int filteredCount = _filteredNotes.length;

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () {
            setState(() {
              _debugVisible = true;
            });
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                !_loaded || _loadFailed
                    ? "Моя колекція"
                    : _filterType == null || _selectedValue == null
                    ? "Моя колекція ($notesCount)"
                    : "Моя колекція ($filteredCount/$notesCount)",
                style: const TextStyle(
                  color: Colors.black,
                ),
              ),
              if (_filterType != null && _selectedValue != null)
                Text(
                  "${_filterType == FilterType.currency ? "Валюта" : "Країна"} - $_selectedValue",
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.grey,
                  ),
                ),
            ],
          ),
        ),
        actions: [
          if (_notes.isNotEmpty)
            IconButton(
              icon: Icon(
                _filterType == null
                    ? Icons.filter_list
                    : Icons.filter_list_outlined,
                color: _filterType == null ? null : Colors.blue,
              ),
              tooltip: "Фільтр",
              onPressed: _showFilterDialog,
            ),
          PopupMenuButton<SortOption>(
            icon: const Icon(Icons.sort_by_alpha),
            initialValue: _sortOption,
            onSelected: (value) {
              setState(() => _sortOption = value);
              _loadNotes();
            },
            itemBuilder: (_) => SortOption.values
                .map(
                  (opt) => PopupMenuItem(
                value: opt,
                child: Text(opt.sortOptionLabel),
              ),
            )
                .toList(),
          ),
          if (_debugVisible)
            IconButton(
              icon: const Icon(Icons.bug_report),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DebugFilesScreen()),
              ),
            ),
        ],
      ),
      body: _loadFailed
          ? LoadError(onRetry: _loadNotes)
          : !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _filteredNotes.isEmpty
          ? const Center(child: Text("Немає банкнот"))
          : ListView.builder(
        itemCount: _filteredNotes.length,
        itemBuilder: (context, i) {
          final note = _filteredNotes[i];
          return BanknoteCard(
            note: note,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BanknoteDetailScreen(note: note),
              ),
            ).then((_) => _loadNotes()),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BanknoteFormScreen()),
        ).then((_) => _loadNotes()),
      ),
    );
  }
}
