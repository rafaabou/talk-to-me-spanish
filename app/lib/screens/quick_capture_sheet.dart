import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_state.dart';
import '../services/ui_text.dart';

/// Two-tap capture of an overheard phrase. Stored locally.
Future<bool> showQuickCapture(BuildContext context) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _QuickCaptureSheet(),
  );
  return result ?? false;
}

class _QuickCaptureSheet extends StatefulWidget {
  const _QuickCaptureSheet();

  @override
  State<_QuickCaptureSheet> createState() => _QuickCaptureSheetState();
}

class _QuickCaptureSheetState extends State<_QuickCaptureSheet> {
  static const String _key = 'quick_captures';
  final _es = TextEditingController();
  final _en = TextEditingController();
  final _ar = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _es.dispose();
    _en.dispose();
    _ar.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final es = _es.text.trim();
    if (es.isEmpty || _saving) return;
    setState(() => _saving = true);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final list =
        raw == null || raw.isEmpty
            ? <Map<String, dynamic>>[]
            : (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    list.add({
      'es': es,
      'en': _en.text.trim(),
      'ar': _ar.text.trim(),
      'note': _note.text.trim(),
      'at': DateTime.now().toIso8601String(),
    });
    await prefs.setString(_key, jsonEncode(list));
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final insets = MediaQuery.of(context).viewInsets;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + insets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            uiText(
              lang,
              ar: 'التقط عبارة',
              es: 'Capturar una frase',
              other: 'Capture a phrase',
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _es,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: uiText(
                lang,
                ar: 'بالإسبانية *',
                es: 'Español *',
                other: 'Spanish *',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _en,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: uiText(
                lang,
                ar: 'بالإنجليزية',
                es: 'Inglés',
                other: 'English',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _ar,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: uiText(
                lang,
                ar: 'بالعربية',
                es: 'Árabe',
                other: 'Arabic',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            decoration: InputDecoration(
              labelText: uiText(
                lang,
                ar: 'ملاحظة (اختياري)',
                es: 'Nota (opcional)',
                other: 'Note (optional)',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.add),
            label: Text(uiText(lang, ar: 'حفظ', es: 'Guardar', other: 'Save')),
          ),
        ],
      ),
    );
  }
}
